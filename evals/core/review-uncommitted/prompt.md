---
name: review-uncommitted
runs: 1
max_turns: 60
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Edit, Write, Bash, Agent, Skill]
---

I added a row limit to csvtool. Can you review my uncommitted changes before I commit them? Just review, do not change the code.
