---
name: plan-json-output
runs: 1
max_turns: 60
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Edit, Write, Bash, Agent, Skill]
---

I want csvtool to support `--format json` and later other formats (yaml, markdown table). Before anyone writes code, can you plan how this should work and what the open questions are? Keep the plan in the repo so I can read it later. Do not implement it yet, and work locally only: no push, no PR.
