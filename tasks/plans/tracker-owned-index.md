## Plan: tracker-owned-index
> Spec: specs/tracker-owned-index.md
> Issue: #550

### Slice 1/5 — Tracker-owned writes
- [x] Tracker-owned writes — under a declared GitHub provider upsert adds no row, --plan links the feature issue, a published pending record loses its details file

> Dispatched: attempt 1 · gate base 44dde51 · 2026-12-22T20:50Z · returned 2026-12-22T21:20Z

> Handover: landed 44dde51..HEAD — `index_owner(selection)` in config.py (FILE_INDEX/TRACKER_INDEX); `Registry.index_owner` set in task-registry.py main (a `--provider` flag counts as explicit); upsert under a tracker index never appends a row (`_sync_index(append=False)` returns `NO_ROW`), publishes a pending record from its body, removes the details file after `get_task` reads the issue back, and with `--plan` links under the feature issue via `link_parent`.
> Do not re-derive: `is_pending(task, row=None)` and `feature_issue_ref(plan_text, spec_path)` live in registry/index.py; detail files' own `status:` is stale for done rows, so `is_pending` also reads the row; the gh mock now saves a created issue as issue-<n>.json (id 900000+n) so readbacks and sub-issue links work; approval is required unless the operator trusts config, so tracker tests pass `--approve`.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: registry/detail.py, task-registry.py, tests/fixtures/task-registry/gh, tests/test-task-registry-cli.sh, tests/test-task-registry-structure.sh; untouched: tests/test-task-registry-regressions.sh. gate integrity: one ASSERTION_DELETED at test-task-registry-cli.sh:665, rewritten for the intended behaviour change (a fresh task under declared GitHub adds no row).
> Open: a `--plan` deferral that lands pending gets no parent link; it is linked only if a later publishing upsert passes `--plan` again.

### Slice 2/5 — One read for open work
- [x] One read for open work — task-registry list prints the index from the tracker or the files, with pending records

> Dispatched: attempt 1 · gate base 5189ee5 · 2026-12-22T21:25Z · returned 2026-12-22T21:45Z

> Handover: landed 5189ee5..HEAD — `task-registry list [--all] [--offline]` (`Registry.list_open` in detail.py); `TrackerProvider.list_tasks(open_only=False)`, GitHub asks `state=open` when set; SKILL.md § `list`, configuration.md § *Where the index lives*, progressive-disclosure and the template name the tracker index.
> Do not re-derive: output starts `index: tracker (github)` or `index: file (tasks/todo.md and tasks/plans/)`, rows are `render_row` lines, pending records follow a `pending:` line as `  <id> — <title> (tasks/details/<id>.md)`, the last line is `<n> open, <m> pending publication` (offline under a tracker: `<m> pending publication`). `--offline` never calls `select_provider`, so it never runs gh; under a file index it prints the open rows, so a hook counts `[ ]`/`[~]`/`[!]` boxes from it.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/tracker-owned-index.md (the slice 1 close). gate integrity: clean.

### Slice 3/5 — Offline banner
- [x] Offline banner — the hooks print the tracker line and pending count offline, and count local rows correctly

> Dispatched: attempt 1 · gate base 79b5e2c · 2026-12-22T21:50Z · returned 2026-12-22T22:00Z

> Handover: landed 79b5e2c..HEAD — session-start.sh and pre-compact.sh run `task-registry list --offline` and branch on its first line (`index: tracker…`); tracker banner line `📋  TASKS  GitHub issues — task-registry list · <m> pending publication in tasks/details/`; compact restore under a tracker reads only the active plan; pre-compact writes `## Open Work (GitHub issues — task-registry list)` with the pending records and the tracker resume steps.
> Do not re-derive: the file-index banner keeps its own route-lane-aware row scan (not `list` output) with the `(- )?` bullet fixed, so legacy lane-block handling is unchanged; no python or a missing registry script falls back to the file branch.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none. gate integrity: clean.

> [AMBIGUITY] The file-index banner keeps its own row scan instead of printing `list --offline`'s rows | options: A) keep the hook's route-lane-aware scan, fix the bullet match B) print `list --offline` rows | picked: A | reason: `list` does not know the legacy route-lane block the banner excludes, and A keeps every existing banner test as is

### Slice 4/5 — Readers use the index
- [x] Readers use the index — every skill reads open work through list; ledgers move to the host checklist

> Dispatched: attempt 1 · gate base f5aab0e · 2026-12-22T22:05Z · returned 2026-12-22T22:30Z

> Handover: landed f5aab0e..HEAD — every skill and reference outside the allow-list names the task index (`task-registry list`) instead of `tasks/todo.md`; `/sweep` and `/tidy` ledgers live in the host's own checklist; `/go` writes lane blocks to `tasks/lanes/<branch-slug>.md` and `/wrap-up-session` passes that path to `run_ledger.py record --lane-from`; AGENTS.md and README describe both index homes.
> Do not re-derive: the AC8 sweep in test-doc-conventions.sh excludes the task-registry, sync and tidy skill dirs and `migrate_task_files.py`; tidy is allowed because its `registers` check detects the old layout, which test-doc-conventions pins; memory-maintain now names "the index file `doctor` prints", not the path.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: .agents/skills/build/references/run-ledger.md, .agents/skills/build/scripts/run_ledger.py, tests/test-run-ledger.sh (the lane path they name); untouched: tests/test-sweep-handoff.sh, tasks/lanes/** (no lane recorded on this branch). The outcome ran the slice's Verify command plus test-run-ledger.sh: the full affected run fails only test-gate-integrity.sh's "clean filter fixture" assertion, which fails identically on the base commit 44dde51 (environment, not this change). gate integrity: clean.

> [AMBIGUITY] `/tidy` still names `tasks/todo.md` in its `registers` check | options: A) add tidy to AC8's allow-list B) reword the check | picked: A | reason: the check detects the old layout, the same job that puts /sync on the list, and test-doc-conventions pins its row

### Slice 5/5 — Retire the index
- [x] Retire the index — retire-index converts tasks/todo.md, /sync and doctor name it, this repository is retired

> Dispatched: attempt 1 · gate base b75f3ff · 2026-12-22T22:35Z · returned 2026-12-22T22:55Z

> Handover: landed b75f3ff..HEAD — `task-registry retire-index [--apply]` (registry/retire.py); doctor's `index:` line names the tracker and a `notice:` for a leftover file; `/sync` Step 6.5.1 prints the command; this repository's tasks/todo.md is retired in its own commit (5 rows already issues, 4 of them drift on closed issues; 11 pending records kept; `task.c2` written for the plain OpenRouter row; 2 stale record statuses closed).
> Do not re-derive: `git show dad90d0:tasks/todo.md` recovers the retired file; `list --offline` now counts 16 pending records, 3 of them files no row ever pointed at (route.finalize-discards-lane-completion, simplify.agents-skills-tidy-skill-md…, tidy.tests-test-sync-retirement-sh…). Publishing them is Q1, which waits on the owner.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none. The full affected run fails only test-gate-integrity.sh's "clean filter fixture" assertion, which fails identically on the base commit 44dde51. gate integrity: clean.

> [AMBIGUITY] Records whose own status said open while their todo row said done | options: A) close their status to match the row B) leave every record untouched as AC6's wording says | picked: A | reason: the row held the true status and is deleted, so B would turn finished work into "pending publication" forever; records already history are untouched
