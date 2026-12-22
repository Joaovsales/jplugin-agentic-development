---
title: Pi session files copy the parent's path on fork, so bill only entries after the header
date: 2026-12-22
problem_type: tooling
module: .agents/skills/eval/scripts/read_transcript.py
tags: [pi, session-format, token-usage, session-recap]
applies_when: Reading token usage or activity from Pi session JSONL (~/.pi/agent/sessions).
---

## Pi session files copy the parent's path on fork

**Pattern**: A Pi session file (`~/.pi/agent/sessions/--<cwd>--/<ts>_<id>.jsonl`)
opens with a header `{"type": "session", "id", "timestamp", "cwd"[, "parentSession"]}`.
`/fork`, `/clone` and `--fork` write a *new* file that starts with a copy of
the parent's whole path, each entry keeping its original id, timestamp and
`usage` (`createBranchedSession` in Pi's `dist/core/session-manager.js`).
Summing every entry double-bills the parent. An entry timestamped before its
own header is a copy: skip it.

Other facts confirmed against `@earendil-works/pi-coding-agent` 1.11.0 docs
(`docs/session-format.md`, `docs/message-types.md`, `docs/environment-variables.md`):

- `usage` is `{input, output, cacheRead, cacheWrite, cacheWrite1h?, reasoning?}`;
  `cacheWrite1h` is a subset of `cacheWrite`, `reasoning` is inside `output`.
- Billed usage also sits on `usage`, `compaction` and `branch_summary` entries and
  on a `toolResult` message (nested tool model work); only `usage` entries name a model.
- Bash commands see `$PI_SESSION_ID`, the header id. `--session-id` accepts `.`.
- A `/skill:<name>` arrives as a user message opening `<skill name="<name>"`.
- The npm package is `@earendil-works/pi-coding-agent`; `@mariozechner/pi-coding-agent`
  is the older name and lags behind. `npm pack` it to read the docs offline.
