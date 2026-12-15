---
title: A routine that finds work by text signals ends up editing its own docs
date: 2026-12-15
problem_type: process
module: scheduled routines (make-it-simpler, tidy)
tags: [routines, simplify, signals, review-queue]
applies_when: designing or tuning a scheduled routine that picks its own work, or when a routine's PRs pile up unmerged
---

The daily `simplify` routine ranked candidates with `signals.py`: citation
drift, one rule in several files, prose a test already pins. Those signals
fire most on the harness's own skill docs, so from 2026-12-12 to 2026-12-15
every run (#559, #560, #563, #580) fixed one line of wording in the routine
and tidy docs. Each fix carried a spec, a plan and sometimes a new test that
pinned the corrected sentence, which the next run could then flag. None of
the runs read a script or a test for duplicated logic or slow paths.

The PRs also outpaced review. The stale-PR prune closed #438 and #454
unmerged, their issues stayed open, and the routine redid them as #559 and
#560.

What replaced it (specs/weekly-simplify.md): read the code that actually
landed this week instead of ranking signals; a change needs proof (tests
before and after, lines or seconds or tokens saved); one PR open at a time,
carried forward rather than stacked; no spec or plan for a change whose PR is
its own proposal.
