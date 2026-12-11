## Plan: One file per plan and per session
> Spec: specs/per-session-task-files.md
> Issue: #381

### Slice 1/4 — Plan files
- [x] Plan files — `/slice` writes `tasks/plans/<feature>.md`; `slice.py` and `/task-registry` read it
> Handover: `slice.py ready`/`link` take `--plan <file>`, `link --plans <dir>` reads every plan file; `registry.index.load_task_index` is the one index over `tasks/todo.md` and `tasks/plans/*.md` (`writer_for(id)` names the file an edit lands in), `refuse_problems` replaced `load_index_strict`; `upsert --plan <file>` adds a row to a plan file and refuses a path that is no plan file. `validate` keeps `--index` unchanged (AC 2).

### Slice 2/4 — Active plan rule
- [x] Active plan rule — one rule for the banner, pre-compact, session-viz, `/yolo` and `spec-reconcile.py`
> Handover: the rule is `slice.active_plan` behind `slice.py active [--spec S] [--display]`; the hooks find slice.py beside themselves (`$(dirname BASH_SOURCE)/../skills/...`), session-viz runs it through `$.process.run`, and `spec-reconcile.py discover --session-spec <spec>` is how wrap-up names the recorded spec (slice 3 wires it into the skill). Plans with no `> Spec:` line count as plans here.
> [AMBIGUITY] Where spec-reconcile.py gets the session's recorded spec | options: A) a `--session-spec` flag wrap-up passes B) infer it from the plan files the changeset touched | picked: A | reason: the spec says recorded, and the build prompt names the spec, so the session passes it rather than the script guessing

### Slice 3/4 — Session files
- [x] Session files — `/wrap-up-session` writes `tasks/sessions/`; the pre-push gate reads it
> Handover: the gate reads every `## Session Summary` heading in the pushed tree with one `git grep -h` over `tasks/sessions/*.md` and `tasks/todo.md`, through the same hex loop; a repo with `tasks/sessions/` and no `tasks/todo.md` is still gated. Wrap-up passes `--session-spec` to spec-reconcile and `--plan` to the deferral upsert. Slice 4 must not union-merge or add a driver for the new paths (`test-task-files-merge.sh` checks `git check-attr`).

### Slice 4/4 — Migration
- [x] Migration — `migrate_task_files.py` empties `tasks/todo.md` of plans and summaries
> Handover: a section ends at any `# ` heading or a `## Plan:/Session Summary/Tidy:/Deferred/Lane:/Fix:` heading, so `## Task n` subsections stay with their plan; an H1 `# Plan:` is a plan too and gets the `## Plan:` heading; the file's leading H1 title is part of the index part. Duplicate slugs take `-2`, `-3`; a no-spec plan takes the title slug plus the pre-migration sha. `--from` reads the marker's sha and moves only what differs from `git show <sha>:tasks/todo.md`. This repository's migration is its own commit.
> [AMBIGUITY] Which headings end a plan block during migration | options: A) any `##` or `#` heading B) only the known section kinds, so `## Task n` subsections stay in their plan C) the next `## Plan:` heading, as slice.py reads a block | picked: B | reason: A strands a plan's task subsections in tasks/todo.md and C would carry the session summaries between blocks into plan files
