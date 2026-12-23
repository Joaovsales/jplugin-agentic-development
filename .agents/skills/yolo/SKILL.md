---
name: yolo
description: Fully autonomous loop. User describes an idea; the agent runs /plan, /build, and /wrap-up-session in a Ralph-style loop until the backlog is empty or a circuit breaker trips. No user prompts between phases.
argument-hint: "[short idea description]"
disable-model-invocation: true
harness: universal
---


# /yolo — Fully Autonomous Plan → Build → Wrap-Up Loop

> **Dispatching sub-agents?** Apply `<this skill>/../../references/subagent-resilience.md` § *Dispatch checklist* first.

You-Only-Live-Once mode. The user gives you an idea; you take it from spec through merge with **no user prompts in between**. Modeled after the Ralph Loop pattern: a single prompt drives repeated `plan → build → wrap-up` iterations, with state persisted on disk (not in context) so each phase starts cold and finishes verifiable.

---

## Model Routing

Sub-agent delegations follow `<this skill>/../../references/model-routing.md` § *Tiers*.

- **Claude Code** — pass `model` explicitly on every Agent tool call per that table.
- **Pi** — no per-call model params for routine routing (exceptions: `<this skill>/../../references/model-routing.md` § *Rules*); routing resolves from `subagents.agentOverrides` in `~/.pi/agent/settings.json` (requires the `pi-subagents` extension).

---

## The Rules

The user said yes by invoking `/yolo`, so the loop asks them nothing between phases: the plan
confirms itself, the build runs to completion, and wrap-up commits and pushes. The loop ends only
on a condition in § *Termination Conditions* or a user interrupt.

- A gap in the spec does not become a question. Pick the conservative reading, record it as an
  `assumed` row in the spec's § Decisions, and emit the `[AMBIGUITY]` line from `AGENTS.md` §
  *Ambiguity Protocol*.
- Tests always run: `/build`'s baseline and wrap-up's full suite are what keep the circuit
  breaker honest.
- A MUST-FIX, or a quality receipt that is not GO or approved HOLD, marks the iteration FAIL and
  blocks its push. The circuit breaker decides what happens next.
- Never push to `main`, `master` or `develop`.
- State lives in `tasks/yolo-log.md`, not in context: every iteration gets its entry before the
  next one starts, and the next iteration starts only once this one's commits are pushed or its
  FAIL is logged with the reason they were not.
- New work goes through Phase A. `/build` runs without `/plan` only to resume a plan left open by
  an earlier iteration.
- Mark a backlog item `[x]` only when it was built.
- The whole loop runs in a worktree (§ *Isolation*).

---

## Isolation — mandatory, not a judgement call

Enter a worktree **before the first `/plan`**, and stay in it for the whole loop.
`/build` Step 0.5 enters one by default but stays put in a linked worktree or a
per-session container; here the loop enters one before `/plan` whatever the checkout.

The reason is that no user prompts means nobody is watching, and
an unattended loop is exactly when another session — or automation on a
schedule — checks out a different branch in the shared clone and rewrites the
files underneath a running edit. Supervised, you notice. Here you do not, and
the loop keeps building against a tree that silently became something else.

**How:** prefer the harness-native `EnterWorktree` tool; this instruction is what
authorises it. Otherwise `<this skill>/../build/scripts/bootstrap-worktree.sh <branch>`.

Never a bare `git worktree add` — no `node_modules`, no `.env*`, and a suite
gated on an env file will skip those tests and report green. An unattended loop
that trusts a false green will happily build on top of it for hours.

`/wrap-up-session` § *Worktree integration* closes the worktree at the end of each iteration.

---

## When to Use — and When not to

| Use `/yolo` when… | Use something else when… |
|---|---|
| User wants a complete feature shipped end-to-end with minimal supervision | Spec is genuinely ambiguous and needs a real interview → use `/plan` |
| Idea is well-scoped (one feature, one bug fix, one refactor) | Architecture decision is unsettled → use `/brainstorm` first |
| The branch is disposable / experimental | Touching production-critical paths without review → use `/auto-push` (requires plan approval) |
| Backlog already exists and user wants it ground through | One-off task that doesn't need the full review machinery → just write the code |

---

## Pre-Flight Checks

Before entering the loop:

1. **Branch safety**: Confirm we are not on `main`, `master`, or `develop`. If we are, stop and ask user for a feature branch name.
2. **Clean tree**: Run `git status --short`. If uncommitted changes exist that aren't from this session, stop and ask user how to handle them.
3. **Test baseline**: `/build`'s pre-flight runs it, after `/plan`, through `<this skill>/../build/scripts/cached-suite.sh -- <full-suite command>` with the `Full suite:` line below the `AGENTS.md` end marker; a red baseline stops there — yolo mode cannot loop on a broken baseline. Wait for the build's background test task to start and finish. Do not run a baseline here: `/plan` and this pre-flight write to the tree before `/build` starts, so a run now would hash a tree `/build` never sees and be paid twice.
4. **Idea capture**: Write the user's idea verbatim to `tasks/yolo-idea.md` (overwrite any previous). This is the source-of-truth prompt that survives context resets.
5. **Initialize log**: Create `tasks/yolo-log.md` if missing, with this header:
   ```markdown
   # Yolo Session Log
   > Append-only. One entry per iteration. State lives here, not in context.
   ```

If any pre-flight check fails, stop. Do not proceed with partial guards.

---

## The Loop

```
iteration = 0
consecutive_failures = 0
MAX_ITERATIONS = 10
MAX_CONSECUTIVE_FAILURES = 3

while True:
    iteration += 1
    if iteration > MAX_ITERATIONS: HALT (iteration cap)
    if consecutive_failures >= MAX_CONSECUTIVE_FAILURES: HALT (circuit breaker)

    next_item = pick_next_work_item()
    if next_item is None: EXIT (backlog empty, all done)

    result = run_iteration(next_item)
    log_iteration(iteration, next_item, result)

    if result == FAIL:
        consecutive_failures += 1
    else:
        consecutive_failures = 0
```

### Picking the Next Work Item

Order of preference:

1. **First iteration only**: use the idea from `tasks/yolo-idea.md`.
2. **Subsequent iterations**:
   - If `tasks/backlog.md` exists and has `[ ]` items → take the top one.
   - Else if `slice.py active` (no `--spec`: the open plan file whose last commit is newest) prints a plan file → resume it (re-enter `/build` directly, skip plan phase). It prints nothing only when no plan file is open (a closed plan is never resumed). Exit 2 means the active plan cannot be decided — open plans tied on their newest commit, a shallow clone, a malformed plan file: HALT (*No single plan to resume*), never resume.
   - Else → EXIT loop (no work left).

If no backlog exists and the user's idea is a single feature, the loop is expected to run **once** and exit. That's fine — it's still yolo mode, just short.

---

## Per-Iteration Sequence

Each iteration runs three phases. **No user prompts between them.** Log every phase outcome to `tasks/yolo-log.md`.

### Phase A — Plan (auto-confirmed)

Invoke the `/plan` skill on the current work item, with the following overrides:

| `/plan` step | Yolo override |
|---|---|
| Step 1 — Interview | **Do not interview the user.** Synthesize a spec from the idea (or backlog item) and any context in `tasks/project-context.md`. If genuinely ambiguous: pick the most conservative interpretation. Every gap becomes an `assumed` row in § Decisions stating why; an `open` row is answered the same conservative way and recorded there too, instead of being left for a human. This override never answers a row whose ID begins `RV`: `/spec-review` wrote it for the user. |
| Step 2 — Write spec | Run normally. Spec file must be written to `specs/<feature-name>.md`. |
| Step 3 — Slice the spec | Run as `/slice specs/<feature>.md --unattended`. `/slice` writes § Build Order and the plan block to `tasks/plans/<feature>.md`, and its readiness gate requires the review. |
| Step 3.5 — Review the spec | Run `slice.py review-trigger --spec specs/<feature>.md --unattended`: an unattended run is always reviewed, so it prints `review: required`, or `review: done` on a resumed spec that already records a review. On `required`, `/spec-review` dispatches its reviewer and asks nothing; on `done`, nothing is dispatched. If `/slice` then prints `not ready: <ids>`, do not cross it (`<this skill>/../wrap-up-session/references/routines.md` § *Crossing the plan handover*): write `## HALT — not ready: <ids>` to `tasks/yolo-log.md` with each open row's finding and stop the loop. |
| Step 4 — Present | Run normally — it asks nothing anyway. |
| Step 5 — Divergence check | Run normally. If divergence found, log it to `tasks/yolo-log.md` and proceed — do not prompt the user. |
| Step 6 — Hand over | Prints no prompt; Phase B invokes `/build` in place instead of waiting for a fresh session to pick up the build prompt. |

After Phase A: `specs/<feature>.md` and `tasks/plans/<feature>.md` must exist on disk with the new plan block.

### Phase B — Build

Invoke `/build` in place, in this same session — `/yolo` is a named exception
to building in a fresh session, and it is unattended by design. It is already
autonomous. Run it to completion. Its pre-flight runs without `--approve`:
unattended, the project's approval floor decides whether the feature issue
lands or goes `local-pending`.

- Phases 1–5 run as normal (slices close on passing tests, declared checks, quality gate, spec validation, backlog update).
- Phase 6 (build report) is required — paste it into `tasks/yolo-log.md`.
- If `/build`'s Phase 4 spec validation HALTS after 3 rounds: this iteration is a FAIL. Increment `consecutive_failures` and continue the outer loop (don't escalate to user yet).
- If `/build` stalls after its one reset, or the evidence points at the spec or design (`/build` § *When the evidence stops changing*): there is no user to ask — the iteration is a FAIL with the `> Blocked:` line, nothing is pushed for it, and the loop continues.

### Phase C — Wrap Up

Invoke `/wrap-up-session` with one override:

| `/wrap-up-session` section | Yolo override |
|---|---|
| § *E2E coverage* | If a user-facing AC lacks an e2e walkthrough, **do not prompt the user**. Run `/verify-evidence --scope e2e` automatically. If verify fails: log gap and continue. |
| § *Quality receipt* | Run normally, **no prompt added**. A finding the gate did not auto-apply (below `gated_auto` at `confidence >= 75`, `<this skill>/../../references/finding-model.md`) stays unresolved on the receipt. A receipt that is not GO or approved HOLD marks this iteration FAIL and **does not push**; the circuit breaker handles repeated failures. |
| § *Commit and push* | Run normally. Push to the feature branch. |
| `<this skill>/../wrap-up-session/references/closure-actions.md` § *Deployment verification* | Run normally if configured. |
| § *Terminal PR assertion* — unattended | **This run is unattended.** Declare it, so the assertion runs: the branch is an ordinary feature branch, and nothing in its name tells wrap-up a human stopped watching. |

After Phase C: commits exist, push attempted (success or logged failure).

---

## Logging Each Iteration

Append to `tasks/yolo-log.md` after every iteration:

```markdown
## Iteration <N> — <YYYY-MM-DD HH:MM> — <PASS|FAIL|HALT>

**Work item**: <name>
**Spec**: specs/<file>.md
**Plan tasks**: <X> added, <Y> completed
**Tests**: <N> passing / <M> failing
**Commits**: <short-sha-range>
**Pushed**: <yes|no — reason>
**Failure mode** (if any): <one line>
**Next**: <next backlog item OR "exit — backlog empty">
```

The log IS the memory. A fresh context can resume the loop by reading this file alone.

---

## Termination Conditions

Exit cleanly when:

- **Backlog empty**: no `[ ]` items remain in `tasks/backlog.md`, no plan file is open (`slice.py active` exits 0 printing nothing) and the tracker doc's § *Reading work* shows no open task.
- **Iteration cap**: 10 iterations completed (prevents runaway loops). User can re-invoke `/yolo` to continue.

HALT (escalate to user) when:

- **Circuit breaker**: 3 consecutive iteration FAILs. Surface the last 3 failure modes from `tasks/yolo-log.md` and stop.
- **Unrecoverable pre-flight**: dirty tree, red baseline, protected branch.
- **Push permanently rejected**: branch protection, permission denied (network errors retry per `/wrap-up-session`).
- **No single plan to resume**: `slice.py active` exits 2. Report its stderr, which names the tied plans or the refusal, and stop.
- **Spec not ready**: `/slice` prints `not ready: <ids>` after `/spec-review` (Phase A, Step 3.5). Write `## HALT — not ready: <ids>` to `tasks/yolo-log.md` with each open row's finding and stop: only the user settles a row whose ID begins `RV`.

When halting, write a final entry to `tasks/yolo-log.md` titled `## HALT — <reason>` with diagnostic context. Do not silently exit.

---

## Final Report

When the loop exits (cleanly or via HALT), emit:

```
══════════════════════════════════════
  YOLO COMPLETE — <N> iterations
══════════════════════════════════════

Outcome: <ALL-DONE | ITERATION-CAP | CIRCUIT-BREAKER | HALT-<reason>>
Branch: <branch>
Commits this session: <N>
Tests: <PASS | FAIL — details>

Iterations:
  ✓ Iter 1 — <work item> — <short-sha>
  ✓ Iter 2 — <work item> — <short-sha>
  ✗ Iter 3 — <work item> — FAIL: <one line>

Backlog state:
  Remaining: <N items / 0>
  Completed this session: <N>

Log: tasks/yolo-log.md
Next: <suggested follow-up — re-run /yolo, or /wrap-up-session if HALT, or none>
══════════════════════════════════════
```

---

## Integration

- **Called by**: User directly. Not invoked by other skills.
- **Calls**: `/plan` (with Phase A overrides), `/build`, `/wrap-up-session` (with Phase C overrides), `/verify-evidence --scope e2e`.
- **Pairs with**: `/auto-push` — the supervised cousin. Same pipeline, but `/plan` keeps its user-confirmation gate.
- **Persists state via**: `tasks/yolo-idea.md`, `tasks/yolo-log.md`, `tasks/backlog.md`, the task index (the tracker doc's § *Reading work*), `tasks/plans/`, git history.

---

## Key Principles

- **Files are memory, not context** — every iteration must be resumable from disk alone (Ralph Loop principle).
- **Pipeline over prompt** — yolo doesn't reinvent `/plan`, `/build`, `/wrap-up`; it chains them with the confirmation gates lifted.
- **Circuit breaker, not heroics** — 3 consecutive failures → HALT. Don't fight harder; surface to user.
- **The log is non-negotiable** — if it's not in `tasks/yolo-log.md`, it didn't happen.
- **Quality gates stay on** — passing tests at every slice close, declared checks, spec validation, security scan, e2e verify all still run. Yolo removes prompts, not safeguards.
