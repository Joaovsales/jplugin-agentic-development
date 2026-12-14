---
title: A scheduled job covers every period since its last run, not only the latest
date: 2026-12-14
problem_type: design-pattern
module: specs/session-recap.md (collect's default week range)
tags: [scheduling, catch-up, retention, dirty-mark, session-recap]
applies_when: specifying a recurring job whose default input is "the most recent period" (week, day, release) over a source that expires
---

The SQLite revision of `/session-recap` first defaulted `collect` to "the most
recent week that ended". The first quality-gate pass caught the cost: a cron
run missed on a closed laptop is never caught up, and 30 days later the
transcripts that week depended on are deleted, so the week is lost with no
trace in any recap.

Derive the default range from the store instead: every settled period after
the newest one the store already holds, capped at what the source still keeps
(five weeks for 30-day transcripts). An empty store takes the latest period
alone.

The same review round replaced a cross-run resume list and a compare-and-clear
counter with one boolean `dirty` mark per week. Writers set it, and the
renderer clears it inside its own transaction. When a run renders "whatever
changed", that is all the resumption state it needs.
