---
title: In claude plugin eval's Linux sandbox, Bash cannot write the workspace and every Bash result looks like an error
date: 2026-12-22
problem_type: tooling
module: claude plugin eval (Claude Code 2.1.355); evals/resume; evals/resume/gates.py
tags: [eval, claude-plugin-eval, sandbox, bash, trace, graders]
applies_when: writing a plugin eval case that grants Bash, or grading a run from its kept out/trace.jsonl
---

## What the runner does here

Observed on 2026-12-22 building `evals/resume` (Linux, `bubblewrap` + `socat`):

- **Bash cannot write the workspace.** `.git`, every scaffolded file and the
  temp dir are read-only to Bash (`sed -i`, `>`, `tee`, `git add`, `mktemp -d`
  all fail with "Read-only file system"); the Edit and Write tools still change
  files. A case cannot ask for a commit, and a gate script must print its
  verdict, not write it. The agent spends a turn or two finding this out.
- **`is_error` is set on almost every Bash result.** Each call ends with a
  read-only notice about the harness's own cwd file, so a successful command
  still reads as `Exit code 1`. Judge a shell write by its output (the target
  file named with "Read-only file system", `sed: couldn't`), never `is_error`.
- **Graders that work:** `tool_used` with `tool: Bash` and an `input_match`
  regex over the command is scored under with-without (only `tool: Skill` is
  with-only); `regex` with `match: not_contains` on `target: {source: file}`.
  The `llm` judge saw only the final message: two runs whose trace proves the
  gate passed were failed because their answer mentioned an earlier PASS that
  "didn't count". Grade gate order from the trace (`gates.py`), not the judge.
- The agent model was `claude-sonnet-5-6`, which `token_cost.py` cannot price,
  so `context-efficiency.py` reports all usage as unknown until a price is added.
