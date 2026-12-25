---
title: Consume structured records before rendering human summaries
date: 2026-09-05
problem_type: pattern
module: .agents/skills/task-registry
tags: [task-registry, structured-data, progressive-disclosure, metadata]
applies_when: One workflow needs complete machine-readable state owned by another workflow whose CLI intentionally prints bounded prose
---

Human summaries are lossy by design. A caller that parses or reconstructs a record
from progressive-disclosure output can silently omit state that policy depends on.

Expose a provider-neutral library seam instead. `Registry.resolve_task` resolves a
reference, preserves provider metadata, annotates incomplete reads and unknown
dependencies, and returns the normalized task directly
(`.agents/skills/task-registry/scripts/registry/reconcile.py:161-165`).

Callers reach for the seam, never the rendered output. The original examples —
the issue router, then routine selection — have both since been deleted; the
seam they consumed is unchanged, which is the point — the pattern survives its
consumers.

Use the CLI summary for humans and semantic inspection; use the structured operation
for policy. This keeps provider selection and failure degradation inside the module
that owns them.

When one structured record spans multiple physical lines, the same losslessness
rule extends to replacement: [Logical text records must own their rewrite span](logical-text-records-must-own-their-rewrite-span.md).
