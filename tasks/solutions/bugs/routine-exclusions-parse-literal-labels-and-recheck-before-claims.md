---
title: Routine exclusions parse literal labels and recheck before claims
date: 2026-12-08
problem_type: bug
module: task-registry
tags: [task-registry, config, routines, github-provider]
symptoms: A literal percent in an exclusion label caused a traceback, and a new exclusion visible on the pre-write GitHub read did not stop a claim.
root_cause: The loader interpolated label text, and claim eligibility used the first issue read even though the GitHub adapter already refreshed it before writing.
resolution: Read the configured exclusion list raw and apply the same label validation to the GitHub pre-write snapshot.
---

**Status**: fixed — 2026-12-08

The loader treats the exclusion list as literal tracker data in
`.agents/skills/task-registry/scripts/registry/config.py:431`. The GitHub adapter
validates the refreshed labels before writing in
`.agents/skills/task-registry/scripts/registry/providers/github.py:307`. When a
write already reloads external state, apply its eligibility check to that snapshot.
The fixture in `tests/test-routine-selectors.sh` exercises both through the CLI.

The claim validator raises a dedicated refusal that the claim dispatcher
converts to the usual message and exit code 1
(`.agents/skills/task-registry/scripts/task-registry.py:354`). A provider error
would bypass stdout and `--report`. Exercise both issue snapshots with stdout
and stderr captured separately and inspect the report file.
