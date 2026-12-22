---
implementation_paths:
  - .agents/skills/sync/scripts/sync-managed-block.py
  - .agents/skills/sync/SKILL.md
  - .agents/hooks/session-start.sh
  - .github/workflows/sync-template.yml
  - tests/test-sync-managed-block.sh
  - tests/test-session-start.sh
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

1. After `sync-managed-block.py --plugin-json P --commit C`, `.agents/.jplugin-version`
   holds P's version and C.
2. `--dry-run` writes no stamp; one flag without the other exits 2 with nothing written;
   a `plugin.json` without a version exits 2 with nothing written.
3. The `TEMPLATE DRIFT` line names the project's recorded version and commit and the
   template's current version, on the fetch path and the cached path.
4. A project with no stamp prints `unrecorded version` in the drift line.
5. `/sync` Step 5 and `sync-template.yml` pass both flags.

## Build Order

| Slice | Delivers | ACs |
|---|---|---|
| 1/2 | Stamp write in `sync-managed-block.py`; callers in SKILL.md Step 5 and `sync-template.yml` | 1, 2, 5 |
| 2/2 | Drift line names both versions | 3, 4 |
