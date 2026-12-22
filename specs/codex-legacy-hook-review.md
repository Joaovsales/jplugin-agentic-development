---
status: built
implementation_paths:
  - scripts/render-codex.py
  - scripts/install-codex.sh
  - tests/test-codex-install.sh
  - README.md
---

# Codex legacy hook review

Issue: #601. Surface: `scripts/render-codex.py` (`--merge-hooks`),
`scripts/install-codex.sh`, `tests/test-codex-install.sh`, `README.md`.

## Behavior

`install-codex.sh` merges one jplugin handler per lifecycle event
(SessionStart, PreCompact, SessionEnd) into `$CODEX_HOME/hooks.json` and reports
the merge the same way under `--preview`, which writes nothing.

- An entry is the adapter's when it is a simple invocation (`script`,
  `bash script`, `python3 script`, `/usr/bin/env python3 script`) of the
  installed adapter file or of the event's pre-rename file. The first such entry
  is rewritten in place; later copies are removed. When none exists the handler
  is appended. The entry kept is one already current when there is one, else
  the first. A removed copy moves the hooks after it; each moved hook is named
  for review too.
- Every other entry keeps its content and position. An entry whose command
  names a `workflow[-_]session[-_]start|pre[-_]compact|session[-_]end` script,
  or names the pre-rename file inside a compound command, is listed as a
  possible duplicate with its event, scope and exact command, and the user is
  told to disable that entry in `/hooks`.
- The file is written only when something changes; the previous file is kept as
  `hooks.json.jplugin-backup`. Each added or changed handler is named for review
  in `/hooks`; the installer approves nothing.

## Decisions

1. Provenance (#601 asked for it before any automatic classification): no
   commit in this repository's history ever installed `workflow_session_start.py`,
   `workflow-pre-compact.sh` or `workflow_session_end.py`, and no `install.sh`
   ever registered `~/.claude/hooks/pre-compact.sh`. They are unverified, so
   they are reported and never migrated. The only verified signatures are the
   adapter's own pre-rename files (`coding-agent-workflow-*`).
2. Codex keys hook state by source, event, group index and handler index (the
   key format third-party trust tooling reads; Codex documents only the hash). A
   verified entry is rewritten in place rather than deleted and appended, so the
   hooks after it keep their positions.
3. A compound command that names a pre-rename file is no longer removed (the
   old match deleted the user's whole command); it is reported as ambiguous.
4. Undo is the backup copy, not a separate restore command.
5. Out of scope: the Claude Code `~/.claude/settings.json` PreCompact case,
   which #601 names as a separate detection case; project-scope Codex hook
   files, which the installer does not write.

## Acceptance Criteria

1. A mixed fixture covering all three events with unrelated, ambiguous and
   suspected entries ends with exactly one jplugin handler per event; unrelated
   entries keep their content and position.
2. `--preview` writes neither `hooks.json` nor a backup, and names every
   suspected and ambiguous entry with its event and exact command.
3. Copying the backup back restores the original file byte for byte; a second
   run reports the hooks current and changes nothing, backup included.
4. Each added or changed handler is named for review in `/hooks`, and the output
   says the installer approves nothing.

All four are exercised by the issue #601 case in `tests/test-codex-install.sh`.
