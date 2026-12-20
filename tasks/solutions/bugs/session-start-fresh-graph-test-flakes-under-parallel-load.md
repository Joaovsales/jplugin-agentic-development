---
title: Session-start fresh-graph test flakes under parallel load
date: 2026-12-14
problem_type: test-failure
module: tests/test-session-start.sh, .agents/hooks/session-start.sh
tags: [flaky-test, code-graph, session-start, mtime, parallel-suite]
symptoms: "Graph: clean HEAD and current graph are silent" (tests/test-session-start.sh:645) failed once in a TEST_JOBS=4 Linux affected run. The banner printed `code graph: stale` for a graph.json written right after the commit. The same file passed 244/244 twice when run alone, and the next full affected run on the same tree passed.
root_cause: Not yet diagnosed. The hook marks a graph stale when its mtime_ns is below `git log -1 --format=%ct` × 1e9, or when a changed code file is newer than it. The fixture commits main.py and then writes graph.json in the same second, so any clock skew between the commit timestamp and the filesystem's mtime makes the graph look older than HEAD.
resolution: Open. A likely fix is to set the fixture's graph mtime explicitly a second past the commit (`touch -d @$(( $(git log -1 --format=%ct) + 1 ))`) rather than relying on wall-clock order.
---

**Status**: open

Seen on 2026-12-14 in a WSL Ubuntu clone at 5e484185 while closing the
spec-review-trigger build. The change under test did not touch the hook or the
test. Before calling this failure a regression, re-run the file solo and
compare it with the clean base (see the loaded-run notes in memory).
