## Plan: slice-close-checks
> Spec: specs/slice-close-checks.md
- [ ] slice-close-checks <!-- task-id: plan.specs-slice-close-checks-md -->

### Slice 1/4 — Declared checks
- [ ] Declared checks — `Lint:` and `Typecheck:` lines are documented and run at Slice Close and in Phase 3; nothing is run when none is declared

> Dispatched: attempt 1 · gate base 35385f43f727a8438ff1feb6ffe169c55694d27c · 2026-12-21T15:07:42Z

### Slice 2/4 — Test first column
- [ ] Test first column — the Build Order template carries a `Test first` column with the rule for filling it, and `slice.py` accepts a table with or without it

> Dispatched: attempt 1 · gate base 35385f43f727a8438ff1feb6ffe169c55694d27c · 2026-12-21T15:07:42Z

### Slice 3/4 — Tests at slice close
- [ ] Tests at slice close — `/build`, the delegated-slice brief and `/tdd` require a passing test per criterion at slice close and test-first only for marked criteria

### Slice 4/4 — Other statements of the rule
- [ ] Other statements of the rule — the workflow summary, the lanes, the routine prompt, `/yolo` and `/auto-push` describe a slice closing on passing tests and declared checks
