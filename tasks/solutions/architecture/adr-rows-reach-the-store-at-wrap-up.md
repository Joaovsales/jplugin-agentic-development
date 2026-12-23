---
title: Write ADR-marked Decisions rows to the store at wrap-up, not during the interview
date: 2026-12-23
problem_type: architecture-decision
module: wrap-up-session
tags: [adr, spec-reconciliation, decisions, learning-store]
applies_when: Choosing when a spec decision becomes a durable ADR, or adding a writer of architecture-decision documents
---

Decisions still change during a build, and at wrap-up the spec states what was
built. So spec reconciliation is the one writer: it turns rows with `ADR` = `yes`
and a settled Source into ADRs with a `Source:` backlink, and no interview
(`/grilling`, `/grill-me`) writes anything.

Source: specs/adr-decisions.md § Decisions D4.
