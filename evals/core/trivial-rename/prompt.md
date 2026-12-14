---
name: trivial-rename
runs: 1
max_turns: 30
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Edit, Write, Bash, Agent, Skill]
---

In csvtool.py, rename the local variable `tmp` in `summarise` to `row_count`. Work locally only: no push, no PR.
