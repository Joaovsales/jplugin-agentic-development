---
status: draft
issue: 381
implementation_paths:
  - .agents/skills/slice/SKILL.md
  - .agents/skills/slice/references/plan-block.md
  - .agents/skills/slice/scripts/slice.py
  - .agents/skills/build/SKILL.md
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/tidy/SKILL.md
  - .agents/git-hooks/pre-push
  - .agents/hooks/session-start.sh
  - mods/session-viz/hooks/plan.tsx
  - tasks/todo.md
---

# Spec: One file per plan and per session, so open PRs stop conflicting on tasks/todo.md

## Behavior

Each feature's plan block and each session's summary live in their own file.
`tasks/todo.md` keeps only index rows. Two branches that each run a full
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

New files are new paths, so they never conflict.

| Content | Today | After |
|---|---|---|
| `## Plan: <feature>` block, handovers, `> Blocked:` lines | appended to `tasks/todo.md` | `tasks/plans/<feature>.md`, with one block per file and the same grammar |
| `## Session Summary — [date] [a..b]` | appended to `tasks/todo.md` | `tasks/sessions/<YYYY-MM-DD>-<branch-slug>.md` |
| routine step ledgers | appended to `tasks/todo.md` | in the session file |
| index rows (id, title, status, link) | `tasks/todo.md` | `tasks/todo.md` (unchanged) |

## Inputs

- The feature slug `/slice` already derives from the spec path (`specs/<feature>.md`)
  or the no-spec title.
- The branch name and the session's commit range that `/wrap-up-session` already
  computes.

## Outputs

- `tasks/plans/<feature>.md`: exactly the block grammar in
  `slice/references/plan-block.md`, starting with `## Plan: <feature>`.
- `tasks/sessions/<date>-<branch-slug>.md`: the `## Session Summary — …` heading
  and its bullets, plus a routine's step ledger.
- A one-time migration commit:
  - Open plan blocks move to `tasks/plans/`.
  - Closed blocks and old summaries are deleted. Git history keeps them; the
    migration commit's message names the commit before it, so `git show <sha>:tasks/todo.md` finds them.
  - `tasks/todo.md` is left with index rows only. This closes #143.

## Edge Cases

- **Two sessions on one branch on the same day** append to the same session file.
  Only that branch writes it, so this cannot conflict.
- **Re-slicing a feature** replaces its plan file section by section, as the
  block is replaced in place today. There is never a second file for one feature.
- **Adjacent index-row edits.** Two PRs that flip neighbouring rows in
  `tasks/todo.md` can still conflict, because git treats touching hunks as a
  conflict. This is rare compared with append/append, and a one-line conflict.
  Decision 4 covers removing the index under the GitHub provider.
- **The pre-push wrap-up gate** looks for an added `## Session Summary` line in
  `tasks/todo.md` today. It looks in any added or changed `tasks/sessions/*.md`
  instead. It accepts the old location for one release, so branches cut before
  the change are not recorded as debt.
- **Readers of the "active plan"** need a new rule for which plan is current.
  These are the session banner, session-viz's plan pane and `slice.py ready`/`link`.
  The current plan is the plan file whose spec the session recorded (as session-viz
  does today); failing that, the most recently modified plan file with an open row.
- **A downstream project mid-feature** at upgrade time: `/sync` runs the
  migration once, so an open block keeps its rows and handovers.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Where does a plan block live? | `tasks/plans/<feature>.md`, one rule for spec and no-spec plans alike | user (2026-12-11) | A new path per feature cannot conflict. Embedding the plan in `specs/<feature>.md` would put mutable progress in a reviewed document and still need a second place for no-spec plans. |
| 2 | Where does a session summary live? | `tasks/sessions/<date>-<branch-slug>.md` | user (2026-12-11) | Same reason. The summary's commit range already identifies the session. |
| 3 | What happens to closed blocks? | Deleted by the migration commit. Git history keeps them. | user (2026-12-11) | Nothing to maintain. An archive file would only duplicate what `git log -p tasks/todo.md` already holds. |
| 4 | Keep the index under the GitHub provider? | Yes, for now. A later issue can drop it where the tracker is the source. | assumed | Out of scope, and it changes `/task-registry`'s contract. |
| 5 | How long is the old summary location accepted? | One release, then the gate reads only `tasks/sessions/` | assumed | Branches already open at the change keep passing the gate. |

## Acceptance Criteria

1. A fixture repository with two branches that each run `/slice`, `/build`
   and `/wrap-up-session` for different features merges both into master with no
   conflict. `git merge-tree` shows none. The same holds for the GitHub
   mergeability check, which ignores `.gitattributes`.
2. `slice.py validate`, `ready`, `link` and `check` read and write
   `tasks/plans/<feature>.md`. `/build` handovers and `> Blocked:` lines land there.
3. The session banner, session-viz's plan pane and `/tidy` find the active plan
   under the rule in § Edge Cases.
4. The pre-push wrap-up gate accepts a summary in `tasks/sessions/`, and accepts
   one in `tasks/todo.md` for one release.
5. After migration, `tasks/todo.md` holds only index rows, every open row and
   handover survives in its plan file, and #143's check passes.
6. `/sync` runs the migration once in a downstream project and is a no-op afterwards.

## Implementation Paths

- `slice/scripts/slice.py`: `--index` becomes `--plan` (the plan file). `link --index`
  lists the state of every plan file.
- `slice/SKILL.md`, `slice/references/plan-block.md`, `build/SKILL.md`,
  `wrap-up-session/SKILL.md`, `tidy/SKILL.md`: name the new paths.
- `.agents/git-hooks/pre-push`: the wrap-up gate's evidence location.
- `.agents/hooks/session-start.sh` and `mods/session-viz/hooks/plan.tsx`: the
  active-plan rule.
- A one-time migration script under `slice/scripts/`, run by `/sync`.
- Tests: `test-slice.sh`, `test-pre-push-gate.sh`, `test-session-start.sh`, the
  session-viz plan tests, and a new two-branch merge fixture for AC 1.

## Build Order (proposed, for /slice)

1. **Plan files.** `slice.py` and the skills write and read `tasks/plans/`, the
   active-plan rule lands in the banner and session-viz, and the two-branch merge
   fixture is added.
2. **Session files.** `/wrap-up-session` writes `tasks/sessions/`, and the
   pre-push gate reads both locations.
3. **Migration.** The script is written, this repository's `tasks/todo.md` is
   migrated, and `/sync` runs the script downstream.
