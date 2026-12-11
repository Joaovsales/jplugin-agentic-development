## Plan: One file per plan and per session
> Spec: specs/per-session-task-files.md
> Issue: #381

### Slice 1/4 — Plan files
- [ ] Plan files — `/slice` writes `tasks/plans/<feature>.md`; `slice.py` and `/task-registry` read it

### Slice 2/4 — Active plan rule
- [ ] Active plan rule — one rule for the banner, pre-compact, session-viz, `/yolo` and `spec-reconcile.py`

### Slice 3/4 — Session files
- [ ] Session files — `/wrap-up-session` writes `tasks/sessions/`; the pre-push gate reads it

### Slice 4/4 — Migration
- [ ] Migration — `migrate_task_files.py` empties `tasks/todo.md` of plans and summaries
