---
title: Choose one active Antigravity scope per session
date: 2027-01-01
problem_type: architecture-decision
module: README.md
tags: [antigravity, scope, enablement]
applies_when: Choosing between user and workspace jplugin installations in Antigravity
---

## Decision

Support each scope separately and select one enabled jplugin source per session, without adding a deduplication layer.

Source: [Native Antigravity support D8](../../../specs/antigravity-native-support.md#decisions).

## Evidence and consequences

`README.md:251` places scope enablement and trust in Antigravity controls and documents the single-source policy.

The owner selected this simpler contract. Simultaneous enablement remains outside the supported contract; a future change would need an explicit delivery and deduplication design.

Related: [shared core with harness adapters](claude-code-primary.md).
