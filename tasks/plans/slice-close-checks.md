## Plan: slice-close-checks
> Spec: specs/slice-close-checks.md
- [ ] slice-close-checks <!-- task-id: plan.specs-slice-close-checks-md -->

### Slice 1/4 — Declared checks
- [x] Declared checks — `Lint:` and `Typecheck:` lines are documented and run at Slice Close and in Phase 3; nothing is run when none is declared

> Dispatched: attempt 1 · gate base 35385f43f727a8438ff1feb6ffe169c55694d27c · 2026-12-21T15:07:42Z · returned 2026-12-21T15:19:30Z

> Handover: landed 20f5c96..e880d04 — `AGENTS.md` step 4 documents optional `Lint: <command>` / `Typecheck: <command>` lines (the `cached-suite.sh` internals sentence and the exit-3 sentence were cut to pay for it, 16212 of 16384 bytes); `/build` § Slice Close has a **Declared checks.** paragraph run before `slice_outcome.py`, Phase 3 re-runs them, Phase 2's "Run linter / type checker if configured" is gone; `tests/test-slice-close-checks.sh` created
> Do not re-derive: Slice Close's checkpoint sentence now reads "run the declared checks, then `slice_outcome.py`"; `test-doc-conventions.sh` keeps only the "background task's completion" pin on AGENTS.md (gate integrity reports that deletion as ASSERTION_DELETED, expected); on this host the affected tests need `TEST_IN_DOCKER=1 TEST_FILE_TIMEOUT=600` (clean-filter fixture fails natively)
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/slice-close-checks.md (the plan file itself)

### Slice 2/4 — Test first column
- [x] Test first column — the Build Order template carries a `Test first` column with the rule for filling it, and `slice.py` accepts a table with or without it

> Dispatched: attempt 1 · gate base 35385f43f727a8438ff1feb6ffe169c55694d27c · 2026-12-21T15:07:42Z · returned 2026-12-21T15:26:10Z

> Handover: landed e880d04..521cf0d — `/slice` § 3's Build Order template has a `Test first` column between `ACs` and `Verify`, with a paragraph on when to mark a criterion; `tests/fixtures/slice/test-first/` (spec + plan) and a `test-slice.sh` section prove `validate` and `ready` exit 0 with and without the column
> Do not re-derive: `slice.py` finds columns by header name, so no parser change was needed (decision 9); the visual plan page (`visual-plan/scripts/plan_build.py`) shows named fields only and does not show the new column — outside every slice's Surface, left as is
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none

### Slice 3/4 — Tests at slice close
- [x] Tests at slice close — `/build`, the delegated-slice brief and `/tdd` require a passing test per criterion at slice close and test-first only for marked criteria

> Dispatched: attempt 1 · gate base b896b3e6aa1c1cda1020f7ee377e160bceadc9d8 · 2026-12-21T15:26:40Z · returned 2026-12-21T15:36:20Z

> Handover: landed 521cf0d..067ed59 — `/build` (description, intro, Step 1, delegation prompt, Step 2, Slice Close) and `delegated-slice.md` require a passing test per criterion and send only `Test first` criteria through `/tdd`; the delegation prompt carries the slice's `Test first` cell; `/tdd` lost its Iron Law, delete-the-code line and red-flags list, kept the loop and Prove-It, and its description names when it is called; README skills table regenerated
> Do not re-derive: the `## Phase 1 — Slice Execution (TDD Loop)` heading is kept (test-doc-conventions pins it and lean-build-skill keeps phase headings); `/debug`, the `fix` lane and the `fix` routine prompt are untouched (decision 7); `test-tdd-retirement.sh` now pins `## The Loop` in place of the red-flags list and the new `/build` → `/tdd` sentence
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: untouched: tests/test-doc-conventions.sh (no pin there named the reworded text)

### Slice 4/4 — Other statements of the rule
- [x] Other statements of the rule — the workflow summary, the lanes, the routine prompt, `/yolo` and `/auto-push` describe a slice closing on passing tests and declared checks

> Dispatched: attempt 1 · gate base ee75cca3e6ce8d758533a1404a172b3aa2eea555 · 2026-12-21T15:36:40Z · returned 2026-12-21T15:42:30Z

> Handover: landed 067ed59..4b4b5ab — AGENTS.md step 4 replaces "Each task: failing test → … → `[x]`" with a passing test per criterion and test-first only where `/slice` marks it, and the slice close names the declared checks (16288 of 16384 bytes); README's diagram, mermaid node, Iron Laws and intro lines, the improve and build lanes, the improve routine prompt, `/yolo` and `/auto-push` say a slice closes on passing tests and declared checks
> Do not re-derive: none of `test-doc-conventions.sh`, `test-routines-contract.sh` or `test-go-lanes.sh` pinned the old wording, so the AC6 pins live in `tests/test-slice-close-checks.sh` alone; README's "Rationalization Tables" paragraph became "Evidence at the slice boundary" (beyond AC6)
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: untouched: tests/test-doc-conventions.sh, tests/test-routines-contract.sh, tests/test-go-lanes.sh
