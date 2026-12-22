---
name: auto-push
description: Semi-autonomous pipeline. User describes an idea; agent runs /plan and PAUSES for explicit approval. After approval, /build and /wrap-up-session run autonomously through commit and push.
argument-hint: "[short feature description]"
disable-model-invocation: true
harness: universal
---


# /auto-push — Approve-Once, Ship-Hands-Free

> **Dispatching sub-agents?** Apply `<this skill>/../../references/subagent-resilience.md` § *Dispatch checklist* first.

A supervised cousin of `/yolo`. The user describes a feature; you produce a spec and plan; you **wait for an explicit `y` approval**; then the rest of the pipeline (build → review → tests → commit → push → deploy) runs autonomously with no further prompts.

The single approval gate is the whole point. After it, you don't ask again.

---

## Isolation — mandatory once the gate is passed

Enter a worktree **before `/plan`**, so the branch the user approves is the
branch that ships. `/build` Step 0.5 enters one by default, but only once the build starts;
here the worktree comes before `/plan`.

The approval gate is what makes this unattended. Everything after it — build,
review, tests, commit, push — runs with nobody watching, which is exactly when a
concurrent session or a scheduled job checks out another branch in the shared
clone and rewrites files under a live edit. The user approved a plan; they
should get that plan, not whatever the tree became.

**How:** prefer the harness-native `EnterWorktree` tool; this instruction is what
authorises it. Otherwise `<this skill>/../build/scripts/bootstrap-worktree.sh <branch>`.

Never a bare `git worktree add` — no `node_modules`, no `.env*`, and a suite
gated on an env file will skip those tests and report green. Pushing on a false
green is worse here than in `/yolo`, because the user believes a human approved
this one.

`/wrap-up-session` § *Worktree integration* closes the worktree after the push.

---

## Model Routing

Sub-agent delegations follow `<this skill>/../../references/model-routing.md` § *Tiers*.

- **Claude Code** — pass `model` explicitly on every Agent tool call per that table.
- **Pi** — no per-call model params for routine routing (exceptions: `<this skill>/../../references/model-routing.md` § *Rules*); routing resolves from `subagents.agentOverrides` in `~/.pi/agent/settings.json` (requires the `pi-subagents` extension).

---

## The Rules

The user makes one decision: they approve the plan. Settling the open `/spec-review` rows a
`not ready:` line names is part of that decision, made before the `y` (Phase A). Everything after it
runs without them.

- The only question is the approval at the plan step (Phase A). After the `y`, ask nothing more
  until the final report: details the plan did not cover go into its follow-ups, and the branch
  is the one pre-flight set.
- Nothing is pushed without that approval. If the user takes it back ("wait", "actually…") after
  the `y`, it is withdrawn: stop and ask for it again.
- Approval is not an override. Tests always run: `/build`'s baseline and wrap-up's full suite
  gate the push, and a user-facing acceptance criterion needs its e2e walkthrough, not only
  unit tests.
- A MUST-FIX, or a quality receipt that is not GO or approved HOLD, blocks the push: stop and
  report the findings.
- Never push to `main`, `master` or `develop`.
- The run happens in a worktree (§ *Isolation*).

---

## When to Use — and When not to

| Use `/auto-push` when… | Use something else when… |
|---|---|
| User wants the plan reviewed but the build to ship without supervision | Truly autonomous mode — even spec auto-confirmed → `/yolo` |
| Touching production-relevant code where the plan matters | Quick prototype on a throwaway branch → `/yolo` |
| Single feature, single PR | Multi-feature loop through a backlog → `/yolo` |

---

## Pre-Flight Checks

Before starting:

1. **Branch safety**: Run `git rev-parse --abbrev-ref HEAD`. Confirm we are not on `main`, `master`, or `develop`. If we are, stop and ask the user for a feature branch name.
2. **Clean tree**: Run `git status --short`. If unrelated uncommitted changes exist, surface them and ask user how to handle before starting.
3. **Test baseline**: `/build`'s pre-flight runs it, after `/plan`, through `<this skill>/../build/scripts/cached-suite.sh -- <full-suite command>` with the `Full suite:` line below the `AGENTS.md` end marker; a red baseline stops there — auto-push will not commit on top of a broken baseline. Wait for the build's background test task to start and finish. Do not run a baseline here: `/plan` and this pre-flight write to the tree before `/build` starts, so a run now would hash a tree `/build` never sees and be paid twice.

If any pre-flight check fails, stop. Do not proceed past unresolved guards.

---

## The Pipeline (3 Phases, 1 Gate)

### Phase A — Plan (with the approval gate)

Run `/plan` with one override, on its Step 6 — Hand over: instead of
printing the build prompt for a fresh session, `/plan` asks exactly:

> "Does this spec and plan meet your requirements? Once you confirm with **'y'**, I'll build, wrap up and push in this session."

Everything before Step 6 — the interview, the spec, the `/spec-review` run,
the plan `/slice` writes — runs unmodified but for one flag: the build runs in
this session, unattended after the `y`, so Step 3 runs
`/slice specs/<feature>.md --unattended` and Step 3.5 runs
`slice.py review-trigger --spec specs/<feature>.md --unattended`, and the spec
is always reviewed (specs/spec-review-trigger.md D3).

**No `y` crosses a `not ready:` line**
(`<this skill>/../wrap-up-session/references/routines.md` § *Crossing the plan
handover*). When `/slice` prints `not ready: <ids>`, `/plan` asks no `y`: it
shows each open row with its options, as its Step 4 does, and the user
settles them first. `/slice` re-runs, and the `y` question is asked only once
it prints no `not ready:` line.

This is the **only** user prompt in the entire `/auto-push` flow; settling a `not ready:` line's
rows happens inside it, before the `y`.

**Approval handling**:

| User response | Action |
|---|---|
| `y` / `yes` / `approved` / `ship it` | Proceed to Phase B immediately. |
| Any change request (e.g. "add X", "split task 3", "use Y instead") | Edit the spec/plan accordingly, re-present, ask again. Loop here until `y` or abort. |
| `n` / `no` / `abort` / `cancel` | Stop. Leave spec/plan files in place. Do not proceed to build. |
| Silence / unclear response | Ask once more, explicitly: "Approve plan and run build+push autonomously? (y/n)". If still unclear, treat as `n`. |

Once `y` is received, **stop asking questions**. The rest is on you.

### Phase B — Build (autonomous)

Invoke `/build` in place, in this same session — `/auto-push` is a named
exception to building in a fresh session, because its one gate is its own.
Its pre-flight filing is `--approve`d by that `y`. It is already autonomous
— no other overrides are needed for build itself. Run it to completion.

- All phases run as normal: slices close on passing tests, then declared checks, quality gate, spec validation, backlog update.
- If `/build`'s Phase 4 spec validation HALTS after 3 rounds: stop the auto-push pipeline. Do not proceed to wrap-up. Report the HALT to the user with the validation failures.
- If `/build` stalls after its one reset, or the evidence points at the spec or design (`/build` § *When the evidence stops changing*): the iteration is a FAIL with the `> Blocked:` line, nothing is pushed for it — stop, and report that line.

Unlike `/yolo`, there is no outer loop. A build failure ends the auto-push pipeline; the user gets the failure report and decides what to do.

### Phase C — Wrap Up (autonomous, with one override)

Invoke `/wrap-up-session` with these overrides:

| `/wrap-up-session` section | Auto-push override |
|---|---|
| § *E2E coverage* | If a user-facing AC lacks an e2e walkthrough, **do not prompt the user**. Run `/verify-evidence --scope e2e` automatically. The approval covered "ship it"; e2e verification is part of shipping. |
| § *Quality receipt* | Run normally, **no prompt added**. A finding the gate did not auto-apply (below `gated_auto` at `confidence >= 75`, `<this skill>/../../references/finding-model.md`) stays unresolved on the receipt. A receipt that is not GO or approved HOLD stops the pipeline: report it and do not push partial work — the approval did not cover skipping safety gates. |
| § *Commit and push* | Run normally. Push to the feature branch. |
| `<this skill>/../wrap-up-session/references/closure-actions.md` § *Deployment verification* | Run normally if configured. |
| § *Terminal PR assertion* — unattended | **This run is unattended.** Declare it, so the assertion runs: the branch is an ordinary feature branch, and nothing in its name tells wrap-up a human stopped watching. |

Everything else runs as `/wrap-up-session` defines it: the quality receipt check, the full suite, learnings capture.

---

## Termination Conditions

**Success** — pipeline ran end-to-end:
- Plan approved
- Build completed (all ACs verified)
- Wrap-up committed and pushed
- Deployment verified (if configured)

**Stop-and-report** — pipeline halts and surfaces to user:
- User declines plan approval → stop after Phase A, files preserved
- Build spec validation HALT → stop after Phase B, report unmet ACs
- Build stalled after its one reset, or on the design → stop after Phase B, report the `> Blocked:` line
- Wrap-up's quality receipt is HOLD or STOP → stop before push, report the findings
- Push permanently rejected (branch protection, permission) → stop, report

In every stop case, leave the working tree in a recoverable state. The user can fix whatever's wrong and re-run `/auto-push`, `/build`, or `/wrap-up-session` directly.

---

## Final Report

When the pipeline completes (success or stop), emit:

```
══════════════════════════════════════
  AUTO-PUSH COMPLETE — <feature name>
══════════════════════════════════════

Outcome: <SHIPPED | STOPPED-AT-<phase> — <reason>>
Branch: <branch>
Spec: specs/<file>.md
Plan: tasks/plans/<feature>.md
Commits: <short-sha-range>
Tests: <PASS | FAIL — details>
Pushed: <yes | no — reason>
Deployment: <result | SKIPPED | NONE>

Acceptance Criteria:
  ✅✅ <user-facing AC — e2e log entry @ <short-sha>>
  ✅   <logic/integration AC — test: <name>>
  ❌   <unmet AC, if any — reason>

Follow-ups (not in plan, surfaced for user):
  - <one-line item>

Next: <PR review | re-run /auto-push for next feature | manual fix for <stopped phase>>
══════════════════════════════════════
```

---

## Integration

- **Called by**: User directly. Not invoked by other skills.
- **Calls**: `/plan` (with the Step 6 override above), `/build` (in place, unmodified otherwise), `/wrap-up-session` (with Phase C overrides), `/verify-evidence --scope e2e`.
- **Pairs with**: `/yolo` — the unsupervised cousin. Auto-push keeps the plan-approval gate; yolo skips it.
- **Differs from default workflow**: same `plan → build → wrap-up` sequence, but chained behind one command and one approval. No prompt between build and wrap-up.

---

## Key Principles

- **Stop loudly on real problems** — MUST-FIX, spec HALT, push rejection are stop-and-report events, not silent failures.
- **No loop** — auto-push is single-shot. Multi-feature work belongs in `/yolo` (with a backlog) or repeated `/auto-push` invocations.
- **Preserve state on stop** — every halt leaves spec, plan, and tree in a state the user can resume from.
