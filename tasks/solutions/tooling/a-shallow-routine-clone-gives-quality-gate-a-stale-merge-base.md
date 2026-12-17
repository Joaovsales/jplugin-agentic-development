---
title: A shallow routine clone gives /quality-gate a stale merge-base — unshallow first
date: 2026-12-15
problem_type: tooling
module: .agents/skills/quality-gate/scripts/receipt.py fingerprint, cloud routine clones
tags: [quality-gate, receipt, shallow-clone, merge-base, routines]
applies_when: running /quality-gate or receipt.py fingerprint in a fresh cloud routine clone
---

In the 2026-12-15 simplify routine the clone was shallow, and `origin/master` resolved to
an older commit (`ae1df57`) than the checked-out `HEAD` (`e719d2b`). `receipt.py fingerprint` printed
`ae1df57` as the merge-base, so the gate's file list covered hundreds of unrelated files, and
`gate-integrity.py` reported 193 findings. After `git fetch --unshallow origin`, the merge-base
was `e719d2b` and the scope was the four files the branch actually changed.

Check `git rev-parse --is-shallow-repository` before Scope. If it prints `true`, run
`git fetch --unshallow origin` first. The session banner's "a shallow clone cannot date its plan files"
warning is the same clone state.
