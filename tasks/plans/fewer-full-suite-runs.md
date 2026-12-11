## Plan: fewer-full-suite-runs
> Spec: specs/fewer-full-suite-runs.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/178

### Slice 1/4 — Cached suite runner
- [x] Cached suite runner <!-- task-id: plan.specs-fewer-full-suite-runs-md.cached-suite-runner --> — Slice 1/4 of #178: `cached-suite.sh` reuses a green run per working tree and command, and refuses a second concurrent s… ([#183](https://github.com/Joaovsales/jplugin-agentic-development/issues/183))
  [x] TDD: tests/test-cached-suite.sh § reuse — first run passes output and status through; second run on the same tree and command prints `cached-suite: reused green run` without running; a red run is not recorded; an edited file, an untracked new file and a different command each run again -> `.agents/skills/build/scripts/cached-suite.sh`: working-tree key via temporary index (`GIT_INDEX_FILE`, `git add -A`, `git write-tree`) plus the hashed command; records under `$(git rev-parse --git-common-dir)/cached-suite/`; uncached with a stderr note outside a git repo (AC 1)
  [x] TDD: tests/test-cached-suite.sh § lock — a second invocation while one runs exits 3 with `cached-suite: a suite is already running` and starts nothing; a lock naming a dead pid is reclaimed -> `mkdir` lock with pid and start time, removed on exit trap, `kill -0` staleness check (AC 2)

> Handover: landed cddf272..5362005 — `.agents/skills/build/scripts/cached-suite.sh -- <cmd>` (100755) and `tests/test-cached-suite.sh` (32 assertions green)
> Do not re-derive: the lock is taken before the cache lookup, so even a would-be reuse exits 3 while a suite runs; the lock is `<common-dir>/cached-suite/lock/owner` = `<pid> <ISO UTC>`, taken by `mkdir` as the atomic test-and-set with the owner line written right after, removed only by the process the owner line names; an ownerless lock over a minute old is stale (449765d, 1cf575a); key = temp-index `write-tree` (seeded from a copy of the real index) + `git hash-object` of the NUL-joined argv; reuse line is `cached-suite: reused green run of <argv joined by spaces> on tree <sha> from <YYYY-MM-DD HH:MM:SS UTC>`; exit 2 on usage or an unhashable tree
> Surface: none undeclared in cddf272..5362005

### Slice 2/4 — Affected-test selector
- [x] Affected-test selector <!-- task-id: plan.specs-fewer-full-suite-runs-md.affected-test-selector --> — Slice 2/4 of #178: `tests/affected.sh` lists and runs the test files a change touches; `tests/run.sh` takes named files ([#180](https://github.com/Joaovsales/jplugin-agentic-development/issues/180))
  [x] TDD: tests/test-run-sh.sh § named files — `bash tests/run.sh tests/test-alpha.sh` runs only that file; no arguments runs every file as before; a missing named path exits 2 -> positional file arguments in `tests/run.sh` (AC 3)
  [x] TDD: tests/test-affected.sh — in a fixture repo: a changed test file, an added untracked test file and a test naming a changed path verbatim are listed sorted and unique; an unrelated test is not; a change to `tests/lib.sh`, `tests/run.sh` or `tests/affected.sh` lists every file; no change prints `affected: none` and exits 0; `--run` runs the list through `tests/run.sh` -> `tests/affected.sh <base> [--run]` (AC 3)

> Handover: landed 5362005..53f0f94 — `tests/run.sh [--jobs N] [file ...]` (missing path exits 2) and `tests/affected.sh [--run] <base>` (either argument order; unknown base exits 2); `tests/test-affected.sh` 15 and `tests/test-run-sh.sh` 41 assertions green
> Do not re-derive: the declared command for slice 3 is `bash tests/affected.sh --run {base}`; any change to `tests/run.sh`, `tests/lib.sh` or `tests/affected.sh` selects every file, so on this branch the affected run is still the whole suite until the base moves past 53f0f94; `git diff` runs with `core.safecrlf=false` because the Windows CRLF warning otherwise lands in the list
> Surface: none undeclared in 5362005..53f0f94

### Slice 3/4 — Build runs affected tests
- [x] Build runs affected tests <!-- task-id: plan.specs-fewer-full-suite-runs-md.build-runs-affected-tests --> — Slice 3/4 of #178: `/build` runs the full suite only at its cached baseline and the declared affected-test command ever… ([#181](https://github.com/Joaovsales/jplugin-agentic-development/issues/181)) (blocked-by: plan.specs-fewer-full-suite-runs-md.cached-suite-runner, plan.specs-fewer-full-suite-runs-md.affected-test-selector)
  [x] TDD: tests/test-doc-conventions.sh § fewer full runs (build) — pre-flight baseline names `cached-suite.sh` and records the base SHA; Step 3, the slice close, the parallel barrier, Phase 2 and the post-quality-gate step name the `Affected tests:` command with `{base}` and the declared-none fallback; "Full test suite after every task" is gone -> rewrite those `/build` steps and Key Principles (AC 4)
  [x] TDD: tests/test-doc-conventions.sh § affected declaration — `AGENTS.md` below the end marker carries `Affected tests: bash tests/affected.sh --run {base}` -> add the line under § Project-Specific Rules (AC 7)

> Handover: landed 53f0f94..cc18008, amended by 449765d — `/build` pre-flight records the base SHA, runs the baseline through `cached-suite.sh`, and resolves the affected-test command; Step 3, the parallel barrier, Slice Close, Phase 2 (renamed "Affected-Test Validation") and Phase 3 run it; `AGENTS.md` § Test Commands declares `Full suite: bash tests/run.sh` and `Affected tests: bash tests/affected.sh --run {base}`
> Do not re-derive: the design review made the full-suite command a declaration too (the cache key hashes argv, so five skills spelling it by hand would miss) and put the affected run behind the lock; `tests/test-skill-invocation-chain.sh` anchors Phase 2 on `^## Phase 2 .*Validation`
> Surface: +tests/test-skill-invocation-chain.sh (Phase 2 heading anchor), reported as [SURFACE]

### Slice 4/4 — Wrap-up and pipelines use the cache
- [x] Wrap-up and pipelines use the cache <!-- task-id: plan.specs-fewer-full-suite-runs-md.wrap-up-and-pipelines-use-the-cache --> — Slice 4/4 of #178: `/wrap-up-session`, `/yolo` and `/auto-push` run full suites through the cache; `/build` and `/wrap-… ([#182](https://github.com/Joaovsales/jplugin-agentic-development/issues/182)) (blocked-by: plan.specs-fewer-full-suite-runs-md.build-runs-affected-tests)
  [x] TDD: tests/test-doc-conventions.sh § fewer full runs (wrap-up, pipelines) — `/wrap-up-session` Step 6 and the Step 7.5 merged-result run, `/yolo` and `/auto-push` pre-flight baselines name `cached-suite.sh` -> one sentence each (AC 5)
  [x] TDD: tests/test-doc-conventions.sh § one suite, no polling — `/build` and `/wrap-up-session` forbid any test run while a suite runs and forbid foreground `sleep` or poll loops, and launch the full suite in the background waiting on its completion notification -> a shared rule paragraph in each (AC 6)
  [x] Verify: `gh run list --workflow tests.yml --status success --limit 10` — every run under 2 min, so `timeout-minutes: 15` exceeds the Linux suite time; `tests.yml` unedited (AC 8)

> Handover: landed cc18008..73b0944, amended by 449765d — `/wrap-up-session` Step 6 and the Step 7.5 merged-result run, `/yolo` and `/auto-push` baselines go through `cached-suite.sh -- <the declared Full suite: command>`; `/build` pre-flight and `/wrap-up-session` Step 6 carry the "One suite at a time, no polling." paragraph; AC 8: the last ten green `tests.yml` runs took 45–64 s, `tests.yml` unedited
> Do not re-derive: the no-polling paragraph is duplicated in two skills on purpose within this surface (a shared reference file was reported, not applied); red proven by running the new `test-doc-conventions.sh` on the cddf272 tree — exactly the 38 new assertions failed
> Surface: none undeclared in cc18008..73b0944
