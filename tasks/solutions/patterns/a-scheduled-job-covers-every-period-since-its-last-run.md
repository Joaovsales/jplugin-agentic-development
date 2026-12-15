---
title: A scheduled job covers every period since its last run, not only the latest
date: 2026-12-14
problem_type: pattern
module: specs/session-recap.md (the run window)
tags: [scheduling, catch-up, retention, cursor, cumulative, snapshots, session-recap]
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

The cloud revision (2026-12-15) went one step further after a critic pass. A
cursor read off "the newest stored week" has two holes: a period with no data
writes nothing, so the cursor never moves past it, and an item refused this
run can never be re-read, because the next run starts after its period. Make
the cursor the end of the last published run, and publish a run record even
when it found nothing. When the source's values are cumulative (session cost),
store each run's snapshot as-is and compute the per-period change at render
time: a period's figure is the change since the item's previous snapshot, so a
long-lived item is never counted twice and nothing is merged in place.
