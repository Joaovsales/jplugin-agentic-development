---
implementation_paths:
  - .agents/skills/debug/SKILL.md
  - .agents/skills/build/SKILL.md
  - .agents/skills/build/references/routine-branches.md
  - .agents/skills/perf/SKILL.md
  - .agents/skills/task-registry/lanes/perf.md
  - .agents/skills/task-registry/lanes/fix.md
  - .agents/skills/task-registry/lanes/build.md
  - .agents/skills/task-registry/lanes/improve.md
  - .agents/skills/task-registry/lanes/refactor.md
  - specs/lane-catalogue.md
  - specs/go-front-door.md
  - specs/lean-build-skill.md
  - specs/perf-audit-and-debug.md
  - specs/workflow-routing.md
  - tests/test-routine-escalation-handoff.sh
  - tests/test-lean-build-skill.sh
  - tests/fixtures/build-eval/README.md
  - tests/test-lane-catalogue.sh
  - tests/test-go-lanes.sh
  - tests/test-perf.sh
  - tests/test-doc-conventions.sh
  - tests/test-tdd-retirement.sh
  - tests/test-sweep-routines.sh
---

# Spec: /debug owns bug fixes, /build runs plans

> Superseded in part by #671: a bug document is written once at fix time, only for a reusable lesson; it carries no verified/fixed status.

> Origin: #161
> Review: run 2 · 5 findings — 5 applied, 0 declined, 0 open · spec 6f5d78d1ca30 · debug-owns-bug-fixes.review.md

## Summary

A defect is fixed by `/debug` from reproduction to verified fix, and `/build`
runs only work that has an approved spec and plan. The `fix` lane already
works this way (`/debug` → `/quality-gate` → `/wrap-up-session`). Two leftovers
of the older chain, where `/build` ran after `/debug` for the same bug, remain:
`/build`'s reference for `routine/fix/` branches, which no lane reaches any more,
and the `perf` lane's Debug mode, which still runs `/build` after `/debug` with
no plan for `/build` to read. This change removes both and adds no new contract:
the quality receipt is already the one hand-off both paths share with
`/quality-gate`. It also removes the duplicated lane wording that let the
leftovers survive, and gives `/debug` the lean pass `/build` got: outcomes and
reasons in place of fixed templates, in at most 1,500 words.

## Behavior

**Bug work.** `/debug` reproduces the failure, proves the root cause, writes the
failing regression test, fixes the cause, and verifies with the reproduction and
the affected tests. Its report names `/quality-gate` and then `/wrap-up-session`
as the next steps; today it says only "Ready for /wrap-up-session or continued
work." `/debug` § Phase 3 already says the full suite runs once, in
`/wrap-up-session` § *Full suite*, and that a regression goes back to Phase 2;
those sentences stay as they are and are not restated. Nothing after `/debug`
implements or re-tests the same fix.

**Unattended fix runs.** On a `routine/fix/` branch `/debug` is the only skill
that does implementation work, so the one rule `/build`'s `routine-branches.md`
added that still applies moves into `/debug` § Phase 3. Phase 3 already sends a
regression back to Phase 2, and § *Canonical unattended escalation owner* already
covers "later verification cannot safely run"; what is missing is the pair of
values. Phase 3 gains one sentence: on a `routine/fix/` branch, a test or
verification that cannot start for a practical obstacle (a missing service,
credential, runtime or fixture) after the reproduction was confirmed goes to
§ *Canonical unattended escalation owner* as `verification-blocked` with
`reproduction-state=reproduced`, while a test that runs and fails its assertion
stays a regression. That sentence names the owner section once more, which
breaks the count of owner mentions `tests/test-routine-escalation-handoff.sh`
checks today (5). The test stops counting, a number every edit to `/debug`
changes, and checks instead that each stop routes to the owner: no reproduction
(the prelude and Phase 1), no automated test (Phase 2), and a verification that
cannot start (Phase 3).

The reference file is deleted. `/build`'s `SKILL.md` names `routine/fix/` in two
places at PR 626's head, and both go: the pre-flight sentence that points at the
reference, and the Phase 1.5 clause "except on a `routine/fix/` branch
(Pre-Flight)", so a `blocked` verification map stops the build on every branch.
`/build`'s `references/run-ledger.md` keeps its `--parent` note for a
`routine/fix/` retry, because `/wrap-up-session` runs that same `record` call on
every lane, the `fix` lane included.

PR 626 shipped the file with tests and a living spec that expect it, and they
change with it: `tests/test-lean-build-skill.sh` drops `routine-branches.md`
from the reference files it checks and from the pre-flight sentence it pins;
`specs/lean-build-skill.md` rewrites its disposition rows and AC2 so the
`routine/fix/` paragraphs read as deleted, with four conditional reference files
where it said five; and `tests/fixtures/build-eval/README.md` lists four
conditional files and three conditions no fixture meets, without the
`routine/fix/` branch. The recorded comparison in
`tasks/eval-results/lean-build/2026-12-22/` is a dated result and is left as
written, along with `tests/test-lean-build-results.sh`, which reads only that
result.

**Planned work.** `/build` starts only from a plan file in `tasks/plans/` whose
spec is in `specs/`. Its pre-flight already stops and points at `/plan` when
either is missing; that behaviour is unchanged. `/build` keeps its `debug` work
type: it fixes a criterion of the plan it is building, which is not bug intake.

**Slow paths.** In the `perf` lane's Debug mode, `/perf debug` records the
baseline and the expected number, and `/debug` takes them as the reproduction
and makes the fix. The intake row reads: *`/perf debug` baseline* (the command,
its run count, the baseline file `tasks/perf/<slug>-baseline.json` and the
expected number) becomes the Phase 1 reproduction, run verbatim, and the Phase 2
failing proof. The table's introduction widens from issues `/sweep` filed to
"what a caller hands in". The red proof is a test that fails at the baseline when one
can exhibit the slowness, otherwise the baseline measurement itself; the after
measurement with the same command and run count is the green one. `/debug`
§ Phase 2 says this in one sentence beside its "failing regression test comes
before any edit" rule: for a `/perf` baseline, a test that fails at the baseline
is the failing proof when one can exhibit the slowness, and otherwise the
baseline measurement is, in which case the bug document's `**Regression test**:`
line names the baseline command and its file under `tasks/perf/`. Phase 2's "when no automated
test can exhibit the bug, stop and ask" therefore does not fire for a slow path.
The lane's chain becomes `/perf -> /debug -> /quality-gate -> /wrap-up-session`,
and its gate step runs on its own rather than "inside the build's Phase 3".

The lane tests change with it. `tests/test-go-lanes.sh` and
`tests/test-lane-catalogue.sh` each loop over a hand-kept list of lanes asserting
that `/plan` *or* `/debug` comes before `/build`. Counting `/debug` as the gate
before `/build` is what kept the perf step looking valid: the test passed while
`/build` had no plan to read. Both loops are replaced by one rule, checked once in
`tests/test-go-lanes.sh` over every lane file rather than a list: a lane that
names `/build` names `/plan` before it, because `/build` reads a plan file and
only `/plan` writes one. The `build` lane is the one exception, because it reads
a merged spec. The loop in `tests/test-lane-catalogue.sh` is deleted, and the
perf chain assertion in that file changes to the new chain.

**Lanes name a skill, they do not describe it.** Five lanes (`build`, `fix`,
`improve`, `perf`, `refactor`) describe `/quality-gate` as "structural,
anti-pattern, and APOSD passes", a description two gate redesigns out of date,
and `perf` adds a "Phase 3 waste scan" that now lives in the security lens. A
lane step keeps only what that lane needs from the skill, such as where the gate
runs (inside `/build`'s Phase 3) and that the step is non-skippable, and the
skill's own `SKILL.md` stays the one description of what it does. The `fix`
lane keeps its clause "`/debug` has already run the fix through `/tdd`, so no fix
ships without a failing test that now passes": it says why the lane has no
`/build` step, which only this lane needs, and `tests/test-slice-close-checks.sh`
and `tests/test-routines-contract.sh` pin it. The same goes
for the living specs that still show the old chains: `specs/lane-catalogue.md`'s
`fix` step-list example and its chain table rows for `fix` and `perf`, and
`specs/go-front-door.md`'s `fix` row. `specs/workflow-routing.md`'s `[routines.skills]`
example changes in slice 2; its table of how each issue was answered (the `#107`
row) is a dated record and stays.

**A lean `/debug`.** `/debug`'s `SKILL.md` gets the treatment `/build` got in
PR 626: it states each phase's outcome and the reason for it, and drops the
scaffolding around them. Every behaviour stays: the learning-store grep, the
issue intake table, the canonical escalation owner and every stop that reaches
it, a reproduction before any fix, a root cause chosen on evidence, the failing
regression test before the fix (through `/tdd`), § *When the evidence stops
changing*, Phase 3's verification, the bug document and its `verified` status,
and the lesson. What goes:

- **The Iron Law.** Its heading and numbered conditions become the skill's
  opening paragraph: no fix before a reproduction and a root cause chosen over
  the alternatives, because a fix aimed at the first hypothesis tends to land in
  the wrong component.
- **The fixed Top-3 prelude.** The prelude keeps its outcome. Before the first
  edit, the session states the reproduction, the cause it picked with its
  `file:line` and evidence level, and at least one alternative with the check
  that ruled it out. It no longer requires exactly three candidates or a fixed
  block, and it lists as many as the evidence supports. An issue's *Proposed fix*
  stays candidate one. The run goes on after stating the pick, as the
  standing-approval change already made it (Decision 11), and keeps its citation
  of `asking-the-person.md`; the user can still redirect, which re-runs the
  prelude. The separate section "When the
  user says the approach is off" merges into that redirect rule.
- **The report template.** Phase 5 lists what the report contains instead of a
  boxed template: the root cause with its `file:line`; the fix and the files
  changed; the reproduction test and the affected tests with their results; the
  full suite as not run here, because `/wrap-up-session` runs it; the bug
  document's path; the lesson, captured or skipped; and the next steps,
  `/quality-gate` and then `/wrap-up-session`.
- **Key Principles and Error Handling.** Both restate the phases and are deleted.
  The one rule only Error Handling holds, that several root causes are fixed one
  at a time with a bug document each, moves to Phase 4.

The size bound makes the cut measurable: `SKILL.md` is at most 1,500 words,
counted as GNU `wc -w` counts in the C locale (`tests/word-count.sh`: a token is a word when it holds a printable ASCII character), down from 2,035 before this spec.

The test pins in `tests/test-doc-conventions.sh`,
`tests/test-tdd-retirement.sh` and `tests/test-sweep-routines.sh` move to the
new wording wherever it changed, and keep checking the same behaviour.

## Inputs

- A reported defect, failing test, `#N` issue or `/perf` baseline, for `/debug`.
- A plan file and its spec, for `/build`.

## Outputs

- A fix with a regression test (or a measurement, for a slow path), a bug
  document, and a quality receipt from `/quality-gate`; or, unattended, one
  escalation record and no PR.
- No skill or lane runs `/build` on a defect `/debug` has fixed.

## Edge Cases

- **A `babysit` run with both a red job and a requested change.** `/debug` fixes
  the red job; `/plan` writes rows for the requested change and `/build` builds
  those rows. `/build` there runs a plan, not the bug, so the lane is unchanged.
- **A `/debug` run outside any lane.** It ends with the receipt still missing.
  `/wrap-up-session` § *Quality receipt* already invokes `/quality-gate` once when
  the receipt is missing or stale, so a user who goes straight to wrap-up still
  gets one review.
- **A slow path no test can exhibit.** The baseline measurement is the red
  proof; `/debug` § Phase 2's "ask the user how to prove it" stop does not fire,
  because the measurement is automated.
- **A slice of planned work that turns out to be a bug.** `/build` fixes it in
  its own Step 3 loop as part of the slice; it does not hand off to `/debug`.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Does #161 need a new "quality-gate input contract" both skills emit? | No. The gate scopes itself from the merge-base diff and writes a receipt; `/wrap-up-session` re-enters it once when the receipt is missing. That is already the shared hand-off. | assumed | A second contract would be scaffolding over one that works (unhobbling lens). |
| 2 | Move `build/references/routine-branches.md` into `/debug`, or delete it? | Delete it. Only its Phase 2 rule (practical obstacle versus regression) applies to `/debug`, and it moves into `/debug` § Phase 3. Its Phase 1.5 and Phase 4 cases (`/maintain-verification-skill`, AC verification) are `/build` steps a fix run never reaches. | assumed | No lane runs `/build` on a `routine/fix/` branch, and PR 626's comparison never opened the file. |
| 3 | Who fixes a slow path in Debug mode? | `/debug`, with the baseline as the reproduction and red proof. | assumed | `/build` needs a plan file the lane never writes, so its pre-flight would stop; the step cannot have worked as written. |
| 4 | #161 says `/build` accepts work "from `tasks/todo.md`". Keep that? | No. `/build` reads `tasks/plans/<feature>.md`; the issue predates plan files. | assumed | The issue was filed 2026-09-21, before plan files replaced `todo.md` blocks. |
| 5 | When does this build? | After PR 626 (lean `/build`) merges. This spec is written against that PR's `/build`, which created `routine-branches.md`. | assumed | Both change `/build/SKILL.md`; building first would conflict. |
| 7 | How much does a lane say about the skills it calls? | Only what that lane needs from the step: where it runs and whether it is skippable. What a skill does is said once, in its own `SKILL.md`. | assumed | Joao asked on 2026-12-23 why the leftovers survived; copied descriptions in five lanes are one reason. |
| 8 | Lean `/debug` in this PR or a separate plan? | In this PR, as slice 4. | user | Joao chose "Fold it into PR 627" on 2026-12-23. |
| 9 | How many candidate causes does the prelude require? | At least one alternative, with the check that ruled it out, instead of exactly three. | assumed | It keeps the guard against committing to the first hypothesis and drops a fixed count the evidence may not support. |
| 10 | Does the lean `/debug` need a comparison eval like PR 626 ran? | No. The behaviours are pinned by the existing tests, and the size bound measures the cut. | assumed | A 12-run comparison costs more than a prose rewrite whose behaviours tests already check; `/eval` can run one later if a regression shows. |
| 11 | How does this meet the standing-approval work (#467, spec `specs/standing-approval.md`, merged as PR 628)? | As already decided: `/debug` Phase 0.5 no longer waits for a yes and cites `.agents/references/asking-the-person.md`. Slices 1 and 4 start only after the standing-approval build has merged, because it edits `/build`'s and `/debug`'s `SKILL.md`; slice 4's lean rewrite keeps that citation and passes `tests/test-standing-approval.sh`. | assumed | The coordinator relayed on 2026-12-23 that PR 628 merged and its build has started. |
| 6 | Does #98's closure change anything here? | No. Routines stay prompts on the harness's own scheduling; this spec only changes what the `fix` and `perf` chains call. | assumed | Joao closed #98 to use native routine features, not hand-rolled ones. |

## Acceptance Criteria

- AC1: `.agents/skills/build/references/routine-branches.md` does not exist; `/build`'s `SKILL.md` names neither `routine/fix/` nor `/debug`, and its Phase 1.5 stops on a `blocked` verification map with no branch exception; `/build`'s pre-flight still stops and names `/plan` when the plan file or its spec is missing; `tests/test-lean-build-skill.sh` checks four conditional reference files and passes; and `tests/test-citations.sh` passes.
- AC2: `/debug` § Phase 3 states that a test failing its assertion returns to Phase 2, and that a test or verification that cannot start for a practical obstacle after the reproduction was confirmed goes to § *Canonical unattended escalation owner* as `verification-blocked` with `reproduction-state=reproduced`; `tests/test-routine-escalation-handoff.sh` asserts both on `/debug`, checks that the prelude, Phase 1, Phase 2 and Phase 3 each name the owner section instead of counting its mentions, and no longer reads `/build`.
- AC3: `/debug`'s report names `/quality-gate` and then `/wrap-up-session` as the next steps, and `/debug` still states once that the full suite runs at `/wrap-up-session`.
- AC4: `task-registry lanes perf` prints the chain `/perf -> /debug -> /quality-gate -> /wrap-up-session`; every lane file that names `/build` names `/plan` before it, which `tests/test-go-lanes.sh` checks over every lane file rather than a list, with `build` the one exception, while `tests/test-lane-catalogue.sh` has no "gate before `/build`" loop.
- AC5: `/perf` § Debug mode hands the baseline and expected number to `/debug`, which makes the fix with a test or measurement that fails at the baseline, and names no `/build`; `/debug` § *Issue intake* has a row for a `/perf` baseline; `/debug` § Phase 2 states that a test failing at the baseline is the failing proof when one can exhibit the slowness, and otherwise the baseline measurement, whose command and file the `**Regression test**:` line then names; `tests/test-perf.sh` asserts that `/perf` names no `/build`.
- AC6: `grep -rn --exclude='debug-owns-bug-fixes*' '/debug -> /build\|/debug → /build' .agents specs` prints nothing (the exclusion leaves out this spec, its review record and its plan page, which quote the old chain), `specs/workflow-routing.md`'s `[routines.skills]` example has no `fix = /debug, /build` line, and `specs/perf-audit-and-debug.md` and `specs/lean-build-skill.md` describe the lane and the reference files as they are after this change.
- AC7: `grep -rn --exclude='debug-owns-bug-fixes*' 'structural, anti-pattern' .agents specs` prints nothing; `grep -n '/debug`, `/build`' specs/lane-catalogue.md specs/go-front-door.md` prints nothing; `specs/lane-catalogue.md`'s `fix` example is the current `/debug` → `/quality-gate` → `/wrap-up-session` chain; and `fix.md` keeps its `/tdd` clause.
- AC8: `.agents/skills/debug/SKILL.md` is at most 1,500 words as GNU `wc -w` counts in the C locale (the measure `tests/word-count.sh` implements), and has no `## The Iron Law`, `## Key Principles`, `## Error Handling` or `## When the user says the approach is off` heading and no "Top-3" block; its prelude requires the reproduction, the picked cause with `file:line` and evidence level, and at least one alternative with the check that ruled it out; Phase 4 states that several root causes are fixed one at a time, each with its own bug document.
- AC9: `/debug` § Phase 5 lists the seven report contents in § Behavior instead of a template, among them the full suite as not run here and the next steps `/quality-gate` then `/wrap-up-session`; and `tests/test-doc-conventions.sh`, `tests/test-tdd-retirement.sh`, `tests/test-sweep-routines.sh` and `tests/test-routine-escalation-handoff.sh` pass with their pins on `/debug` checking the same behaviours as before.

How #161's criteria land: its first (`/debug` owns bug work end to end) is AC2 and AC3 plus `/debug` as it stands; its second (`/build` is no second phase) is AC1 and AC4; its third (the fix routine has no `/build`) already holds and `tests/test-go-lanes.sh` pins it; its fourth (one gate input) is Decision 1; its fifth (one regression run) is AC3; its sixth (tests) is the tests named in AC1–AC5 with the existing escalation and lane tests.

## Implementation Paths

- `.agents/skills/debug/SKILL.md` — the `verification-blocked` pairing in Phase 3, the `/perf` intake row and Phase 2 sentence, the report's next steps, and the lean rewrite.
- `.agents/skills/build/SKILL.md` — the pre-flight sentence and the Phase 1.5 clause about `routine/fix/` branches go.
- `.agents/skills/build/references/routine-branches.md` — deleted.
- `.agents/skills/perf/SKILL.md` — Debug mode hands the fix to `/debug`.
- `.agents/skills/task-registry/lanes/perf.md` — the perf chain.
- `.agents/skills/task-registry/lanes/fix.md`, `build.md`, `improve.md`, `refactor.md` (and `perf.md`) — each `/quality-gate` step names the skill without describing it.
- `specs/lane-catalogue.md`, `specs/go-front-door.md` — the `fix` example and the chain table rows.
- `specs/lean-build-skill.md`, `specs/perf-audit-and-debug.md`, `specs/workflow-routing.md` — the living contracts that cite the old chain or the deleted file.
- `tests/test-routine-escalation-handoff.sh`, `tests/test-lean-build-skill.sh`, `tests/test-lane-catalogue.sh`, `tests/test-go-lanes.sh`, `tests/test-perf.sh` — the checks above.
- `tests/test-doc-conventions.sh`, `tests/test-tdd-retirement.sh`, `tests/test-sweep-routines.sh` — their pins on `/debug`'s wording.
- `tests/fixtures/build-eval/README.md` — the comparison runbook's list of conditional reference files.

## Build Order

Sizing: 4 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 1: four systems (debug, build, tests, specs), because the rule moves from `/build` to `/debug` and the test and living spec that pin it must move in the same commit; slice 2: five systems (perf, task-registry, debug, specs, tests), because the lane, the skill, the intake row and the lane rule that tests them describe one chain and are only consistent together.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | Fix-routine blockers go to debug | `/build` loses its `routine/fix/` reference; `/debug` § Phase 3 carries the practical-obstacle rule and its report names the gate | `.agents/skills/debug/SKILL.md`, `.agents/skills/build/SKILL.md`, `.agents/skills/build/references/routine-branches.md`, `tests/test-routine-escalation-handoff.sh`, `tests/test-lean-build-skill.sh`, `tests/fixtures/build-eval/README.md`, `specs/lean-build-skill.md` | — | 1, 2, 3 | — | `bash tests/test-routine-escalation-handoff.sh && bash tests/test-lean-build-skill.sh && bash tests/test-citations.sh` | 7 files · 4 systems · 3 ACs |
| 2 | Slow paths fixed by debug | The `perf` lane and `/perf` Debug mode drop `/build`; one `/plan`-before-`/build` lane rule replaces the two lane loops; living specs updated | `.agents/skills/perf/SKILL.md`, `.agents/skills/task-registry/lanes/perf.md`, `.agents/skills/debug/SKILL.md`, `specs/perf-audit-and-debug.md`, `specs/workflow-routing.md`, `tests/test-lane-catalogue.sh`, `tests/test-go-lanes.sh`, `tests/test-perf.sh` | 1 | 4, 5, 6 | 4 | `bash tests/test-lane-catalogue.sh && bash tests/test-go-lanes.sh && bash tests/test-perf.sh` | 8 files · 5 systems · 3 ACs |
| 3 | Lanes name skills without describing them | Every lane's `/quality-gate` step keeps only where it runs and that it is non-skippable; `specs/lane-catalogue.md`'s `fix` example shows the current chain | `.agents/skills/task-registry/lanes/fix.md`, `.agents/skills/task-registry/lanes/build.md`, `.agents/skills/task-registry/lanes/improve.md`, `.agents/skills/task-registry/lanes/refactor.md`, `.agents/skills/task-registry/lanes/perf.md`, `specs/lane-catalogue.md`, `specs/go-front-door.md` | 2 | 7 | — | `bash tests/test-lane-catalogue.sh && bash tests/test-go-lanes.sh && bash tests/test-slice-close-checks.sh && bash tests/test-routines-contract.sh` | 7 files · 2 systems · 1 AC |
| 4 | Lean debug skill | `/debug` states outcomes and reasons; no Iron Law, Top-3 template, report template, Key Principles or Error Handling; at most 1,500 words | `.agents/skills/debug/SKILL.md`, `tests/test-doc-conventions.sh`, `tests/test-tdd-retirement.sh`, `tests/test-sweep-routines.sh`, `tests/test-routine-escalation-handoff.sh` | 1, 2 | 8, 9 | — | `bash tests/test-doc-conventions.sh && bash tests/test-tdd-retirement.sh && bash tests/test-sweep-routines.sh && bash tests/test-routine-escalation-handoff.sh && bash tests/test-standing-approval.sh` | 5 files · 2 systems · 2 ACs |

Build prompt:

```
Invoke `/build` for `specs/debug-owns-bug-fixes.md`.
Plan: `## Plan: debug-owns-bug-fixes` in `tasks/plans/debug-owns-bug-fixes.md`, 4 slices, ready set 1.
Files: .agents/skills/debug/SKILL.md, .agents/skills/build/SKILL.md, .agents/skills/build/references/routine-branches.md, .agents/skills/perf/SKILL.md, .agents/skills/task-registry/lanes/perf.md, .agents/skills/task-registry/lanes/fix.md, .agents/skills/task-registry/lanes/build.md, .agents/skills/task-registry/lanes/improve.md, .agents/skills/task-registry/lanes/refactor.md, specs/lane-catalogue.md, specs/go-front-door.md, specs/lean-build-skill.md, specs/perf-audit-and-debug.md, specs/workflow-routing.md, tests/test-routine-escalation-handoff.sh, tests/test-lean-build-skill.sh, tests/fixtures/build-eval/README.md, tests/test-lane-catalogue.sh, tests/test-go-lanes.sh, tests/test-perf.sh, tests/test-doc-conventions.sh, tests/test-tdd-retirement.sh, tests/test-sweep-routines.sh.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints:
- Decision 11: start slices 1 and 4 only after the standing-approval build (#467) has merged; if `/debug` still says "wait for confirmation" on master, stop and report.
- Decision 5: PR 626 merged as 9c084e7 and the spec was checked against it; if `.agents/skills/build/references/routine-branches.md` is already gone on master, stop and report.
- Decision 1: add no new quality-gate input contract; the receipt is the shared hand-off.
- Leave `tasks/eval-results/lean-build/2026-12-22/` and `tests/test-lean-build-results.sh` as they are.
```
