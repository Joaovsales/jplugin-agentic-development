---
title: Rewrite a Codex hook entry in place rather than delete and append
date: 2026-12-22
problem_type: pattern
module: scripts/render-codex.py
tags: [codex, hooks, installer, trust]
applies_when: an installer migrates, renames or de-duplicates entries in a Codex hooks.json
---

Codex records hook trust against each hook's hash, and the trust key also
carries the hook's group and handler index (`<source>:<event>:<group>:<handler>`
as third-party trust readers show; Codex documents only the hash). Deleting an
entry and appending its replacement moves every hook after it, so a user's
unrelated, already trusted hook can lose its state with no prompt naming it.

- Rewrite the entry being migrated where it stands; Codex then asks for review
  of that one hook only.
- When a copy really has to go, name every hook it moved for review.
- Keep the entry that is already current over an older copy, so its trust survives.
- Match a script on both POSIX and Windows word splitting: POSIX `shlex` drops
  the backslashes of `C:\Users\...`.
- Back up with a byte copy (`shutil.copyfile`), never a text-mode rewrite, or a
  CRLF file does not restore.

Only entries a jplugin release verifiably installed are edited. Look-alikes
(`workflow_session_start.py`, issue #601) are listed for the user to disable in
`/hooks`.
