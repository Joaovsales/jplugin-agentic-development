---
title: Restore the PreCompact checkpoint before writing a quality receipt, and parent a delta to the last GO or approved HOLD
date: 2026-12-09
problem_type: process
module: .agents/hooks/pre-compact.sh; .agents/skills/quality-gate/scripts/receipt.py write, check
tags: [quality-receipt, precompact, checkpoint, delta-scope, parent-chain]
applies_when: a session compacts between the gate's affected-test run and `receipt.py write`, or a delta re-gate follows a STOP receipt
---

## The claim

`.agents/hooks/pre-compact.sh:62` rewrites the tracked `tasks/checkpoint.md`
on every compaction. The receipt binds to the working tree, so a long gate
session that compacts ends with `receipt: invalid outcome — tests.tree: does
not match the reviewed tree`, and the scope list picks up `tasks/checkpoint.md`.
The snapshot also quotes the open rows of `tasks/todo.md`, so it is not
something to commit to a public branch by default.

A STOP receipt is not a usable parent: after one, `receipt.py check` prints
`stale missing`. A delta re-gate after a STOP passes `--parent` the last GO or
approved-HOLD receipt, with `scope` set to every path changed since that
receipt's tree.

## The rule

1. Before `receipt.py write`, run `git status --short`. If only
   `tasks/checkpoint.md` is dirty, copy it to the scratchpad and
   `git checkout -- tasks/checkpoint.md`, then write.
2. After a STOP, fix the findings, then gate the delta with `--parent <last GO
   or approved HOLD>`, never the STOP.
