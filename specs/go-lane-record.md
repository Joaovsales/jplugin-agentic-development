---
implementation_paths:
  - .agents/skills/build/scripts/run_ledger.py
  - .agents/skills/go/SKILL.md
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/build/references/run-ledger.md
  - tests/test-run-ledger.sh
---

# Record the /go lane in the run record

> Issue #536. Contract it extends: `specs/run-ledger.md` § Entities.

> **Amended** by `specs/tracker-owned-index.md` (2026-12-22): lane blocks moved from `tasks/todo.md` to `tasks/lanes/<branch-slug>.md`, under every provider; this spec now says so.

## Behavior

`/go` writes one prose lane block per invocation to `tasks/lanes/<branch-slug>.md`.
Directly under its `## Lane:` heading the block now carries one machine-readable
key line:

```markdown
## Lane: investigate — why does the cache entry survive logout
<!-- go lane=investigate chain=how,why date=2026-12-22 -->
1. Restate the question …
```

`/wrap-up-session` records every run with `run_ledger.py record`. It now also
passes `--lane-from tasks/lanes/<branch-slug>.md`, and `record` stores the `lane` of the newest
key line the branch added to that file since `--base` (the working tree against
the fork point, so a block not yet committed counts too). The run record then
carries `lane` next to its PR, sessions and slices, so stats per lane read one
field instead of parsing a heading.

`record --lane <name>` sets the lane explicitly, for a caller that already
knows it.

## Inputs

- `--lane NAME`: `[a-z][a-z0-9-]*` (a lane file's stem in the task-registry
  catalogue). Anything else is a usage error (exit 2).
- `--lane-from PATH`: a tracked or untracked file in the repository `record`
  runs in. Lines added since `--base` that match
  `<!-- go lane=<name> chain=<skills> date=<YYYY-MM-DD> -->` are keys; the last
  one wins. `--lane` and `--lane-from` together are a usage error.

## Outputs

- The run record gains `lane`: a lane name, or absent. A record with `lane`
  that is not a lane name is refused on load (exit 1), like any malformed field.
- `record: recorded <run-id>` as before.

## Edge Cases

- No key line added on the branch (a build session started from a build prompt,
  a routine, a session that never ran `/go`): `record` keeps the stored lane, or
  writes none. Never a guessed lane.
- Old lane blocks from merged branches are in their own lane files, not in the
  diff against the fork point, so they never leak into this run.
- Two `/go` calls on one branch: the newer block's lane wins.
- `--lane-from` outside a git work tree, or a path git cannot diff: refused
  (exit 1) with git's message, never silently skipped.
- A legacy block (no key line) is ignored; `/memory-maintain`'s rewrite does not
  invent one.

## Decisions

| # | Decision | Status |
|---|----------|--------|
| D1 | Key line is an HTML comment under the heading, not a change to the heading, so the prose block and its existing readers stay as they are. | settled |
| D2 | `record` stores `lane` only. `chain` and `date` stay in the key line: the chain is derivable from the catalogue and the date from `recorded_at`. | settled |
| D3 | `record` reads the key itself (`--lane-from`) instead of the wrap-up agent grepping, so the "only what this branch added" rule lives in one tested place. | settled |
| D4 | No per-lane breakdown in `stats` yet: the issue asks for the field; a breakdown waits until records carry it. | settled |

## Acceptance Criteria

- AC1: `/go` § *2. Record* shows the key line under the heading and states its format, and that example line is the one `record --lane-from` reads. (`tests/test-run-ledger.sh`)
- AC2: `record --lane-from PATH --base B` stores the lane of the newest key line added since `B`, ignores key lines already present at `B`, and keeps the stored lane when none was added. (`tests/test-run-ledger.sh`)
- AC3: `record --lane NAME` stores `NAME`; an invalid name, or both options, exit 2; a stored invalid `lane` is refused on load. (`tests/test-run-ledger.sh`)
- AC4: `/wrap-up-session`'s record call and `build/references/run-ledger.md` pass `--lane-from tasks/lanes/<branch-slug>.md`. (`tests/test-run-ledger.sh` doc pin)

## Implementation Paths

- `.agents/skills/build/scripts/run_ledger.py`: `--lane`, `--lane-from`, `lane_added`, `load_record` check.
- `.agents/skills/go/SKILL.md` § 2: the key line.
- `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/build/references/run-ledger.md`: the record call.
- `specs/run-ledger.md` § Entities: the `lane` row.
- Tests: `tests/test-run-ledger.sh`.

## Build Order

Sizing: 1 slice. The option, its reader and the two docs that call it change together.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Lane in the run record | `/go` key line, `record --lane` / `--lane-from`, wrap-up passes it | `.agents/skills/build/scripts/run_ledger.py`, `.agents/skills/go/SKILL.md`, `.agents/skills/wrap-up-session/SKILL.md`, `.agents/skills/build/references/run-ledger.md`, `specs/run-ledger.md`, `tests/test-run-ledger.sh` | — | 1, 2, 3, 4 | `bash tests/run.sh tests/test-run-ledger.sh` | 6 files · 3 systems · 4 ACs |
