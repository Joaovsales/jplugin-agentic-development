---
title: A newest-by-commit rule must say what a tie means
date: 2026-12-11
problem_type: pattern
module: .agents/skills/slice/scripts/slice.py (active_plan), migrate_task_files.py
tags: [active-plan, git-history, migration, shallow-clone]
applies_when: a script picks "the newest" file by git commit time, or a migration writes many files in one commit
---

## The rule

A rule that picks one file by its last commit time has three cases besides the
easy one, and each needs a stated answer:

- **A tie.** One commit that writes many files (a migration, a bulk rename)
  gives them all one time. Breaking the tie by path picks an arbitrary file and
  reports it with full confidence. `slice.py active` names no plan on a tie
  instead, and the next commit to one of them breaks it.
- **A shallow clone.** A depth-1 clone grafts every file onto one commit, so
  every file ties. The rule refuses there (exit 2, naming `git fetch
  --unshallow`) rather than answering differently from a full clone.
- **A project below the git top level.** `git status --porcelain` and `git log
  --name-only` print paths from the top level, not from `git -C <dir>`. Match
  against `git rev-parse --show-toplevel`, or nothing matches and every file
  ties silently.

## What it cost

On issue #381 the first build broke ties by path. After the migration
commit the banner named a September plan as the active one, out of six open
migrated plans. The three cases above were each found by a separate review
pass; `tests/test-active-plan.sh` now holds a case for each.

## Readers of "none"

Once a tie can mean "none", a reader that took "none" to mean "nothing open"
is wrong: `/yolo` checks for open plans with `slice.py link --plans` and only
uses `active` to choose one.
