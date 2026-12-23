---
title: Write § Decisions as one six-column table in every planning skill
date: 2026-12-23
problem_type: architecture-decision
module: plan
tags: [decisions, spec-format, adr, system-design-planning]
applies_when: Changing the shape of a spec's § Decisions table or adding a planning skill that writes one
---

Specs carried ten § Decisions layouts. `/plan` and `/system-design-planning`
write one table, `| ID | Question | Decision | Why | Source | ADR |`, and
`/spec-review` writes its gate rows in it. Old specs are not migrated, because
`plan_sections.parse_decisions` already reads the new shape and every older
one, so no script changed.

Source: specs/adr-decisions.md § Decisions D3.
