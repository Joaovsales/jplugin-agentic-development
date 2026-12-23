---
status: draft
issue: 381
implementation_paths:
  - .agents/skills/slice/SKILL.md
  - .agents/skills/slice/references/plan-block.md
  - .agents/skills/slice/scripts/slice.py
  - .agents/skills/slice/scripts/migrate_task_files.py
  - .agents/skills/slice/references/build-prompt.md
  - .agents/skills/build/SKILL.md
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/wrap-up-session/references/routines.md
  - .agents/skills/wrap-up-session/references/spec-reconcile.md
  - .agents/skills/wrap-up-session/scripts/spec-reconcile.py
  - .agents/skills/task-registry/scripts/registry/config.py
  - .agents/skills/task-registry/scripts/registry/index.py
  - .agents/skills/task-registry/scripts/registry/upsert.py
  - .agents/skills/task-registry/scripts/registry/detail.py
  - .agents/skills/task-registry/scripts/registry/escalation.py
  - .agents/skills/task-registry/scripts/task-registry.py
  - .agents/skills/task-registry/SKILL.md
  - .agents/skills/wrap-up-session/references/closure-actions.md
  - .agents/skills/tidy/SKILL.md
  - .agents/skills/sync/SKILL.md
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/checkpoint/SKILL.md
  - .agents/git-hooks/pre-push
  - .agents/hooks/session-start.sh
  - .agents/hooks/pre-compact.sh
  - mods/session-viz/**
  - .agents/references/review-dispatch-contract.md
  - .agents/skills/brainstorm/SKILL.md
  - .agents/skills/refresh/SKILL.md
  - tasks/todo.md
  - tasks/plans/**
  - tasks/sessions/**
  - tests/test-slice.sh
  - tests/test-pre-push-gate.sh
  - tests/test-session-start.sh
  - tests/test-pre-compact.sh
  - tests/test-living-spec-reconciliation.sh
  - tests/test-routine-step-ledger.sh
  - tests/test-gitattributes.sh
  - tests/test-task-registry-regressions.sh
  - tests/test-task-files-merge.sh
  - tests/test-task-files-migration.sh
  - tests/test-active-plan.sh
  - tests/test-doc-conventions.sh
  - tests/test-skill-invocation-chain.sh
  - AGENTS.md
  - README.md
  - .agents/references/adversarial-review.md
  - .agents/skills/plan/SKILL.md
  - .agents/skills/system-design-planning/SKILL.md
  - .agents/skills/quality-gate/SKILL.md
  - .agents/skills/auto-push/SKILL.md
  - .agents/skills/task-registry/routine-prompts/plan.md
  - tests/fixtures/slice/**
---

# Spec: One file per plan and per session, so open PRs stop conflicting on tasks/todo.md

> **Partly superseded** by `specs/wrap-up-check-in-recap.md` (2026-12-18): `/wrap-up-session` no longer writes session files and the pre-push hook no longer reads them.
>
> **Amended** by `specs/tracker-owned-index.md` (2026-12-22): under an explicit `provider = github` there is no `tasks/todo.md`; a routine's step list goes in the PR body, and `/sweep` and `/tidy` keep their ledgers in the host checklist.

## Behavior

Each feature's plan block and each session's summary live in their own file.
`tasks/todo.md` keeps only the index rows that belong to no plan. Two branches that each run a full
plan → build → wrap-up cycle then merge into master with no conflict, on GitHub
as well as locally.

Today every PR appends its `## Plan:` block and its `## Session Summary` to the
end of `tasks/todo.md`:

- On 2026-11-03 all 12 open PRs conflicted on that file, and 9 of them were
  pure append/append conflicts.
- A union merge (#380) is unsafe here: it kept both the `[x]` and the `[ ]` copy
  of one row. GitHub also ignores `.gitattributes` when it computes mergeability.
- The file is now 3,506 lines, with 66 plan blocks and 133 session summaries.
  Most blocks are fully checked, which #143 has flagged since 2026-09-16.

A new file only conflicts with another branch that creates the same path, so
every new name below carries a part no other branch can produce (§ Edge Cases).

An **index row** is any line `/task-registry` parses as a row (`- [ ]`, `[~]`,
`[!]`, `[x]`, with or without a `task-id:` marker), wherever it sits today:
under the index, inside a `## Plan:` block, or under a `## Session Summary`,
`## Tidy:` or `## Deferred` heading. About 24 open rows sit under those last
three kinds of heading today.

| Content | Today | After |
|---|---|---|
| `## Plan: <feature>` block, its feature row, handovers, `> Blocked:` lines | appended to `tasks/todo.md` | `tasks/plans/<feature>.md`, with one block per file and the same grammar |
| rows a session adds while a plan is active (deferrals, spec-reconciliation upserts) | appended to `tasks/todo.md` | the active plan file |
| `## Session Summary — [date] [a..b]` | appended to `tasks/todo.md` | `tasks/sessions/<YYYY-MM-DD>-<branch-slug>-<a>.md`, `<a>` the range's start sha, 7 characters |
| routine step ledgers | appended to `tasks/todo.md` | in the session file |
| index rows that belong to no plan | `tasks/todo.md` | `tasks/todo.md` (unchanged) |

`/task-registry` reads its index from `tasks/todo.md` and every
`tasks/plans/*.md` together (Decision 6). An id found in two files is a load
error, as a duplicate within one file is today.

## Inputs

- The feature slug `/slice` already derives from the spec path (`specs/<feature>.md`).
  A no-spec plan's slug is its title slug plus `-<sha>`, the 7-character `HEAD`
  sha when `/slice` runs.
- The branch name and the session's commit range that `/wrap-up-session` already
  computes. The **branch slug** is the branch name lowercased, with every run of
  characters outside `[a-z0-9]` replaced by `-`; a detached `HEAD` gives `detached`.

## Outputs

- `tasks/plans/<feature>.md`: exactly the block grammar in
  `slice/references/plan-block.md`, starting with `## Plan: <feature>`, followed by
  any rows the session added while the plan was active. The file stays after every
  row in it is `[x]` (Decision 7).
- `tasks/sessions/<date>-<branch-slug>-<a>.md`: the `## Session Summary — …` heading
  and its bullets, plus a routine's step ledger.
- `migrate_task_files.py`, which rewrites a `tasks/todo.md` that still holds
  `## Plan:` blocks or `## Session Summary` headings:
  - It refuses when `tasks/todo.md` has uncommitted changes, so `HEAD` holds the
    exact text it migrates.
  - Every open row outside a `## Plan:` block is lifted into the index part of
    `tasks/todo.md` first, keeping its order, before any section is deleted.
  - Every plan block, open or closed, moves to its own file in `tasks/plans/`
    (Decision 3). Summaries and the emptied `## Tidy:` and `## Deferred` sections
    are deleted.
  - It writes `<!-- task files migrated from <sha> -->` as the first line of
    `tasks/todo.md` and prints the same sha, the pre-migration `HEAD`, so
    `git show <sha>:tasks/todo.md` finds the deleted history whoever commits it.
  - It is idempotent: a second run finds nothing to move and changes nothing.
  - In this repository it lands as one commit, which closes #143.

## Edge Cases

- **Two sessions on one branch on the same day** have different start shas, so
  they write two session files. Two clones on the same branch name, or a reused
  branch name, differ in the start sha too.
- **Name collisions.** `feat/a-b` and `feat-a/b` share a branch slug but not a
  start sha. Two no-spec plans titled alike differ in their `HEAD` sha. Two
  branches that add the same spec path already conflict on the spec itself.
- **Re-slicing a feature** replaces its plan file section by section, as the
  block is replaced in place today. There is never a second file for one feature.
- **Rows added outside a plan.** A row upserted with no active plan, such as a
  manual `/task-registry upsert`, is still appended to `tasks/todo.md`. Two such
  rows on two branches still conflict. The plan cycle never adds one, so AC 1
  holds; this one-line conflict is the residual case, tracked in #552.
- **Adjacent index-row edits.** Two PRs that flip neighbouring rows in
  `tasks/todo.md` can still conflict, because git treats touching hunks as a
  conflict. This is rare compared with append/append, and a one-line conflict.
  Decision 4 covers removing the index under the GitHub provider (#550).
- **The pre-push wrap-up gate** looks for an added `## Session Summary` line in
  `tasks/todo.md` today. It looks in any added or changed `tasks/sessions/*.md`
  instead, and accepts the old location for one release, so branches cut before
  the change are not recorded as debt. Both locations feed the one fingerprint
  loop that refuses an endpoint that is not bare hex, so a session file a cloned
  repository carries cannot pass an option to git.
- **The active plan.** The session banner, session-viz's plan pane, `/yolo`'s
  resume check, the pre-compact snapshot and `spec-reconcile.py`'s session spec
  all use one rule. The active plan is the plan file whose spec the session
  recorded; failing that, the plan file with an open slice header row whose last
  commit is newest (`git log -1 --format=%ct -- <file>`), an uncommitted file
  counting as newest; failing that, none. Open plans tied on that newest commit
  are refused (exit 2, naming them), never guessed: one commit that wrote several,
  as the migration does, says nothing about which the work is on, and the next
  commit to one of them breaks the tie. `spec-reconcile.py` reads a tie as no
  session spec and falls back to path-only discovery.
  A shallow clone cannot date its plan files, so with several open plans and no
  recorded spec the rule refuses (exit 2, naming `git fetch --unshallow`) and every
  reader reports the refusal.
  File mtimes are never read, because a clone or checkout sets them arbitrarily. A closed plan file is kept
  (Decision 7). It can be active only through the first clause: at wrap-up after a
  finished build, the session's recorded spec still names its plan, so
  `spec-reconcile.py` keeps the spec link it has today. With no recorded spec a
  closed plan is never active, so `/yolo` resumes nothing and `spec-reconcile.py`
  falls back to its path-only discovery. Session-viz's plan pane is the one
  reader that goes further, as it does today: with no active plan it displays the
  plan file whose last commit is newest, a tie going to the last path.
- **The session banner** shows the first `[~]`, else the first `[ ]`, row across
  `tasks/todo.md` and the active plan file, in that order.
- **A branch cut before the migration** that merges after it conflicts on
  `tasks/todo.md`. It resolves, while the merge is still in progress, by taking
  master's file and running `migrate_task_files.py --from <its own todo.md>`,
  which measures the branch against its fork point, moves its new or changed
  plan blocks and its summary into files and lifts the open rows whose task id
  master does not hold. A plan both sides changed is refused, never overwritten. Because the script is
  idempotent, re-running it on master afterwards changes nothing.
- **A downstream project at upgrade time.** `/sync` detects a `tasks/todo.md`
  that still holds `## Plan:` blocks or `## Session Summary` headings and prints
  the one migration command. It never runs it, as `/sync` Step 6.5 never migrates the
  learning store for the user. An open block keeps its rows and handovers when
  the user runs it.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Where does a plan block live? | `tasks/plans/<feature>.md`, one rule for spec and no-spec plans alike | user (2026-12-11) | A new path per feature cannot conflict. Embedding the plan in `specs/<feature>.md` would put mutable progress in a reviewed document and still need a second place for no-spec plans. |
| 2 | Where does a session summary live? | `tasks/sessions/<date>-<branch-slug>-<a>.md`, `<a>` the session's start sha | user (2026-12-11); the start-sha suffix was added in review and approved with the spec | Same reason. The summary's commit range already identifies the session. |
| 3 | What happens to closed blocks at migration? | Each moves to its own plan file, as an open block does. | user (2026-12-11), revised with Decision 7 | One rule for every plan, whenever it closed: Decision 7 keeps a plan that closes after the migration, so deleting one that closed before it would treat the same content two ways. The migration also gets simpler, with no open-or-closed branch. |
| 4 | Keep the index under the GitHub provider? | Yes, for now. #550 drops it where the tracker is the source. | user (2026-12-11) | Out of scope, and it changes `/task-registry`'s contract. |
| 5 | How long is the old summary location accepted? | One release, then the gate reads only `tasks/sessions/` (#551) | user (2026-12-11) | Branches already open at the change keep passing the gate. |
| 6 | Where does a plan's feature row live? | In its plan file. `/task-registry` reads `tasks/todo.md` and `tasks/plans/*.md` as one index; an update edits the file that holds the row, and a new row goes to the active plan file when the caller names it (`upsert --plan <file>`), else to `tasks/todo.md` | assumed | A feature row left in `tasks/todo.md` would be one new appended line per plan, the conflict this spec removes. `/build`'s upsert finds the row `/slice` wrote, so the link lands beside the plan. |
| 7 | What happens to a closed plan file? | It stays in `tasks/plans/`, with its handovers. Nothing deletes it. | user (2026-12-11) | A kept plan is easier to read back than one recovered from git history, and keeping it needs no wrap-up step. Separate files never conflict, and a closed plan sits in its own file, so it cannot bury open work the way closed blocks do in `tasks/todo.md` (#143). The cost is growth that is accepted: `/task-registry` parses every plan file on each load and `link --plans` lists them all, one small file per feature (66 to date). The active-plan readers skip closed plans. |
| 8 | Does `/sync` run the migration downstream? | No. It detects the old layout and prints the command. | assumed | `/sync` never commits and never migrates project-owned files for the user; the script records its own recovery sha instead. |

## Acceptance Criteria

1. A fixture repository with two branches that each run `/slice`, `/build`
   and `/wrap-up-session` for different features, each adding a feature row and a
   deferral row, merges both into master with no conflict. `git merge-tree` shows
   none. With no merge driver configured for these paths, `git merge-tree` is
   GitHub's mergeability result, so a test also asserts that no `.gitattributes`
   `merge=` attribute matches `tasks/todo.md`, `tasks/plans/**` or `tasks/sessions/**`.
2. `slice.py ready --plan <file>` and `link --plan <file>` read
   `tasks/plans/<feature>.md`, and `link --plans tasks/plans/` lists every plan
   file. `/slice` writes the block there, and `/build` handovers and `> Blocked:`
   lines land there. `validate` and `check` are unchanged; `/slice` points `validate --index` at the
   feature's plan file, so a re-slice is checked against the block it rewrites.
3. The session banner, session-viz's plan pane, `/yolo`, the pre-compact hook and
   `spec-reconcile.py` pick the same active plan under § Edge Cases, on a fresh
   clone as well as on the working tree that wrote it. With no active plan,
   session-viz alone displays the newest plan file.
4. The pre-push wrap-up gate accepts a summary in `tasks/sessions/`, accepts one
   in `tasks/todo.md` for one release, and refuses a non-hex fingerprint endpoint
   in either.
5. After migration, every open row anywhere in the old `tasks/todo.md` survives:
   plan rows and handovers in their plan file, every other row in the index part
   of `tasks/todo.md`. The file holds no `## Plan:` or `## Session Summary`
   heading, its first line names the pre-migration sha, and `/tidy`'s `registers`
   check, which no longer looks for closed plan blocks and dates the checkpoint
   against the newest `tasks/sessions/*.md`, reports nothing.
6. `/sync` reports the old layout and the migration command without running it,
   and reports nothing once the project is migrated. A second migration run
   changes nothing.
7. `/task-registry upsert` finds a feature row in a plan file, links it there and
   adds no row to `tasks/todo.md`.

## Implementation Paths

- `slice/scripts/slice.py`: `ready` and `link` take `--plan <file>` in place of
  `--index`; `link --plans <dir>` lists every plan file.
- `task-registry/scripts/registry/{config,index,upsert}.py`: one index over
  `tasks/todo.md` and `tasks/plans/*.md`, edits in place, `upsert --plan`.
  `detail.py` and `escalation.py` load through the same function and change with it.
- `slice/SKILL.md`, `slice/references/plan-block.md`, `build/SKILL.md`,
  `wrap-up-session/SKILL.md`, `wrap-up-session/references/routines.md`,
  `tidy/SKILL.md`, `yolo/SKILL.md`, `checkpoint/SKILL.md`: name the new paths;
  tidy's `registers` check drops its closed-plan-block condition and dates the
  checkpoint against the newest `tasks/sessions/*.md`.
- `wrap-up-session/scripts/spec-reconcile.py`: `session_spec` uses the active-plan rule.
- `.agents/git-hooks/pre-push`: the wrap-up gate's evidence location, through the
  existing hex check.
- `.agents/hooks/session-start.sh`, `.agents/hooks/pre-compact.sh` and
  `mods/session-viz/hooks/plan.tsx`: the active-plan rule.
- `slice/scripts/migrate_task_files.py`, and `sync/SKILL.md`'s detection.
- Tests: `test-slice.sh`, `test-task-registry-regressions.sh`,
  `test-pre-push-gate.sh`, `test-session-start.sh`, `test-pre-compact.sh`,
  `test-living-spec-reconciliation.sh`, `test-routine-step-ledger.sh`,
  `test-gitattributes.sh`, the session-viz plan tests, and two new files:
  `test-task-files-merge.sh` (AC 1) and `test-task-files-migration.sh` (AC 5, 6).

## Build Order

Sizing: 4 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 1: the plan-file path is one contract that `slice.py`, `/task-registry` and the skills naming it must change together, or the tree holds two plan locations between commits; slice 2: the active-plan rule is one rule, so every reader adopts it in the same slice; slice 3: the session-file location and the gate that reads it change together; slice 4: the migration rewrites `tasks/todo.md` into `tasks/plans/` and `tasks/sessions/` in one commit.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Plan files | `/slice` writes `tasks/plans/<feature>.md`; `slice.py ready`/`link` take `--plan`/`--plans`; `/task-registry` reads one index over `tasks/todo.md` and every plan file and adds rows with `upsert --plan` | `.agents/skills/slice/SKILL.md`, `.agents/skills/slice/references/plan-block.md`, `.agents/skills/slice/references/build-prompt.md`, `.agents/skills/slice/scripts/slice.py`, `.agents/skills/build/SKILL.md`, `.agents/skills/task-registry/scripts/registry/config.py`, `.agents/skills/task-registry/scripts/registry/index.py`, `.agents/skills/task-registry/scripts/registry/upsert.py`, `.agents/skills/task-registry/scripts/registry/detail.py`, `.agents/skills/task-registry/scripts/registry/escalation.py`, `.agents/skills/task-registry/scripts/task-registry.py`, `.agents/skills/task-registry/SKILL.md`, `.agents/skills/wrap-up-session/references/closure-actions.md`, `tests/test-slice.sh`, `tests/test-task-registry-regressions.sh`, `tests/test-doc-conventions.sh`, `tests/test-skill-invocation-chain.sh`, `tests/fixtures/slice/**`, `tasks/plans/**`, `AGENTS.md`, `README.md`, `.agents/agents/planner.md`, `.claude/agents/planner.md`, `.agents/agents/critic.md`, `.claude/agents/critic.md`, `.agents/skills/plan/SKILL.md`, `.agents/skills/system-design-planning/SKILL.md`, `.agents/skills/quality-gate/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `.agents/skills/task-registry/routine-prompts/plan.md` | — | 2, 7 | `bash tests/test-slice.sh && bash tests/test-task-registry-regressions.sh` | 30 files · 12 systems · 2 ACs |
| 2 | Active plan rule | one `slice.py active` rule read by the session banner, the pre-compact hook, session-viz, `/yolo`, `/checkpoint` and `spec-reconcile.py` | `.agents/skills/slice/scripts/slice.py`, `.agents/hooks/session-start.sh`, `.agents/hooks/pre-compact.sh`, `mods/session-viz/**`, `.agents/references/review-dispatch-contract.md`, `.agents/skills/brainstorm/SKILL.md`, `.agents/skills/refresh/SKILL.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/checkpoint/SKILL.md`, `.agents/skills/wrap-up-session/scripts/spec-reconcile.py`, `tests/test-active-plan.sh`, `tests/test-session-start.sh`, `tests/test-pre-compact.sh`, `tests/test-living-spec-reconciliation.sh` | 1 | 3 | `bash tests/test-active-plan.sh && claude plugin test mods/session-viz && bash tests/test-session-start.sh && bash tests/test-pre-compact.sh && bash tests/test-living-spec-reconciliation.sh` | 17 files · 9 systems · 1 AC |
| 3 | Session files | `/wrap-up-session` writes `tasks/sessions/<date>-<branch-slug>-<a>.md`, the pre-push gate reads it and the old location, and two full-cycle branches merge clean | `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/wrap-up-session/references/routines.md`, `.agents/skills/wrap-up-session/references/spec-reconcile.md`, `.agents/skills/wrap-up-session/references/closure-actions.md`, `.agents/git-hooks/pre-push`, `tests/test-pre-push-gate.sh`, `tests/test-routine-step-ledger.sh`, `tests/test-gitattributes.sh`, `tests/test-task-files-merge.sh`, `tests/test-doc-conventions.sh`, `tasks/sessions/**` | 1 | 1, 4 | `bash tests/test-pre-push-gate.sh && bash tests/test-routine-step-ledger.sh && bash tests/test-gitattributes.sh && bash tests/test-task-files-merge.sh` | 11 files · 5 systems · 2 ACs |
| 4 | Migration | `migrate_task_files.py` moves every plan block and summary out of `tasks/todo.md`, this repository is migrated, `/tidy` and `/sync` read the new layout | `.agents/skills/slice/scripts/migrate_task_files.py`, `.agents/skills/tidy/SKILL.md`, `.agents/skills/sync/SKILL.md`, `tasks/todo.md`, `tests/test-task-files-migration.sh` | 1, 3 | 5, 6 | `bash tests/test-task-files-migration.sh` | 5 files · 4 systems · 2 ACs |

Build prompt:

```
Invoke `/build` for `specs/per-session-task-files.md`.
Plan: `## Plan: One file per plan and per session` in `tasks/plans/per-session-task-files.md`, 4 slices, ready set <1>.
Files: see `implementation_paths` in the spec frontmatter.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: closed plan files stay (D7); migration moves closed blocks too (D3); `/sync` never runs the migration (D8).
```
