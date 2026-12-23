## Plan: debug-owns-bug-fixes
> Spec: specs/debug-owns-bug-fixes.md
> Issue: #161

### Slice 1/4 — Fix-routine blockers go to debug
- [ ] Fix-routine blockers go to debug — `/build` loses its `routine/fix/` reference; `/debug` § Phase 3 carries the practical-obstacle rule and its report names the gate

### Slice 2/4 — Slow paths fixed by debug
- [x] Slow paths fixed by debug — the `perf` lane and `/perf` Debug mode drop `/build`; one `/plan`-before-`/build` lane rule replaces the two lane loops; living specs updated

> Handover: Built before slice 1 because slice 1 waits on the standing-approval build and slice 2 shares only `/debug`'s file with it, in sections slice 1 does not touch. The perf lane now has 6 steps (`/debug` makes the fix, the gate step runs on its own). The `/plan`-before-`/build` rule lives once in `tests/test-go-lanes.sh` over every lane file (`build` excepted, with a non-vacuity count); `tests/test-lane-catalogue.sh` lost its loop. `/debug`'s intake table header is now "Input", with the `/perf debug` baseline row; Phase 2 has the baseline-as-red-proof sentence. `specs/workflow-routing.md` line 175's example chain also changed (AC6's grep caught it).

### Slice 3/4 — Lanes name skills without describing them
- [x] Lanes name skills without describing them — every lane's `/quality-gate` step keeps only where it runs and that it is non-skippable; `specs/lane-catalogue.md`'s `fix` example shows the current chain

> Handover: `build`, `improve` and `refactor` keep "runs inside the build's Phase 3; the row records where it ran"; `fix` keeps only its `/tdd` clause; `perf`'s gate step was already trimmed in slice 2. `specs/lane-catalogue.md`'s `fix` example now has three steps, and its chain table and `specs/go-front-door.md` drop `/build` from the `fix` and `perf` rows. Left alone: `fix.md` step 1 still says "the prelude stops before any edit until a candidate is confirmed", which describes `/debug` and is the standing-approval build's to change.

### Slice 4/4 — Lean debug skill
- [ ] Lean debug skill — `/debug` states outcomes and reasons; no Iron Law, Top-3 template, report template, Key Principles or Error Handling; at most 1,500 words
