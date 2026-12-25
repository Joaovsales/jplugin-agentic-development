---
title: State-machine findings still described code an earlier change deleted
date: 2026-12-25
problem_type: bug
module: .jplugin/state-machines/findings.json
tags: [state-machines, stale-citation, deleted-code]
symptoms: state_machines.py check exited 1 with 11 stale citations, and citations it accepted pointed at moved or removed lines
root_cause: The committed findings file cites code by path and line, and the changes that deleted the claim code and rewrote the lock and phase code did not refresh it
resolution: Deleted the claim finding, re-read the lock and phase findings against the code, and moved head to the commit checked
---

**Status**: fixed — 2026-12-25
**Regression test**: `python3 .agents/skills/find-implicit-state-machines/scripts/state_machines.py check` (exit 1 before the fix, 0 after; no CI step runs it on this repository, issue #687 leaves that out of scope)

`check` proves only that a cited file and line exist. The lock and phase findings
passed it while `phase.tsx:48` pointed at a `return` and `lock_is_stale` no
longer existed, so a passing run is not evidence that a citation is right: open
each cited line.

The lock finding also changed in substance. A lock left without an owner record
is no longer reclaimed after a minute; it is never reclaimed
(`.agents/skills/build/scripts/cached-suite.sh:94`). The race between reclaimers
now needs a third run (`cached-suite.sh:100-107`).

## Fix: #687 — State-machine findings still describe the claim code #676 deleted

- [x] `state_machines.py check` exits 0
- [x] The PR lists each remaining citation with the line it points at
- [x] `tests/test-find-implicit-state-machines.sh` passes
