---
title: A scheduled job covers every period since its last run, not only the latest
date: 2026-12-14
problem_type: pattern
module: specs/session-recap.md (the run window)
tags: [scheduling, catch-up, retention, cursor, cumulative, snapshots, session-recap]
applies_when: specifying a recurring job whose default input is "the most recent period" (week, day, release) over a source that expires or reports cumulative values
---

A job that reads only "the most recent period that ended" never catches up a
missed run, and once the source expires that period is lost with no trace.
Start each run where the last *published* run ended, read from the remote
store rather than a local checkout, and publish a run record even when the run
found nothing, so the cursor always moves. A cursor read off "the newest stored
period" has holes: a period with no data writes nothing, so the cursor sticks.

Do not promise to re-read an item a run refused: the next run starts after
that period, so the item is gone. Refuse only what cannot be stored (a broken
computed field), and store a bad judged value as null with a count.

When the source's values are cumulative (session cost, tokens), store each
run's snapshot as-is and compute a period's figure at render time as the change
since the newest earlier snapshot that holds the item. A long-lived item is
then never counted twice, an item idle for a period is not counted again, and
nothing is merged in place.

History: the `/session-recap` SQLite draft (2026-12-14) used a newest-week
cursor and a dirty mark per week; the cloud revision (2026-12-15) replaced both
after a critic pass and a quality-gate pass.
