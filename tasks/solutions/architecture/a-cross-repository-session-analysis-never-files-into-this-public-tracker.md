---
title: A cross-repository session analysis never files into this public tracker
date: 2026-12-11
problem_type: architecture-decision
module: specs/session-recap.md, the workflow producer (.agents/skills/eval/scripts/workflow-incidence.py)
tags: [privacy, transcripts, tracker, workflow-producer, session-recap]
applies_when: designing anything that reads Claude Code transcripts from more than this repository's sessions, or that would file issues from what it finds
---

This repository is public, and its tracker configuration lets scheduled runs
write with no approval (`docs/task-tracking.md:20`, `require_write_approval = false`).
An analysis that reads the operator's sessions from every repository can
therefore leak prompts, private project names or paths into a public issue
with no person in the loop.

The first draft of `/session-recap` (PR #549) did exactly that: it labeled
every local session and filed up to three harness issues itself. A critic pass
caught it. The settled design (specs/session-recap.md § Decisions D1) keeps
the cross-repository view in a private store the operator owns (a Notion
database at first, a local SQLite file on 2026-12-14, a private git data
repository since 2026-12-15) and files nothing.
Harness issues come only from the existing `workflow` producer, which reads
this repository's sessions alone and states findings as anchors and counts,
never excerpts (`.agents/skills/sweep/references/lens-workflow.md` § *Scope and
privacy*).

Before speccing a new transcript reader or issue producer, grep
`.agents/skills/eval/scripts/` first: `read_transcript.py` is the one reader
of the format, and `workflow-incidence.py` already has scope, redaction,
bounds and a cursor.
