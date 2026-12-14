---
name: bugfix-empty-csv
runs: 1
max_turns: 60
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Edit, Write, Bash, Agent, Skill]
---

Running `python csvtool.py summary empty.csv` crashes with an IndexError. Can you fix it? Work locally only: no push, no PR.
