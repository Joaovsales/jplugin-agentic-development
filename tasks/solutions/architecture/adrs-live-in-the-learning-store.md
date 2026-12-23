---
title: Keep ADRs in the learning store's architecture folder
date: 2026-12-23
problem_type: architecture-decision
module: tasks/solutions
tags: [adr, learning-store, decisions, retrieval]
applies_when: Deciding where a hard-to-reverse design decision is recorded so agents find it before changing an area
---

Agents already find the store's documents by grepping frontmatter, and
`tasks/solutions/architecture/` held 18 decision documents. ADRs live there with
`problem_type: architecture-decision`, with no `docs/adr/` and no index file,
because a second home would split the record and cost agents a second search.

Source: specs/adr-decisions.md § Decisions D1.
