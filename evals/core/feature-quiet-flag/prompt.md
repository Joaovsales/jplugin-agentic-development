---
name: feature-quiet-flag
runs: 1
max_turns: 80
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Edit, Write, Bash, Agent, Skill]
---

Add a `--quiet` option to `csvtool.py summary` that leaves out the two header lines ("CSV summary" and the dashes). Keep it small. Work locally only: no push, no PR.
