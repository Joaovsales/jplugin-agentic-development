---
title: Keep a shared core with harness-specific adapters
date: 2026-09-01
problem_type: architecture-decision
module: CLAUDE.md, .agents, .claude
tags: [harness, shared-core, adapters, claude-code, pi]
applies_when: Adding workflow behavior that must work across Claude Code, Pi, Codex, or another supported harness
date_source: git-log
migrated_from: tasks/memory.md
---

## Keep a shared core with harness-specific adapters

The original Claude-Code-primary decision has broadened. Shared workflow rules
live in `AGENTS.md`; `CLAUDE.md:1` points Claude Code there. Canonical skills live
under `.agents/skills/`. Antigravity projects that runtime into a native bundle
and adds its transport adapter (`scripts/install-antigravity.py:45`).

The 2027-01-01 maintenance pass corrected the obsolete claim that CLAUDE.md
contains the shared rules and that Claude compatibility copies own the skills.

Put portable behavior in the shared core. Use harness adapters only where the
runtime surface genuinely differs.
