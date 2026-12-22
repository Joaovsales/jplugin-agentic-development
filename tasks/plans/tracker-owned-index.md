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
- [ ] One read for open work — task-registry list prints the index from the tracker or the files, with pending records

### Slice 3/5 — Offline banner
- [ ] Offline banner — the hooks print the tracker line and pending count offline, and count local rows correctly

### Slice 4/5 — Readers use the index
- [ ] Readers use the index — every skill reads open work through list; ledgers move to the host checklist

### Slice 5/5 — Retire the index
- [ ] Retire the index — retire-index converts tasks/todo.md, /sync and doctor name it, this repository is retired
