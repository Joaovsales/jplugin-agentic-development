## Plan: debug-owns-bug-fixes
> Spec: specs/debug-owns-bug-fixes.md
> Issue: #161

### Slice 1/4 — Fix-routine blockers go to debug
- [x] Fix-routine blockers go to debug — `/build` loses its `routine/fix/` reference; `/debug` § Phase 3 carries the practical-obstacle rule and its report names the gate

> Handover: Built after slices 2 and 3, once the standing-approval build merged (PR 635). `routine-branches.md` is deleted; `/build` names neither `routine/fix/` nor `/debug` (3,472 words). `/debug` § Phase 3 holds the `verification-blocked` / `reproduction-state=reproduced` sentence with the owner name on one line; the report's last line reads "Next: /quality-gate, then /wrap-up-session." `tests/test-routine-escalation-handoff.sh` now checks `section_body` of `## Phase 0.5`, `## Phase 1`, `## Phase 2` and `## Phase 3` for the owner name, so slice 4 must keep those four heading prefixes and an owner mention in each. `specs/lean-build-skill.md` still says "four conditions no fixture meets" where it describes the recorded 2026-12-22 comparison, which named four.

### Slice 2/4 — Slow paths fixed by debug
- [x] Slow paths fixed by debug — the `perf` lane and `/perf` Debug mode drop `/build`; one `/plan`-before-`/build` lane rule replaces the two lane loops; living specs updated

> Handover: Built before slice 1 because slice 1 waits on the standing-approval build and slice 2 shares only `/debug`'s file with it, in sections slice 1 does not touch. The perf lane now has 6 steps (`/debug` makes the fix, the gate step runs on its own). The `/plan`-before-`/build` rule lives once in `tests/test-go-lanes.sh` over every lane file (`build` excepted, with a non-vacuity count); `tests/test-lane-catalogue.sh` lost its loop. `/debug`'s intake table header is now "Input", with the `/perf debug` baseline row; Phase 2 has the baseline-as-red-proof sentence. `specs/workflow-routing.md` line 175's example chain also changed (AC6's grep caught it).

### Slice 3/4 — Lanes name skills without describing them
- [x] Lanes name skills without describing them — every lane's `/quality-gate` step keeps only where it runs and that it is non-skippable; `specs/lane-catalogue.md`'s `fix` example shows the current chain

> Handover: `build`, `improve` and `refactor` keep "runs inside the build's Phase 3; the row records where it ran"; `fix` keeps only its `/tdd` clause; `perf`'s gate step was already trimmed in slice 2. `specs/lane-catalogue.md`'s `fix` example now has three steps, and its chain table and `specs/go-front-door.md` drop `/build` from the `fix` and `perf` rows. Left alone: `fix.md` step 1 still says "the prelude stops before any edit until a candidate is confirmed", which describes `/debug` and is the standing-approval build's to change.

### Slice 4/4 — Lean debug skill
- [x] Lean debug skill — `/debug` states outcomes and reasons; no Iron Law, Top-3 template, report template, Key Principles or Error Handling; at most 1,500 words

> Handover: `/debug` is 1,498 words (2,168 before this slice). Kept headings: Pre-Flight, Issue intake, Canonical owner, Phase 0.5 (full name, pinned by `tests/test-standing-approval.sh`), Phases 1 to 5, the fix block and § *When the evidence stops changing*. The "approach is off" section merged into the prelude's redirect rule; the "several root causes" rule opens Phase 4; the report is a seven-item list. New pins for AC8 and AC9 sit in `tests/test-doc-conventions.sh` beside the other `/debug` pins, and the old "Full suite: [not run here" pin now reads "the full suite as not run here". Dropped, as restatements: the store's track descriptions, the escalation command's record list, `/build`'s stall steps (still cited), and "`/build` is not involved".
