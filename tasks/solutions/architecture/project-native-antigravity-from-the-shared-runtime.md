---
title: Project native Antigravity from the shared runtime
date: 2027-01-01
problem_type: architecture-decision
module: scripts/install-antigravity.py
tags: [antigravity, native-bundle, shared-core]
applies_when: Adding or updating the native Antigravity distribution
---

## Decision

Project the canonical runtime and separate native adapter into a native bundle; derive metadata from the existing release manifest.

Source: [Native Antigravity support D2](../../../specs/antigravity-native-support.md#decisions).

## Evidence and consequences

The installer projects the manifest in `scripts/install-antigravity.py:34` and copies the canonical runtime plus native adapter in `scripts/install-antigravity.py:45`. This preserves one authored skill tree and confines transport differences to the adapter.

Keep native transport out of the shared shell hooks. Forking authored skills or release metadata would create independent update surfaces.

Related: [shared core with harness adapters](claude-code-primary.md).
