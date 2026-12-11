## Plan: register `tidy` as a producer routine
> Spec: specs/tidy-skill.md § Out of scope (the host routine) — this is that host work
> Branch: feat/tidy-routine off origin/master 4637138 (#138 merged), own worktree
> Requested 2026-09-15 after #138 merged: "set the skill as a routine and run the routine for the first time"

[x] TDD: tests/test-routine-branch.sh RED -> `tidy` in CONTRACT_ROUTINES; `routine/tidy/20260915-sweep` round-trips
[x] TDD: tests/test-routines-contract.sh RED -> routines.md has a `tidy` table row and a `### tidy — steps` section that does not restate /wrap-up-session
[x] TDD: tests/test-routine-selectors.sh -> PRODUCER_ROUTINES names janitor,architect,tidy; `select --routine tidy` exits 2 naming "producer"
[x] TDD: tests/test-sweep-routines.sh -> wrap-up linkage table has the `routine/tidy/<YYYYMMDD>-sweep` row and `chore(tidy):` title; routine-prompts/tidy.md exists (<25 lines, names /tidy, says sub-agent, no repo name, parity copy); README routes tidy
[x] TDD: tests/test-doc-conventions.sh -> tidy SKILL.md names its branch and prompt file
[x] GREEN -> routine_branch.py + registry config.py vocabularies; routines.md (row, producers paragraph, spine step 3, tidy section, edge row); wrap-up parser row; routine-prompts/tidy.md + README row and checklist bullet; tidy SKILL.md host paragraph; tasks/concepts.md counts; byte-identical .claude copies
[ ] Cloud routine: update the existing `tidy` routine (trig_0156hDQVc2Qp5MuUx6j7ttxF) with routine-prompts/tidy.md, Planner-tier model, weekly cron; enable and run once after this PR merges; verify the run opened `chore(tidy): <date>` from `routine/tidy/<YYYYMMDD>-sweep` with the record under tasks/sweeps/
