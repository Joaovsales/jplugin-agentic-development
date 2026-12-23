---
status: built
issue: 550
implementation_paths:
  - .agents/skills/task-registry/scripts/task-registry.py
  - .agents/skills/task-registry/scripts/registry/config.py
  - .agents/skills/task-registry/scripts/registry/index.py
  - .agents/skills/task-registry/scripts/registry/upsert.py
  - .agents/skills/task-registry/scripts/registry/detail.py
  - .agents/skills/task-registry/scripts/registry/retire.py
  - .agents/skills/task-registry/scripts/registry/providers/base.py
  - .agents/skills/task-registry/scripts/registry/providers/github.py
  - .agents/skills/task-registry/scripts/registry/providers/local.py
  - .agents/skills/task-registry/SKILL.md
  - .agents/skills/task-registry/references/configuration.md
  - .agents/skills/task-registry/references/progressive-disclosure.md
  - .agents/skills/task-registry/templates/task-tracking.md
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/sweep/SKILL.md
  - .agents/skills/slice/SKILL.md
  - .agents/skills/go/SKILL.md
  - .agents/skills/sync/SKILL.md
  - .agents/skills/checkpoint/SKILL.md
  - .agents/skills/refresh/SKILL.md
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/learn/SKILL.md
  - .agents/skills/security-scan/SKILL.md
  - .agents/skills/memory-maintain/SKILL.md
  - .agents/skills/quality-gate/SKILL.md
  - .agents/skills/software-design-expert-review/SKILL.md
  - .agents/skills/grill-me/SKILL.md
  - .agents/skills/eval/SKILL.md
  - .agents/references/review-dispatch-contract.md
  - .agents/references/finding-model.md
  - .agents/hooks/session-start.sh
  - .agents/hooks/pre-compact.sh
  - .claude/skills/tidy/SKILL.md
  - AGENTS.md
  - README.md
  - tasks/todo.md
  - tasks/details/**
  - tasks/lanes/**
  - tests/test-task-registry-cli.sh
  - tests/test-task-registry-regressions.sh
  - tests/test-task-registry-regressions-github.sh
  - tests/test-task-index-retire.sh
  - tests/test-session-start.sh
  - tests/test-pre-compact.sh
  - tests/test-go-lanes.sh
  - tests/test-sweep-handoff.sh
  - tests/test-routine-step-ledger.sh
  - tests/test-task-files-merge.sh
  - tests/test-doc-conventions.sh
---

# Spec: The tracker is the task index under a declared GitHub provider

> Origin: #550 (folds in #552, closed as superseded) · Designed 2026-12-22 · Review status: **built** 2026-12-22 (D1, D2, D3, D5 confirmed by the owner)
> Visual: specs/tracker-owned-index.plan.html
> Review: run 1 · 8 findings — 8 applied, 0 declined, 0 open · spec 3757524233f9 · tracker-owned-index.review.md

> **Amended 2026-12-23 (owner: "Trim 630, then merge").** A spike showed an agent reads open work
> as well from a short § *Reading work* section of the tracker doc (plain `gh api` REST calls,
> since `gh issue list/view` are GraphQL and some sessions refuse them) as from a command.
> So there is no `task-registry list`: D4 is now "readers follow the tracker doc's § *Reading
> work*", and D6 holds with no Python in the hooks: with no `tasks/todo.md` they print one
> pointer line to that section. AC4 and AC5 below are amended to match; R1 lapses. The rest of
> this spec (D1-D3, D5, D7, `upsert`, `retire-index`) is unchanged. Where the text below still
> names `list`, read § *Reading work*.
>
> **Two review gaps closed (2026-12-23).** A deferral recorded with `--plan` while publication
> waits for approval stores its feature issue as `parent:` in its pending record, and the later
> publishing `upsert` links it under that issue without `--plan`. A `--provider` override no
> longer counts as a declared provider: only the configuration decides where the index lives (D1).

## Summary

A project that declares `provider = github` keeps no `tasks/todo.md`. Open work
is the repository's open issues, read through one new command, `task-registry
list`. A task that cannot be published yet lives only in its own
`tasks/details/<id>.md` file, and a plan file keeps only its feature row. A
project on the local provider, or on GitHub picked by auto-detection, keeps
`tasks/todo.md` exactly as today. The decision the reviewer must not miss is
D1: only an explicit `provider = github` drops the file, because the auto-detected
choice changes with whoever's `gh` happens to be signed in.

## Problem

Under the GitHub provider, `tasks/todo.md` repeats state the issues already
hold, goes stale when an issue closes, and is the last routine source of merge
conflicts on that file: rows appended outside a plan (#552) and neighbouring
row edits (`specs/per-session-task-files.md` § Edge Cases). Projects that
declare GitHub stop writing and reading the file. Plan files, the plan block
grammar, and the local provider's index are out of scope and stay as they are.

## Constraints

| Constraint | Value | Source | Detected by |
|------------|-------|--------|-------------|
| No task row under a declared GitHub provider | no `upsert`, `/go`, `/sweep`, `/tidy` or `/wrap-up-session` run writes `tasks/todo.md`, and no `upsert` adds a row to a plan file other than refreshing its feature row | issue | AC1, AC2: fixture repo with `provider = github` and a stubbed `gh`; `tasks/todo.md` absent after every command |
| Local provider unchanged | a local-provider project writes the same rows to the same files as before | user (coordinator brief) | the existing `test-task-registry-*.sh` suites pass unedited for local fixtures |
| Nothing unresolved is lost | every open row of a retired `tasks/todo.md` ends up as an open issue or a `tasks/details/<id>.md` file | issue (Iron Law 5) | AC6: migration fixture with linked, local and plain open rows |
| No merge conflict from task records | two branches that each record a new unpublished task merge clean | issue (#552) | AC3: `git merge-tree` in `test-task-files-merge.sh` |
| Hooks stay offline | the session-start and pre-compact hooks make no network call | inferred | AC5: hook test runs with `gh` absent from `PATH` and asserts the same output |
| No skill talks to a tracker | readers get open work through `task-registry list`, never `gh` | issue (AGENTS.md § Task Tracking) | `tests/test-doc-conventions.sh` grep for `gh issue`/`gh api` in the changed skills |
| Public repo hygiene | no project names or cost figures in commits or PR bodies | user (project memory) | review at `/wrap-up-session` |

## System design

### Ownership

| Component | Owns (source of truth for) | Reads |
|-----------|----------------------------|-------|
| GitHub issues | status, title, body and labels of every published task; parent and blocked-by links (native after #97) | — |
| `tasks/details/<id>.md` | the full record of a task that is not published yet (approval required or provider unreachable) | — |
| `tasks/plans/<feature>.md` | plan progress (slice header rows, handovers, `> Blocked:` lines) and the feature row's link | the feature issue's number |
| `task-registry` | where the index lives for the selected provider; which rows `list` prints | issues, details files, plan files, `tasks/todo.md` (local only) |
| `tasks/todo.md` | the index of rows that belong to no plan, **local provider and auto-detected GitHub only** | — |
| Host checklist (TodoWrite, `update_plan`, Pi's todo) | a `/sweep` or `/tidy` step ledger while it runs | — |
| `tasks/lanes/<branch-slug>.md` | the `/go` lane blocks a branch recorded, read back by `/wrap-up-session` for the run record | — |

### Interaction

```flow
caption: where a new task and a read of open work go under a declared GitHub provider
skill["/wrap-up-session, /sweep, /quality-gate"] -> upsert["task-registry upsert (changed)"] : (1) record task
upsert -> gh["GitHub issues"] : (2) create or update issue
upsert -> details["tasks/details/<id>.md"] : (3) pending record when (2) is not permitted or unreachable
upsert -> plan["tasks/plans/<feature>.md"] : (4) refresh the feature row's link only
reader["/sweep, /checkpoint, /refresh, /yolo, /learn"] -> list["task-registry list (new)"] : (5) read open work
list -> gh : (6) list open issues
list -> details : (7) list pending records
hook["session-start, pre-compact hooks"] -> list : (8) list --offline, no tracker read
```

| Arrow | Mode | On timeout | On duplicate |
|-------|------|------------|--------------|
| (1) | sync | caller sees exit 1 and the reason; `/wrap-up-session` already stops when its record cannot be written | idempotent by task id (existing `upsert` contract) |
| (2) | sync | outcome `unknown` for a create (existing `_persist_failure`); the next run finds the issue by its `task-id` and updates it | matched by `task-id` in the issue body, so a rerun updates |
| (3) | sync, local file | n/a | one file per id, rewritten in place |
| (4) | sync, local file | n/a | rewrites the one feature row |
| (5) | sync | `list` exits 1 naming the failure and still prints the pending records it read locally | read only |
| (6) | sync | as (5) | read only |
| (7) | sync, local | n/a | read only |
| (8) | sync, local only | n/a | read only |

### Failure unit

When GitHub is unreachable, `list` reports the failure and the pending local
records; `upsert` keeps working and writes a pending record. Nothing else stops:
plan files, `slice.py ready` and the hooks never read the tracker.

## Component contracts

### task-registry list (new)

```bash
python3 <this skill>/scripts/task-registry.py list [--all] [--repo <path>]
```

| Aspect | Contract |
|--------|----------|
| Output | one index row per task, the existing row grammar (`render_row`): open and in-progress tasks by default, every task with `--all`. Pending local records follow under a `pending:` line, each `<id> — <title> (tasks/details/<id>.md)`. A last line `<n> open, <m> pending publication` |
| Local provider | prints the rows `load_task_index` reads from `tasks/todo.md` and the plan files, so callers never branch on provider |
| Outcomes | exit 0 listing complete · exit 1 provider unreachable or listing incomplete (pending records still printed, the failure named) · exit 2 usage or configuration error |
| Idempotency | read only |
| Bound | prints titles, ids, links and the one-line summary only, never a body (Iron Law 4); a `show <id>` is still the only full read |
| `--offline` | reads no tracker and never fails on the network: the index owner line, then the pending records (tracker) or the file rows (file). Used by the hooks |

### task-registry upsert (changed)

| Aspect | Contract |
|--------|----------|
| Declared GitHub, destination external | writes the issue; refreshes a row only when one already holds this id (a plan's feature row); never appends a row anywhere |
| Declared GitHub, destination local-pending | writes `tasks/details/<id>.md` only, prints `external publication pending` as today, adds no row |
| `--plan <file>` under declared GitHub | adds no row; when the plan's feature row links an issue, the new issue is linked to it with `provider.link_parent` (native sub-issue once #97 lands, `parent:` metadata before) |
| A pending task that publishes | after the issue readback confirms it, its `tasks/details/<id>.md` file is deleted, so the directory holds only unpublished tasks |
| Local provider or auto-detected GitHub | unchanged |

```sequence
caption: a deferral recorded at wrap-up when publication needs approval
participant wrap["/wrap-up-session"]
participant upsert["task-registry upsert"]
participant gh["GitHub"]
participant details["tasks/details/"]
wrap -> upsert : upsert --derive-id spec-reconciliation --plan P --apply
upsert -> gh : list issues (find task-id)
alt GitHub answers and writes are permitted
upsert -> gh : create issue, link_parent to feature issue
upsert --> wrap : created (external), no row
else approval required or GitHub unreachable
upsert -> details : write <id>.md
upsert --> wrap : created (local-pending), publication pending
end
```

### task-registry retire-index (new, one-shot)

```bash
python3 <this skill>/scripts/task-registry.py retire-index [--apply]
```

| Aspect | Contract |
|--------|----------|
| Precondition | the project declares `provider = github`; `tasks/todo.md` has no uncommitted change. Otherwise exit 2 naming which |
| Open row linked to an issue | the issue is read; open issue: the row is dropped. Closed issue: reported as `drift: <id> row open, #N closed` and dropped, since the issue owns status |
| Open row with a local record | the `tasks/details/<id>.md` file stays; the row is dropped |
| Open row with neither (a plain or id-less row) | a `tasks/details/<id>.md` file is written for it first, the id minted by `slugify_id("task", title)`, then the row is dropped |
| Done and cancelled rows, lane blocks, headings | dropped; `git log --diff-filter=D -- tasks/todo.md` recovers them, and the script prints the pre-retirement sha |
| Finish | deletes `tasks/todo.md`; prints one line per kept or written pending file and a summary |
| Dry run | default; prints the same report and writes nothing |
| Idempotency | a second run finds no `tasks/todo.md` and prints `nothing to do`, exit 0 |
| Provider unreachable | exit 1 before any write: linked rows cannot be checked |

### Hooks and step ledgers (changed)

- Both hooks call `task-registry list --offline`, which reads no tracker:
  under a tracker index it prints `index: tracker (github)` and the pending
  records; under a file index it prints the open rows of `tasks/todo.md` and the
  plan files. The hooks never decide the rule themselves, so `index_owner` stays
  the one place it is written.
- `session-start.sh`: under a tracker index it prints
  `📋  TASKS  GitHub issues — task-registry list · <m> pending publication in tasks/details/`
  in place of the `tasks/todo.md` section. Under a file index it prints today's
  section from `list --offline`, which counts `- [ ]` rows correctly (today's
  grep never matches the `- ` bullet, so it always reports 0 pending). Its
  post-compaction branch picks the active task from the active plan file only
  under a tracker index.
- `pre-compact.sh`: its in-progress section comes from `list --offline`, and its
  resume steps say "Read this file and the active plan file; continue from the
  active plan's first open slice, then `task-registry list`" under a tracker
  index, today's wording under a file index.
- `/sweep` and `/tidy` keep their step ledger in the host's own checklist
  under every provider, and copy the final ticked list into their record or
  PR body as today. Neither writes a `## Sweep:` or `## Tidy:` block into
  `tasks/todo.md`.
- `/go` writes its lane block, key line included
  (`<!-- go lane=<lane> chain=<chain> date=<YYYY-MM-DD> -->`, from
  `specs/go-lane-record.md`), to `tasks/lanes/<branch-slug>.md` under every
  provider, the branch slug as `specs/per-session-task-files.md` § Inputs
  defines it. `/wrap-up-session` passes that path to
  `run_ledger.py record --lane-from`, which reads the newest key line the
  branch added, unchanged. One file per branch never conflicts with another
  branch, and the lane still reaches a build session that started fresh.

## Data models

### Entities

| Field | Type | Invariant | Enforced by |
|-------|------|-----------|-------------|
| index location | derived from `Selection(provider, explicit)` (`registry/config.py:858`) | `tracker` when `provider == "github" and explicit`, else `file` | one function, `index_owner(selection)` (NEW), the only place the rule is written |
| pending record | `tasks/details/<id>.md` whose `status:` is `open`, `in_progress` or `blocked` and whose metadata carries no GitHub reference | the only kind of details file `list`, the hooks and `doctor` count as unpublished work | `is_pending(task)` (NEW, `registry/index.py`), the one predicate every counter calls; `upsert` deletes a pending file after confirmed publication; `retire-index` writes one for a plain row |
| history record | any other `tasks/details/<id>.md`: `done` or `cancelled`, or one that names its issue | never counted, listed, moved or deleted by this change (here: 26 of the 36 files, records of finished plan slices and done rows) | `is_pending` returns false |
| plan file row | feature row only, under a tracker index | no deferral row is added | `upsert` path above; AC2 |

### Illegal states

| Illegal combination | Made unrepresentable by |
|---------------------|-------------------------|
| declared GitHub with a `tasks/todo.md` that commands write to | every writer goes through `index_owner`; a stray file is only read until `retire-index` runs, and `doctor` and `/sync` report it |
| one task both published and pending | the details file is deleted in the same `upsert` that confirms the issue |
| the hook needing the tracker to print the banner | the hook reads only the config file and `tasks/details/` |

### Transitions — a task under a declared GitHub provider

| From | To | Trigger |
|------|----|---------|
| none | pending (details file) | `upsert --apply` with approval required or GitHub unreachable |
| none | published (open issue) | `upsert --apply` permitted and reachable |
| pending | published | `upsert <id> --apply` once permitted; the details file is deleted after readback |
| published | in progress, done, cancelled | the issue's own state: a claim label, a PR's `Closes #N`, `task-registry closes`, or a human |
| published (create timed out) | published | the next `upsert` finds the issue by `task-id` and updates it |

### Migration and compatibility

- This repository runs `retire-index --apply` once, in its own commit: 16 open
  rows today (5 linked to issues, 10 with details files, 1 plain row).
- A downstream project that declares GitHub gets a one-line notice from
  `/sync` (Step 6.5.1's pattern) and from `doctor`, naming the command. Neither
  runs it.
- Until it runs, a leftover `tasks/todo.md` is still read, so `show` resolves
  old ids; nothing writes to it.
- Reverse: switching back to `provider = local` brings back `tasks/todo.md`
  writes. Rows for issues published meanwhile are not recreated; `upsert` adds a
  row the next time it touches each task.

## Interfaces

### Index owner rule

- **Path:** `.agents/skills/task-registry/scripts/registry/config.py`
- **Hides:** whether the index is a file or the tracker, from every writer and reader
- **Interface:** `index_owner(selection: Selection) -> Literal["file", "tracker"]`
- **Alternative considered:** a new `index = tracker` config key. It lost: a knob for what the provider choice already says, and a second way to be inconsistent
- **Depth:** callers ask `list` or `upsert`; none of them learns the rule

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|----|------|------------|--------|------------|-------|
| R1 | `list` on a large repo pages through every issue (`LIST_LIMIT`) and is slow for `/sweep` | M | L | `TrackerProvider.list_tasks(open_only=False)` gains the keyword; the GitHub provider passes `state=open` when it is set (`providers/github.py:223`); `list` sets it unless `--all` is given | 2 |
| R2 | a reader skill still opens `tasks/todo.md` directly and silently sees nothing | M | M | `test-doc-conventions.sh` refuses a skill that names `tasks/todo.md` outside the AC8 allow-list | 4 |
| R3 | the 10 pending local tasks here stay unpublished forever | M | L | `list` and the banner count them every session; publishing them is a separate, approved act | 2 |
| R5 | `specs/go-lane-record.md` (PR 615) lands with `/go` writing its key line into `tasks/todo.md` and `/wrap-up-session` passing that path | H | M | slice 4 moves both to `tasks/lanes/<branch-slug>.md` and starts from a master that holds PR 615; `--lane-from` needs no change | 4 |
| R4 | #97's branch (`specs/github-native-links.md`) edits `providers/github.py` and `base.py` too | H | M | that branch keeps `link_parent(child, parent) -> LinkResult` (native sub-issue, `parent:` metadata only on a 404, `ProviderError` otherwise); slice 1 calls it through the interface only, and slice 2 starts from a master that already holds #97's merge | 1, 2 |

## Build Order

Sizing: 5 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 1: the no-row rule, the `--plan` parent link and the pending-file deletion are one change to `upsert`'s write path, so its four ACs land together; slice 3: the two hooks and their tests are one offline banner rule, three systems; slice 4: one wording change ("the task index, `task-registry list`") across every skill that names the file, plus the ledger move in `/go`, `/sweep` and `/tidy`, which `test-doc-conventions.sh` pins in one pass; slice 5: the retirement command, `/sync`'s notice and this repository's own retirement land together so the tree never holds an index nothing writes.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | Tracker-owned writes | `index_owner(selection)` in config; under a declared GitHub provider `upsert` adds no row, `--plan` links the feature issue with `link_parent`, and a published pending record loses its details file | `.agents/skills/task-registry/scripts/registry/config.py`, `.agents/skills/task-registry/scripts/registry/upsert.py`, `.agents/skills/task-registry/scripts/registry/index.py`, `tests/test-task-registry-regressions-github.sh`, `tests/test-task-registry-regressions.sh`, `tests/test-task-files-merge.sh` | — | 1, 2, 3, 7 | 1, 2 | `bash tests/test-task-registry-regressions-github.sh && bash tests/test-task-registry-regressions.sh && bash tests/test-task-files-merge.sh` | 6 files · 2 systems · 4 ACs |
| 2 | One read for open work | `task-registry list` prints the index from the tracker or the files, with pending records and a failure line; the registry docs say where the index lives (contract exposed: `list` output) | `.agents/skills/task-registry/scripts/task-registry.py`, `.agents/skills/task-registry/scripts/registry/detail.py`, `.agents/skills/task-registry/scripts/registry/providers/base.py`, `.agents/skills/task-registry/scripts/registry/providers/github.py`, `.agents/skills/task-registry/scripts/registry/providers/local.py`, `.agents/skills/task-registry/SKILL.md`, `.agents/skills/task-registry/references/configuration.md`, `.agents/skills/task-registry/references/progressive-disclosure.md`, `.agents/skills/task-registry/templates/task-tracking.md`, `tests/test-task-registry-cli.sh` | 1 | 4, 9 | 4 | `bash tests/test-task-registry-cli.sh && bash tests/test-task-registry-regressions.sh` | 10 files · 2 systems · 2 ACs |
| 3 | Offline banner | the session-start and pre-compact hooks print the tracker line and the pending count under a declared GitHub provider, and count `- [ ]` rows under the local one | `.agents/hooks/session-start.sh`, `.agents/hooks/pre-compact.sh`, `tests/test-session-start.sh`, `tests/test-pre-compact.sh` | 2 | 5 | 5 | `bash tests/test-session-start.sh && bash tests/test-pre-compact.sh` | 4 files · 3 systems · 1 AC |
| 4 | Readers use the index | every skill that names `tasks/todo.md` reads open work through `list`; `/sweep` and `/tidy` keep ledgers in the host checklist, `/go` writes lanes to `tasks/lanes/` | `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/slice/SKILL.md`, `.agents/skills/sweep/SKILL.md`, `.agents/skills/go/SKILL.md`, `.agents/skills/checkpoint/SKILL.md`, `.agents/skills/refresh/SKILL.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/learn/SKILL.md`, `.agents/skills/security-scan/SKILL.md`, `.agents/skills/memory-maintain/SKILL.md`, `.agents/skills/quality-gate/SKILL.md`, `.agents/skills/software-design-expert-review/SKILL.md`, `.agents/skills/grill-me/SKILL.md`, `.agents/skills/eval/SKILL.md`, `.agents/references/review-dispatch-contract.md`, `.agents/references/finding-model.md`, `.claude/skills/tidy/SKILL.md`, `AGENTS.md`, `README.md`, `tests/test-go-lanes.sh`, `tests/test-sweep-handoff.sh`, `tests/test-routine-step-ledger.sh`, `tests/test-doc-conventions.sh`, `tasks/lanes/**` | 2 | 8 | — | `bash tests/test-doc-conventions.sh && bash tests/test-go-lanes.sh && bash tests/test-sweep-handoff.sh && bash tests/test-routine-step-ledger.sh` | 23 files · 19 systems · 1 AC |
| 5 | Retire the index | `task-registry retire-index` converts a `tasks/todo.md` into issues and pending records, `/sync` and `doctor` name it, and this repository's index is retired | `.agents/skills/task-registry/scripts/registry/retire.py`, `.agents/skills/task-registry/scripts/task-registry.py`, `.agents/skills/task-registry/SKILL.md`, `.agents/skills/sync/SKILL.md`, `tasks/todo.md`, `tasks/details/**`, `tests/test-task-index-retire.sh`, `tests/expected-failures.txt` | 1, 2, 4 | 6, 10 | 6 | `bash tests/test-task-index-retire.sh && python3 .agents/skills/task-registry/scripts/task-registry.py doctor` | 7 files · 4 systems · 2 ACs |

Build prompt:

```
Invoke `/build` for `specs/tracker-owned-index.md`.
Plan: `## Plan: tracker-owned-index` in `tasks/plans/tracker-owned-index.md`, 5 slices, ready set <1>.
Files: .agents/skills/task-registry/scripts/task-registry.py, .agents/skills/task-registry/scripts/registry/config.py, .agents/skills/task-registry/scripts/registry/index.py, .agents/skills/task-registry/scripts/registry/upsert.py, .agents/skills/task-registry/scripts/registry/detail.py, .agents/skills/task-registry/scripts/registry/retire.py, .agents/skills/task-registry/scripts/registry/providers/base.py, .agents/skills/task-registry/scripts/registry/providers/github.py, .agents/skills/task-registry/scripts/registry/providers/local.py, .agents/skills/task-registry/SKILL.md, .agents/skills/task-registry/references/configuration.md, .agents/skills/task-registry/references/progressive-disclosure.md, .agents/skills/task-registry/templates/task-tracking.md, .agents/skills/wrap-up-session/SKILL.md, .agents/skills/sweep/SKILL.md, .agents/skills/slice/SKILL.md, .agents/skills/go/SKILL.md, .agents/skills/sync/SKILL.md, .agents/skills/checkpoint/SKILL.md, .agents/skills/refresh/SKILL.md, .agents/skills/yolo/SKILL.md, .agents/skills/learn/SKILL.md, .agents/skills/security-scan/SKILL.md, .agents/skills/memory-maintain/SKILL.md, .agents/skills/quality-gate/SKILL.md, .agents/skills/software-design-expert-review/SKILL.md, .agents/skills/grill-me/SKILL.md, .agents/skills/eval/SKILL.md, .agents/references/review-dispatch-contract.md, .agents/references/finding-model.md, .agents/hooks/session-start.sh, .agents/hooks/pre-compact.sh, .claude/skills/tidy/SKILL.md, AGENTS.md, README.md, tasks/todo.md, tasks/details/**, tasks/lanes/**, tests/test-task-registry-cli.sh, tests/test-task-registry-regressions.sh, tests/test-task-registry-regressions-github.sh, tests/test-task-index-retire.sh, tests/test-session-start.sh, tests/test-pre-compact.sh, tests/test-go-lanes.sh, tests/test-sweep-handoff.sh, tests/test-routine-step-ledger.sh, tests/test-task-files-merge.sh, tests/test-doc-conventions.sh.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: only an explicit `provider = github` drops the index (D1); an unpublished task is only its details file (D2); a plan deferral is a sub-issue via link_parent, no plan row (D3); readers and hooks go through `task-registry list` (D4, D6); sweep/tidy ledgers live in the host checklist and /go lanes in tasks/lanes/<branch-slug>.md (D5); start slice 4 from a master that holds PR 615 (R5); `/sync` never runs `retire-index` (D7); start slice 2 from a master that holds the GitHub native-links merge (R4).
```

## Decisions

| ID | Decision | Options | Recommended | Wrong when | Status |
|----|----------|---------|-------------|------------|--------|
| D1 | Which projects drop `tasks/todo.md` | A) only an explicit `provider = github` · B) any resolved GitHub provider, auto-detected included | A | A is wrong if downstream projects rely on auto-detection and want the file gone; B is wrong because auto-detection depends on the machine's `gh` login, so two clones would keep the index in two places | settled (owner confirmed 2026-12-22) |
| D2 | Where an unpublished task lives | A) its `tasks/details/<id>.md` file only · B) a row in `tasks/todo.md` as today | A | A is wrong if a human wants a single file to scan; `list` covers that. B brings back the #552 append conflict | settled (owner confirmed 2026-12-22) |
| D3 | A deferral recorded while a plan is active | A) an issue linked to the feature issue with `link_parent`, no plan-file row · B) an issue plus a plan-file row | A | A is wrong if #329 removes `link_parent`; this spec is then its caller and keeps it. B duplicates status that goes stale | settled (owner confirmed 2026-12-22) |
| D4 | How readers get open work | A) one `task-registry list` command for both providers · B) each reader branches on the provider · C) the tracker doc's § *Reading work* | C (amended 2026-12-23, was A) | the spike showed plain `gh api` reads from the doc match the command; B spreads the rule over a dozen skills | settled |
| D5 | Where step ledgers and `/go` lane blocks go | A) `/sweep` and `/tidy` ledgers in the host's own checklist; `/go` lane blocks in `tasks/lanes/<branch-slug>.md`; both under every provider · B) everything in the host checklist · C) `tasks/todo.md` except under declared GitHub | A | B loses the lane `/wrap-up-session` reads back for the run record (`specs/go-lane-record.md`, PR 615), often in a later session; C keeps the append conflict for local projects and two homes for one record | settled (owner confirmed 2026-12-22) |
| D6 | What the hooks show | A) offline: where open work lives, and the pending count · B) call `list` from the hook | A | B adds network latency and a failure mode to every session start | settled |
| D7 | How this repository and downstream projects convert | A) `task-registry retire-index`, dry run first, never run by `/sync` · B) `/sync` runs it | A | B commits project-owned changes for the user, which `/sync` never does | settled |

## Open questions

| ID | Question | Blocks | Needed from |
|----|----------|--------|-------------|
| Q1 | Should the 10 unpublished local tasks in this repository be published as issues after retirement? | none | the repository owner |

## Acceptance Criteria

- AC1: In a fixture repository that declares `provider = github`, with `gh` stubbed, `upsert --apply` for a new task creates the issue and leaves `tasks/todo.md` absent; with approval required it writes only `tasks/details/<id>.md` and prints that publication is pending.
- AC2: Under the same fixture, `upsert --plan tasks/plans/<feature>.md --apply` adds no row to the plan file, calls `link_parent` with the feature issue when the feature row is linked, and still refreshes the feature row's link when the upsert is the feature's own.
- AC3: Two branches of that fixture that each record a different pending task merge with no conflict (`git merge-tree`).
- AC4 (amended 2026-12-23): `docs/task-tracking.md` and `templates/task-tracking.md` carry a § *Reading work* section: REST `gh api` reads for open issues (pull requests dropped), one issue, its blockers and sub-issues, and a grep for pending records; the template adds the file-index variant. `tests/test-doc-conventions.sh` pins the template section.
- AC5 (amended 2026-12-23): With no `tasks/todo.md` and a `gh` on `PATH` that records any call, the session-start banner and the pre-compact snapshot each print one line pointing at the tracker doc's § *Reading work*, and neither runs `gh`; with a `tasks/todo.md`, the session-start hook counts `- [ ]` and `- [~]` rows correctly.
- AC6: `retire-index` on a fixture `tasks/todo.md` holding an open linked row, an open row whose issue is closed, an open local row and an open plain row reports each, keeps the local row's pending record and writes one for the plain row (two in all), leaves every history record untouched, deletes the file on `--apply`, and a second run prints `nothing to do`.
- AC7: A pending task published by a later `upsert` loses its `tasks/details/<id>.md` file after the readback confirms the issue.
- AC8: `/go`, `/sweep` and `/tidy` write no block into `tasks/todo.md`; `/go` writes its lane block to `tasks/lanes/<branch-slug>.md`, and `run_ledger.py record --lane-from` on that file stores the lane. `test-doc-conventions.sh` refuses any file under `.agents/skills/`, `.claude/skills/` or `.agents/references/` that names `tasks/todo.md`, except the files on its allow-list: the `task-registry` skill (which owns the local index), `sync/SKILL.md` (which detects the old layout and a leftover index), `slice/scripts/migrate_task_files.py` (the earlier one-shot migration) and the two hooks.
- AC9: Local-provider behaviour is unchanged: the existing local fixtures of the `test-task-registry-*.sh` suites pass without edits.
- AC10: This repository's `tasks/todo.md` is retired by one commit, every open row survives as an open issue or a details file, and `doctor` reports no leftover index.

## Implementation Paths

- `.agents/skills/task-registry/scripts/registry/config.py` — `index_owner(selection)`.
- `.agents/skills/task-registry/scripts/registry/upsert.py` — no row under a tracker index, `--plan` links the parent, pending file deleted on publication.
- `.agents/skills/task-registry/scripts/registry/index.py`, `detail.py` — the reads behind `list` and `is_pending`; a missing `tasks/todo.md` is an empty file part, not an error.
- `.agents/skills/task-registry/scripts/registry/providers/{base,github,local}.py` — `list_tasks(open_only=False)`; GitHub passes `state=open`.
- `.agents/skills/task-registry/scripts/registry/retire.py` (NEW) and `task-registry.py` — `list` and `retire-index` subcommands, and the `doctor` notice.
- `.agents/skills/task-registry/SKILL.md`, `references/configuration.md`, `references/progressive-disclosure.md`, `templates/task-tracking.md` — the index lives in the tracker under a declared GitHub provider.
- `.agents/hooks/session-start.sh`, `.agents/hooks/pre-compact.sh` — the offline tracker line and the fixed row match.
- `.agents/skills/go/SKILL.md`, `sweep/SKILL.md`, `.claude/skills/tidy/SKILL.md` — ledgers in the host checklist; lane blocks in `tasks/lanes/<branch-slug>.md`.
- `.agents/skills/wrap-up-session/SKILL.md`, `slice/SKILL.md`, `checkpoint/SKILL.md`, `refresh/SKILL.md`, `yolo/SKILL.md`, `learn/SKILL.md`, `security-scan/SKILL.md`, `memory-maintain/SKILL.md`, `quality-gate/SKILL.md`, `software-design-expert-review/SKILL.md`, `grill-me/SKILL.md`, `eval/SKILL.md`, `.agents/references/review-dispatch-contract.md`, `.agents/references/finding-model.md`, `AGENTS.md`, `README.md` — name "the task index (`task-registry list`)" instead of the file.
- `.agents/skills/sync/SKILL.md` — Step 6.5.1 also detects a leftover index under a declared GitHub provider and prints `retire-index`.
- `tasks/todo.md`, `tasks/details/**` — this repository's retirement.
- Tests: `test-task-registry-cli.sh`, `test-task-registry-regressions-github.sh`, `test-task-registry-regressions.sh`, `test-session-start.sh`, `test-pre-compact.sh`, `test-go-lanes.sh`, `test-sweep-handoff.sh`, `test-routine-step-ledger.sh`, `test-task-files-merge.sh`, `test-doc-conventions.sh`, and `test-task-index-retire.sh` (NEW).
