---
implementation_paths:
  - .agents/skills/sync/scripts/sync-managed-block.py
  - .agents/skills/sync/SKILL.md
  - .agents/hooks/session-start.sh
  - .github/workflows/sync-template.yml
  - tests/test-sync-managed-block.sh
  - tests/test-session-start.sh
  - tests/test-syncable-paths.sh
---

# Spec: `/sync` records the plugin version it landed

> Issue: [#534](https://github.com/Joaovsales/jplugin-agentic-development/issues/534)

## Behavior

`/sync` (and the reusable `sync-template.yml` caller) write a project's
managed files through `sync-managed-block.py`. That script now also writes
`.agents/.jplugin-version`, beside the target `AGENTS.md`, naming the template's
plugin version and commit that landed:

```json
{"version": "1.8.74", "commit": "<full template sha>"}
```

The session-start `🔄 TEMPLATE DRIFT` line names the project's recorded version
and commit next to the template's current version, so a project behind a
release says which one.

## Inputs

- `--plugin-json <file>`: the template's `.claude-plugin/plugin.json`.
- `--commit <sha>`: the template commit the block was read from.

Both or neither; one alone is a usage error (exit 2, nothing written).

## Outputs

- `.agents/.jplugin-version` written atomically, after `AGENTS.md` and
  `CLAUDE.md`; an outcome line `.jplugin-version: written|unchanged`
  (`would ` prefixed under `--dry-run`, which writes nothing).
- Drift line: `🔄  TEMPLATE DRIFT — project at <v> (<sha7>), template at <v>: N item(s) differ …`.
  A project with no record reads `project at unrecorded version`; an
  unreadable template version reads `template at unknown version`.

## Edge Cases

- `plugin.json` unreadable, not JSON or without a string `version`: exit 2
  before any write, naming the file.
- Block unchanged but version moved: the stamp is still rewritten.
- Block, pointer and version all unchanged, only the template commit moved: the
  stamp is left as it is, so a scheduled CI sync opens no stamp-only PR. A
  settings-only change is written by the separate merge, which the script does
  not see, so it too leaves the stamp naming the earlier commit.
- The cached drift path (no fetch within 24h) reads the template version from
  the cache's third line; an old two-line cache reads `unknown version`.

## Decisions

- D1 — The stamp lives in `.agents/.jplugin-version` (the issue's first option),
  not inside the managed block: the block is template text, and a per-sync line
  in it would itself read as drift.
- D2 — The managed-block script writes it, so `/sync` and the CI caller cannot
  disagree on what a sync records.
- D3 — The drift trigger is unchanged (files, not versions): a version bump that
  changes nothing the project holds is not drift, since skills run from the
  install.

## Acceptance Criteria

1. After `sync-managed-block.py --plugin-json P --commit C` that writes `AGENTS.md` or
   `CLAUDE.md`, finds no stamp, or finds a different version, `.agents/.jplugin-version`
   holds P's version and C; otherwise it is left as it was.
2. `--dry-run` writes no stamp; one flag without the other exits 2 with nothing written;
   a `plugin.json` without a version exits 2 with nothing written.
3. The `TEMPLATE DRIFT` line names the project's recorded version and commit and the
   template's current version, on the fetch path and the cached path.
4. A project with no stamp prints `unrecorded version` in the drift line.
5. `/sync` Step 5 and `sync-template.yml` pass both flags.

## Build Order

Sizing: 2 slices. Over: none.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Stamp write | `sync-managed-block.py` writes `.agents/.jplugin-version`; `/sync` Step 5 and `sync-template.yml` pass the flags | `.agents/skills/sync/scripts/sync-managed-block.py`, `.agents/skills/sync/SKILL.md`, `.github/workflows/sync-template.yml`, `tests/test-sync-managed-block.sh`, `tests/test-syncable-paths.sh` | — | 1, 2, 5 | `bash tests/run.sh tests/test-sync-managed-block.sh tests/test-syncable-paths.sh` | 5 files · 1 system · 3 ACs |
| 2 | Drift line | The `TEMPLATE DRIFT` line names the synced and template versions | `.agents/hooks/session-start.sh`, `tests/test-session-start.sh` | 1 | 3, 4 | `bash tests/run.sh tests/test-session-start.sh` | 2 files · 1 system · 2 ACs |
