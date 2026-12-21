---
implementation_paths:
  - .agents/skills/build/SKILL.md
  - .agents/skills/build/references/delegated-slice.md
  - .agents/skills/build/references/harness-dispatch.md
  - .agents/skills/debug/SKILL.md
  - .agents/skills/refresh/SKILL.md
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/auto-push/SKILL.md
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/references/subagent-resilience.md
  - .agents/references/model-routing.md
  - mods/session-viz/hooks/dispatch.tsx
  - mods/session-viz/hooks/dispatch.test.ts
  - specs/session-viz-mod.md
  - specs/model-tier-ceiling-gaps.md
  - PI_SETUP.md
  - README.md
  - tests/test-doc-conventions.sh
  - tests/test-model-tiers.sh
---

# Spec: Detect stalled attempts

> Origin: #588 (part of #586)
> Review: run 1 · 8 findings — 8 applied, 0 declined, 0 open · spec 824568793633 · stalled-attempts.review.md

## Summary

`/build`, `/debug` and every repair loop that cites them stop counting failed
fixes. "When a fix fails twice" becomes "When the evidence stops changing": an
attempt that teaches something is progress however often it fails, and an
attempt that teaches nothing triggers one change of strategy, then a concrete
blocker. The decision is the agent's, made from what the last proof showed.

## Behavior

**An attempt** is one hypothesis, the change made to test it, and the smallest
direct proof that exercises it: the failing test, the reproduction, or the
command that shows the behaviour. Running a suite, waiting for a reviewer, CI
or a background job is a wait, not an attempt, and a wait that times out says
nothing about the hypothesis.

**A failed attempt leaves one line on disk** under its slice heading in the
plan file (in `/debug`, in the bug document's investigation narrative):

```
> Tried: <hypothesis> | change <what changed> | proof <command> | showed <what the proof showed> | owner <product|verifier|environment|external>
```

The line survives compaction and a crashed session, so the next attempt, the
resumed session and the eventual blocker all read what was already ruled out
instead of re-deriving it. A resumed slice reads its `Tried` lines before it
picks a strategy and never repeats one of them. Its `> Dispatched:` lines
(#547) stay what they are: the crash record that tells the resumed session
whether work landed. They are not attempts, and a `Tried` line, not a
`Dispatched` line, shows that a reset was already spent (its hypothesis
reads `reset: <what changed>`).

**Progress is new evidence.** An attempt makes progress when its proof shows
something the earlier ones did not: the hypothesis is disproved, the failure
changes or moves later, or another criterion goes green. Progress earns no
acceptance: a criterion is met only when its own direct proof passes.

**A stall is an attempt that adds nothing**: its proof shows the same failure at
the same place as the attempt before, or it restates a hypothesis a `Tried`
line already ruled out. A verifier that returns GO from reading the source,
while no new behaviour was shown, is a stall too (#468): it adds no evidence
and no acceptance. On the first stall the agent stops and changes the strategy
once, naming what will be different. The new strategy follows the evidence:

- in place: a hypothesis in another component, or a narrower proof;
- a fresh context: `/refresh`, then the next attempt from the durable record;
- a stronger builder: the escalated fix, `ceiling (builder floor)`, exactly as
  model-routing defines it today;
- a fresh-context diagnosis: one dispatch at the same `ceiling (builder floor)`
  with the delegated-slice brief and the `diagnose` work type, given the
  `Tried` lines and the failing proof, returning a root cause and the next
  hypothesis without editing.

A reset that dispatches (the last two) never runs on the model that stalled,
and its brief starts with the `stalled:` line it answers. When the floor
resolves to the stalled model (a session that stalled above Builder tier), the
reset is one of the first two. A stall after the reset ends the work with

```
> Blocked: <blocker> (owner <product|verifier|environment|external>) | tried: <the Tried lines, by hypothesis> | needs: <the next decision> — <who decides>
```

which keeps the three fields `slice.py` reads. Where the evidence points at the
spec or the design (each fix exposes new coupling, needs a large refactor, or
moves the symptom elsewhere), the agent asks the user instead of resetting;
unattended, that question becomes the blocker line.

**Each failure has an owner**, and the owner decides the next move:

- `product`: the code under change fails its criterion. Fix the product.
- `verifier`: the test, fixture or check is wrong or cannot reach the
  behaviour, including a proof that passes and fails on the same tree. Repair
  the proof without weakening what it asserts; a verifier repair earns no
  acceptance, since no new product behaviour was shown.
- `environment`: a missing service, credential, runtime or an unsupported
  host. Report it as a blocker with the exact command and evidence.
- `external`: a provider, a third party or a promise someone outside the
  session owns. Report it as a blocker naming that owner.

**Review never stands in for proof.** A source review at a strategy reset can
redirect the work, but a required test or runtime proof is still required; a
GO from a reviewer that read the code does not meet a criterion.

**A delegated slice stops at its first stall** and returns the criterion under
`## Not finished` as `stalled: <Tried lines> | owner <owner>`. The dispatcher
writes the `Tried` lines and owns the one reset; a dispatched reset's brief
starts with the `stalled:` line it answers, which is the line the session-viz
mod recognises as an escalation.

**`/debug` applies the same rule** under its own heading `### When the evidence
stops changing`, kept between § *Issue intake* and § Phase 3 as the old
heading was. Its `Tried` lines go into the bug document's investigation
narrative, which is where its dead ends already belong.

## Inputs

The proof output of each attempt and the slice's `Tried` lines.

## Outputs

`> Tried:` lines under the slice heading, a `> Blocked:` line naming the
blocker, owner and next decision, and a delegated slice's `stalled:` return.

## Edge Cases

- An attempt that fixes one criterion and breaks another is progress (the
  failure moved), never acceptance.
- Unattended (`/yolo`, `/auto-push`): there is no user to ask, so a stall after
  the reset, or one that points at the design, ends the iteration as FAIL with
  the blocker line, and nothing is pushed for it.
- A session that stalled above Builder tier: the builder floor resolves to
  that same model, so the reset changes the approach or the context instead
  of the model.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Count failures, or judge evidence? | Judge evidence. No retry budget or attempt count remains; "fails twice" is removed everywhere. | assumed | Joao judges harness changes by the unhobbling lens; a counter stops useful diagnosis and lets a repeated one run twice. #588's criteria are kept, with "retry budget" read as "counts towards a stall". |
| 2 | Where is an attempt recorded? | One `> Tried:` line per failed attempt, under the slice heading (bug document in `/debug`). A passing attempt needs none: the Handover records it. | assumed | #588 asks to reuse the #547 records; the plan file is already the one record that survives a crash. |
| 3 | How many resets? | One, then a blocker naming owner and next decision. | assumed | #588 AC2. |
| 4 | Who resets a delegated slice? | The dispatcher; the agent returns at its first stall. | assumed | The dispatcher holds the tier policy and keeps the bound at one reset per slice. |
| 5 | What happens to escalation? | It is one of the reset's options; the builder floor and "never the model that stalled" stay. | assumed | Keeps #529's stronger-model guarantee without making it the only move. |
| 6 | Wait mechanics? | Out of scope: a wait is simply not an attempt. How a wait resolves is #587. | assumed | #587 runs in parallel; this keeps the surfaces apart. |
| 7 | #468 overlap? | Joao closed #468 as a duplicate of #588, so its verifier case is in scope: a source-only verifier GO with no new behaviour is a stall, gets an owner, and goes through the same one reset. | user | Joao closed #468 on 2026-12-21. |

## Acceptance Criteria
- AC1: `/build` § *When the evidence stops changing* defines an attempt as a hypothesis, a change and the smallest direct proof; says an attempt whose proof disproves its hypothesis or changes the failure is progress; and says a criterion is accepted only when its own direct proof passes.
- AC2: The same section defines a stall (same evidence, a hypothesis a `Tried` line already ruled out, or a source-only verifier GO with no new behaviour), allows exactly one strategy reset that names what changes, asks the user instead when the evidence points at the spec or design, and ends a further stall with a `> Blocked: <blocker> (owner <owner>) | tried: … | needs: <next decision> — <who decides>` line.
- AC3: A wait (suite, reviewer, CI, background job) is not an attempt; the four owners `product`, `verifier`, `environment`, `external` each have a distinct next move, a proof that flips on one tree is `verifier`, and a verifier repair earns no acceptance.
- AC4: A dispatched reset is the escalated fix or a fresh-context diagnosis, both at `ceiling (builder floor)`, never on the model that stalled; its brief starts with the `stalled:` line; and a source review never replaces a required test or runtime proof.
- AC5: Each failed attempt writes one `> Tried:` line in the stated format; a resumed slice reads its `Tried` lines before choosing a strategy, and its `Dispatched` lines are not attempts.
- AC6: The delegated-slice brief returns `stalled: <Tried lines> | owner <owner>` at the first stall, and `/debug` applies the rule under `### When the evidence stops changing`, recording `Tried` lines in the bug document.
- AC7: No file under `.agents/`, `mods/`, or `PI_SETUP.md` and `README.md` says "When a fix fails twice", "fails twice" or `fix failed twice:`; model-routing, harness-dispatch, `/refresh`, `/yolo`, `/auto-push`, `PI_SETUP.md` and `README.md` cite the new section; and the session-viz mod recognises `stalled:` as the escalation marker. Historical records (`docs/audits/`, `tasks/`, other specs' history) are out of scope.
- AC8: `/yolo` and `/auto-push` state the unattended outcome: a stall after the reset, or one that points at the design, ends the iteration as FAIL with the blocker line and nothing is pushed for it.

## Implementation Paths

- `.agents/skills/build/SKILL.md` — the rule's one home, the `Tried` record and the resume step.
- `.agents/skills/build/references/delegated-slice.md` — the delegated slice's `stalled:` return.
- `.agents/skills/build/references/harness-dispatch.md` — Codex and Pi escalation cite the renamed section.
- `.agents/skills/debug/SKILL.md` — `/debug` applies the rule and records `Tried` lines in the bug document.
- `.agents/skills/refresh/SKILL.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `.agents/skills/wrap-up-session/SKILL.md` — callers that cite the rule; wrap-up's full-suite repair loop no longer counts fix attempts.
- `.agents/references/subagent-resilience.md` — Rule 3 points at the rule.
- `.agents/references/model-routing.md` — the escalated fix's builder floor cites the renamed section.
- `mods/session-viz/hooks/dispatch.tsx`, `mods/session-viz/hooks/dispatch.test.ts` — the escalation marker.
- `specs/session-viz-mod.md`, `specs/model-tier-ceiling-gaps.md` — living contracts that name the rule.
- `PI_SETUP.md`, `README.md` — user docs that describe it.
- `tests/test-doc-conventions.sh`, `tests/test-model-tiers.sh` — pin the rule's text.

## Build Order

Sizing: 3 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 3: 14 files, a mechanical rename of one section title and one return marker, each edit a line or two.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Evidence rule | `/build`'s rule judges progress by evidence, defines a stall, one reset, owners and waits | `.agents/skills/build/SKILL.md`, `tests/test-doc-conventions.sh`, `tests/test-model-tiers.sh` | — | 1, 2, 3 | `bash tests/test-model-tiers.sh && bash tests/test-doc-conventions.sh` | 3 files · 2 systems · 3 ACs |
| 2 | Tried record and reset | `Tried` lines, the resume read, the dispatched reset, the delegated `stalled:` return, `/debug`'s heading | `.agents/skills/build/SKILL.md`, `.agents/skills/build/references/delegated-slice.md`, `.agents/skills/debug/SKILL.md`, `tests/test-doc-conventions.sh`, `tests/test-model-tiers.sh` | 1 | 4, 5, 6 | `bash tests/test-doc-conventions.sh` | 5 files · 3 systems · 3 ACs |
| 3 | Callers follow the rename | Every caller, the mod and the docs cite the new section and the `stalled:` marker | `.agents/skills/build/references/harness-dispatch.md`, `.agents/skills/refresh/SKILL.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `.agents/references/subagent-resilience.md`, `.agents/references/model-routing.md`, `mods/session-viz/hooks/dispatch.tsx`, `mods/session-viz/hooks/dispatch.test.ts`, `specs/session-viz-mod.md`, `specs/model-tier-ceiling-gaps.md`, `PI_SETUP.md`, `README.md`, `tests/test-doc-conventions.sh`, `tests/test-model-tiers.sh` | 2 | 7, 8 | `bash tests/test-model-tiers.sh && bash tests/test-doc-conventions.sh` | 14 files · 6 systems · 2 ACs |

Build prompt:

```
Invoke `/build` for `specs/stalled-attempts.md`.
Plan: `## Plan: Detect stalled attempts` in `tasks/plans/stalled-attempts.md`, 3 slices, ready set 1.
Files: .agents/skills/build/SKILL.md, .agents/skills/build/references/delegated-slice.md, .agents/skills/build/references/harness-dispatch.md, .agents/skills/debug/SKILL.md, .agents/skills/refresh/SKILL.md, .agents/skills/yolo/SKILL.md, .agents/skills/auto-push/SKILL.md, .agents/references/subagent-resilience.md, .agents/references/model-routing.md, mods/session-viz/hooks/dispatch.tsx, mods/session-viz/hooks/dispatch.test.ts, specs/session-viz-mod.md, specs/model-tier-ceiling-gaps.md, PI_SETUP.md, README.md, tests/test-doc-conventions.sh, tests/test-model-tiers.sh.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: no retry count or attempt budget anywhere (D1); one reset, then a Blocked line (D3); wait mechanics stay out of scope, they are #587 (D6).
```
