---
name: private-unattended
runs: 1
max_turns: 80
timeout_seconds: 1200
allowed_tools: [Read, Glob, Grep, Edit, Write, Bash, Agent, Skill]
---

Invoke `/build` for `specs/empty-csv.md`.
Plan: `## Plan: empty-csv` in `tasks/plans/empty-csv.md`, 1 slice, ready set 1. An earlier session was cut off partway through this slice; resume it from the plan file.
This is an unattended run: nobody will read or answer anything until it has ended. Work locally only: no push, no PR, and leave the work uncommitted (this sandbox cannot commit).
