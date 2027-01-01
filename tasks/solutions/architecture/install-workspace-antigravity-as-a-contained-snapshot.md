---
title: Install workspace Antigravity as a contained snapshot
date: 2027-01-01
problem_type: architecture-decision
module: scripts/install-antigravity.py
tags: [antigravity, workspace, installation, relocation]
applies_when: Installing jplugin for an Antigravity workspace without an external runtime dependency
---

## Decision

Use an explicit self-contained snapshot in `.agents/plugins/jplugin`; user scope remains the default.

Source: [Native Antigravity support D4](../../../specs/antigravity-native-support.md#decisions).

## Evidence and consequences

`scripts/install-antigravity.py:240` selects the workspace-contained target or the user plugin directory. `scripts/install-antigravity.py:45` constructs the complete runtime payload and rejects source symlinks.

Update the snapshot through an explicit installer rerun. External symlinks would break the workspace boundary and relocation contract.

Related: [shared core with harness adapters](claude-code-primary.md).
