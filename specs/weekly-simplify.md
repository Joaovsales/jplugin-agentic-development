---
implementation_paths:
  - .agents/skills/make-it-simpler/**
  - .agents/skills/task-registry/lanes/simplify.md
  - .agents/skills/task-registry/templates/task-tracking.md
  - .agents/skills/wrap-up-session/references/routine-prompts/**
  - .agents/skills/wrap-up-session/references/routines.md
  - .agents/skills/wrap-up-session/scripts/routine_branch.py
  - .claude/skills/tidy/SKILL.md
  - docs/task-tracking.md
  - AGENTS.md
  - README.md
  - tests/**
---
# Spec — one weekly simplify routine

Replaces the daily `simplify` routine of `specs/make-it-simpler.md` and the
scheduled half of `specs/tidy-skill.md`. Those specs stay as the record of what
ran before.

## Behavior

`/make-it-simpler` runs one static review prompt — missed simplifications, code
worth sharing, dead code, leftovers from earlier attempts, shortcuts taken, slow
paths, always-loaded bulk — over a body of work, and applies what clears the
bar, one commit per change. With `--weekly` the body of work is the last 7 days
of merges to the default branch plus the tree's largest costs, and every open
`simplify` issue is a candidate. It ships one ready PR, or continues last
week's PR while that is open, or exits 0 with nothing.

## Why

Two weeks of the daily routine (#559, #560, #563, #580) produced one-line
wording fixes to its own docs, each wrapped in a spec, a plan and a new prose
guard, and redid work the stale-PR prune had closed (#438 → #559, #454 → #560).
`signals.py` ranked text drift only, so the routine never read the scripts or
the tests. The tidy routine's machine-local checks were `inconclusive` in every
cloud run, and its mechanical checks were already suite tests.

## Decisions

| # | Decision | Status |
|---|---|---|
| D1 | One weekly routine, Mondays 06:40 BRT, a fresh cloud session per run; the daily `simplify` and weekly `tidy` schedules stop | settled |
| D2 | Body of work: the week's merges first, then the slowest tests, largest scripts and always-loaded text; a week with no merges reviews the whole tree, areas no earlier weekly PR touched first; `signals.py` is deleted | settled |
| D3 | The bar: behavior kept (same tests before and after), and net lines removed or a measured saving; a bug only with a failing test; wording only for always-loaded text; no test that only pins prose | settled |
| D4 | One batched PR; diff stats split code / tests / skill prose / other; no spec, plan or filed issue; nothing clears the bar → no PR; an earlier PR still open is carried forward by cherry-pick into the new branch and closed, because merging the default branch into it would put the week's other work under the unattended scan | settled |
| D5 | `/quality-gate` and `/wrap-up-session` still run; the reviewer drops a finding with no reproduction | settled |
| D6 | The `tidy` routine, its lane and its prompt are deleted; `/tidy` stays a hand-run skill | settled |
| D7 | The `simplify` lane keeps its label selector, so downstream configurations still load; its chain loses `/plan` and `/build` | settled |
| D8 | `/wrap-up-session`'s session file and run-ledger record still land: every session writes them and cost tracking reads them | settled |

## Acceptance Criteria

1. `/make-it-simpler` is its `SKILL.md` alone: no ranking script and no reference pages.
2. `task-registry lanes simplify` prints the chain `/make-it-simpler -> /quality-gate -> /wrap-up-session`.
3. No `tidy` lane, routine prompt, routine-table row or `CONTRACT_ROUTINES` entry remains.
4. The routine contract's linkage table has one simplify row, `routine/simplify/<YYYYMMDD>-sweep`, closing each fixed `simplify` issue.
5. `bash tests/run.sh` passes.
