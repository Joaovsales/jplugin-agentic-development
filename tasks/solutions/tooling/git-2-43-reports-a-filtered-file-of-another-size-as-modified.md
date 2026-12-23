---
title: Git 2.43 reports a clean-filtered file of another size as modified
date: 2026-12-23
problem_type: tooling
module: tests/test-gate-integrity.sh
tags: [git, clean-filter, cloud-container, baseline]
applies_when: tests/test-gate-integrity.sh fails "clean filter fixture: git diff sees no change" on a cloud container while CI is green
---

## The rule

The cloud container ships git 2.43.0. There, a worktree file whose size differs
from its index entry is reported modified by `git diff --name-only HEAD` and
`git status` even when its clean filter maps it back to the committed bytes, so
the gate-integrity fixture's "clean filter fixture: git diff sees no change"
assertion fails. It fails the same way on untouched master in the container and
passes in CI, so it is an environment failure, not a regression.

## Why

Reproduced in a scratch repository: commit a file, set `filter.hide.clean` to
`cat <saved copy>`, rewrite the file with shorter content — `git status` still
shows ` M`. Clearing the global git config does not change it.

## How to apply

Do not fix the product or baseline the row (a Linux platform row would XPASS on
CI). Record it in the slice outcome and the PR's closure notes, and let CI's
green run be the proof for that assertion.
