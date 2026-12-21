---
implementation_paths:
  - AGENTS.md
  - README.md
  - .agents/skills/build/SKILL.md
  - .agents/skills/build/references/delegated-slice.md
  - .agents/skills/slice/SKILL.md
  - .agents/skills/tdd/SKILL.md
  - .agents/skills/task-registry/lanes/improve.md
  - .agents/skills/task-registry/lanes/build.md
  - .agents/skills/wrap-up-session/references/routine-prompts/improve.md
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/auto-push/SKILL.md
  - tests/test-slice-close-checks.sh
  - tests/test-doc-conventions.sh
  - tests/test-tdd-retirement.sh
  - tests/test-skill-contradictions.sh
  - tests/test-routines-contract.sh
  - tests/test-go-lanes.sh
  - tests/test-slice.sh
  - tests/fixtures/slice/**
---

# Spec: Slice-close checks

> Review: run 1 · 13 findings — 13 applied, 0 declined, 0 open · spec f1ae76a84745 · slice-close-checks.review.md

## Summary

A slice closes on evidence, not on the order the work was done in: every
acceptance criterion has a passing test. The project's declared lint and
type-check commands run once, before the quality gate. Writing the test first is a choice `/slice` makes
per criterion, no longer a rule for every criterion. This is the first of three
changes that make `/build` leaner; `specs/standards-single-home.md` and
`specs/lean-build-skill.md` build on it, in that order.

## Behavior

**Declared checks.** A project declares its static checks below the `AGENTS.md`
end marker, beside `Full suite:` and `Affected tests:`:

```
Lint: <command>
Typecheck: <command>
```

Each line is optional. `/build` runs every declared check in two places:

- **In Phase 2**, once, with the affected-test run after the last slice closes.
  Only an error in a file the build changed is a failure, fixed directly; a lint
  or type error needs no regression test written first. A check that fails
  without naming a file (it cannot start, or its config is broken) is a failure
  too. An error in a file the build did not touch is reported and does not stop the build. Slices do not
  wait on the checks: a slice closes on its tests, so existing lint debt never
  holds a slice open.
- **In Phase 3**, with the affected-test re-run that follows the quality gate's
  fixes.

Phase 2's old step "Run linter / type checker if configured" is replaced. A project
that declares neither line gets no static check from `/build`, and no skill
searches for a linter or guesses a command. The reason is the one behind the
declared test commands: a check either has a command a human chose, or it does
not run.

Style therefore lives in the project's linter and type-checker configuration,
where it is enforced exactly, and not in written rules a model reads.

**The pre-push hook is unchanged.** `.agents/git-hooks/pre-push` already runs a
Node project's `type-check` and `lint` package scripts, or the scripts
`package.json` names under `config.prepush`, before every push. It stays the
backstop for every lane, including the ones that never reach `/build`. The
`Lint:` and `Typecheck:` lines are what a build session reads to get the same
failure earlier, while the change is fresh. A Node project points them at the
same scripts, for example `Lint: npm run lint`; the two homes relate the way
`Full suite:` relates to a `test:fast` script the hook runs.

**Tests at slice close.** Every acceptance criterion of a slice has a test that
passes when the slice closes. Two things establish it: `/build`'s per-slice
compliance check (Step 2) names, for each criterion, the test that exercises it,
and the affected-test run at Slice Close shows those tests pass. The
`/quality-gate` tests lens remains the independent check that no criterion is
untested. The builder chooses whether the test or the code is written first.

**Test first, where marked.** § Build Order carries a `Test first` column. It
lists the acceptance criteria of that slice whose test is written and seen to
fail before the code, or `—`. `/slice` fills it only where a failing test first
buys something: a bug's expected behaviour, logic with many edge cases, or a
contract another slice builds against. Marked criteria run through `/tdd`.

**`/tdd`.** `/tdd` is the skill for test-first work: the red, green, refactor
loop, and Prove-It, its section on reproducing a bug with a failing test before
the fix. It is called for a marked criterion, by `/debug` for a fix, or when a
person asks for it, and its description says so. For the criteria it is given it
still returns only when each has a test that failed first and now passes. Its
rule for all production code, its instruction to delete code written before a
test, and its red-flags list are removed: they describe a rule that no longer
exists.

## Inputs

- The `Lint:` and `Typecheck:` lines below the `AGENTS.md` end marker.
- The `Test first` cell of a slice's row in § Build Order.

## Outputs

- A slice header marked `[x]` only when the affected tests pass.
- A Phase 2 that fails only on declared-check errors in files the build changed.
- A `Test first` column in every § Build Order `/slice` writes from now on.

## Edge Cases

- **Neither line declared.** `/build` runs no static check and reports nothing
  about it. This repository declares neither.
- **A check fails on code the build did not touch.** The error is reported
  with the tool's output and the build goes on; pre-existing lint debt is the
  project's to clear, not a gate on this build.
- **Editing the linter configuration to pass.** Gate integrity already reports a
  change to the common configuration files (`eslint.config.*`, `pyproject.toml`,
  `ruff.toml`, `mypy.ini` and the rest of `DEFAULT_PROTECTED` in
  `gate-integrity.py`) as `GATE_TAMPERED`, which stops the slice. This spec adds
  nothing to that list; a project lists other files, such as `tsconfig.json`,
  under `Protected paths:`.
- **A Build Order written before this spec.** It has no `Test first` column.
  `slice.py` accepts it, and every criterion of every slice is the builder's
  choice.
- **A legacy plan block.** Its `TDD:` rows still run through `/tdd`
  (`.agents/skills/slice/references/plan-block.md` § *Legacy block*).
- **A bug fix.** `/debug` still reproduces the bug with a failing test before
  the fix, and the `fix` lane and routine prompt still say so. That test is the
  evidence that the fix addresses the reported symptom.
- **The `AGENTS.md` size budget.** `tests/test-instruction-budget.sh` holds
  `AGENTS.md` to 16 KiB and the file is 118 bytes under it. The declared checks
  are documented as one clause added to the sentence in workflow step 4 that
  documents `Full suite:` and `Affected tests:`. The bytes come from the same
  step: its description of what `cached-suite.sh` does internally (reuse of a
  green run, waiting for another suite, the meaning of exit 3) is cut, because
  `/build` states it.
- **`project-template/AGENTS.md`.** It is not changed. It has no end marker
  until `/sync` appends the managed block, so the managed block is where a new
  project reads about the lines.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Is test-first required for every criterion? | No. A passing test per criterion at slice close is required; the order is the builder's choice | user | The slice boundary already proves the outcome; a rule about order adds cost without changing what is checked |
| 2 | Who marks a criterion test-first? | `/slice`, in a `Test first` column of § Build Order | user | The planner sees which criteria carry risk; the builder reads one cell |
| 3 | When a slice marks nothing, who decides? | The builder, freely | user | — |
| 4 | Where do lint and type-check commands come from? | `Lint:` and `Typecheck:` lines below the `AGENTS.md` end marker | user | Same contract as `Full suite:`; no discovery |
| 5 | Where do the declared checks run? | In `/build` only: once in Phase 2 and with Phase 3's re-run after the gate's fixes, failing only on errors in files the build changed | user | Per-slice gating made existing lint debt hold slices open; one run before the gate still returns the failure while the change is fresh. `/quality-gate` is left alone because its receipt records one test command and has no field for a second result; the pre-push hook covers the other lanes |
| 6 | Do the checks go through `cached-suite.sh`? | No, they run directly | assumed | They take seconds and hold no suite slot |
| 7 | Does `/debug` keep its failing test first? | Yes | assumed | A reproduction is the proof of a fix; Joao's decision was about feature work in `/build` |
| 8 | Does this repository declare `Lint:` or `Typecheck:`? | No | assumed | It has no linter in CI today; adding one is its own change |
| 9 | Does `slice.py` validate the `Test first` cell? | No | assumed | The builder reads the cell; a parser rule would add code for a column that is advice to the builder |
| 10 | Is the pre-push hook changed to read the `AGENTS.md` lines? | No | assumed | The hook is the Node backstop and works today; one more reader of the lines is more code for no new check |
| 11 | What happens to `/tdd`'s red-flags list? | Removed with the rule it enforced | assumed | Every item on it describes code written before its test, which is now allowed |

## Acceptance Criteria

- AC1: The `AGENTS.md` managed block documents `Lint: <command>` and `Typecheck: <command>` as optional lines below the end marker, and `tests/test-instruction-budget.sh` passes.
- AC2: `/build` runs each declared check once in Phase 2 and again with Phase 3's affected-test re-run, fails only on errors in files the build changed, does not gate Slice Close on them, runs none when none is declared, and no longer contains the Phase 2 step "Run linter / type checker if configured".
- AC3: The § Build Order template in `/slice` has a `Test first` column with the rule for filling it, and `slice.py validate` and `ready` exit 0 on a Build Order with the column and on one without it.
- AC4: `/build` and the delegated-slice brief require a passing test for every acceptance criterion at slice close, have the per-slice compliance check name the test for each criterion, send only `Test first` criteria through `/tdd`, and no longer tell the builder to run each criterion through `/tdd`.
- AC5: `/tdd` has no rule covering all production code, no instruction to delete code written before its test and no red-flags list; it keeps the loop and Prove-It, and its description names when it is called.
- AC6: None of these says that every task or criterion is built test-first: `AGENTS.md` workflow step 4, `README.md`'s workflow diagram and Iron Laws list, the `improve` and `build` lanes, the `improve` routine prompt, `/yolo` and `/auto-push`. Each describes a slice as closing on passing tests.

## Implementation Paths

- `AGENTS.md` — the managed block: the declared-check clause and workflow step 4.
- `README.md` — the workflow diagram's `/build` line, the Iron Laws list, and the `/tdd` row of the skills table, which `scripts/render-skills-table.py` regenerates from the skill's frontmatter.
- `.agents/skills/build/SKILL.md` — Slice Close, Step 2, Phase 2, Phase 3 and the per-slice rule.
- `.agents/skills/build/references/delegated-slice.md` — the same rule for a delegated slice.
- `.agents/skills/slice/SKILL.md` — the Build Order template and when to mark a criterion.
- `.agents/skills/tdd/SKILL.md` — the test-first skill.
- `.agents/skills/task-registry/lanes/improve.md`, `.agents/skills/task-registry/lanes/build.md` — the lane step that says "TDD against the acceptance criteria".
- `.agents/skills/wrap-up-session/references/routine-prompts/improve.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md` — their one-line descriptions of what `/build` runs.
- `tests/test-slice-close-checks.sh` — the new assertions for AC1, AC2 and AC4 to AC6.
- `tests/test-slice.sh`, `tests/fixtures/slice/**` — AC3: `slice.py` on a Build Order with and without the column.
- `tests/test-doc-conventions.sh`, `tests/test-tdd-retirement.sh`, `tests/test-skill-contradictions.sh`, `tests/test-routines-contract.sh`, `tests/test-go-lanes.sh` — existing assertions that pin the wording this spec replaces.

## Build Order

Sizing: 4 slices. Ceiling: per `slice/references/sizing.md`. Over: slices 1, 3 and 4: each pairs prose with the test files that pin it, so each touches more than two systems; slice 4 has 11 files because one sentence is restated in seven places and each restatement changes with its pin.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Declared checks | `Lint:` and `Typecheck:` lines are documented and run once in Phase 2 and again in Phase 3; nothing is run when none is declared | `AGENTS.md`, `.agents/skills/build/SKILL.md`, `tests/test-slice-close-checks.sh`, `tests/test-doc-conventions.sh` | — | 1, 2 | `bash tests/test-slice-close-checks.sh && bash tests/test-doc-conventions.sh && bash tests/test-instruction-budget.sh` | 4 files · 4 systems · 2 ACs |
| 2 | Test first column | the Build Order template carries a `Test first` column with the rule for filling it, and `slice.py` accepts a table with or without it | `.agents/skills/slice/SKILL.md`, `tests/test-slice.sh`, `tests/fixtures/slice/**` | — | 3 | `bash tests/test-slice.sh` | 3 files · 2 systems · 1 AC |
| 3 | Tests at slice close | `/build`, the delegated-slice brief and `/tdd` require a passing test per criterion at slice close and test-first only for marked criteria | `.agents/skills/build/SKILL.md`, `.agents/skills/build/references/delegated-slice.md`, `.agents/skills/tdd/SKILL.md`, `README.md`, `tests/test-slice-close-checks.sh`, `tests/test-tdd-retirement.sh`, `tests/test-skill-contradictions.sh`, `tests/test-doc-conventions.sh` | 1, 2 | 4, 5 | `bash tests/test-slice-close-checks.sh && bash tests/test-tdd-retirement.sh && bash tests/test-skill-contradictions.sh && bash tests/test-doc-conventions.sh && bash tests/test-skills-table.sh` | 8 files · 6 systems · 2 ACs |
| 4 | Other statements of the rule | the workflow summary, the lanes, the routine prompt, `/yolo` and `/auto-push` describe a slice closing on passing tests | `AGENTS.md`, `README.md`, `.agents/skills/task-registry/lanes/improve.md`, `.agents/skills/task-registry/lanes/build.md`, `.agents/skills/wrap-up-session/references/routine-prompts/improve.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `tests/test-slice-close-checks.sh`, `tests/test-doc-conventions.sh`, `tests/test-routines-contract.sh`, `tests/test-go-lanes.sh` | 3 | 6 | `bash tests/test-slice-close-checks.sh && bash tests/test-doc-conventions.sh && bash tests/test-routines-contract.sh && bash tests/test-go-lanes.sh && bash tests/test-instruction-budget.sh` | 11 files · 9 systems · 1 AC |

Build prompt:

```
Invoke `/build` for `specs/slice-close-checks.md`.
Plan: `## Plan: slice-close-checks` in `tasks/plans/slice-close-checks.md`, 4 slices, ready set 1, 2.
Files: AGENTS.md, README.md, .agents/skills/build/SKILL.md, .agents/skills/build/references/delegated-slice.md, .agents/skills/slice/SKILL.md, .agents/skills/tdd/SKILL.md, .agents/skills/task-registry/lanes/improve.md, .agents/skills/task-registry/lanes/build.md, .agents/skills/wrap-up-session/references/routine-prompts/improve.md, .agents/skills/yolo/SKILL.md, .agents/skills/auto-push/SKILL.md, tests/test-slice-close-checks.sh, tests/test-doc-conventions.sh, tests/test-tdd-retirement.sh, tests/test-skill-contradictions.sh, tests/test-routines-contract.sh, tests/test-go-lanes.sh, tests/test-slice.sh, tests/fixtures/slice/**.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: 
- `/debug`, the `fix` lane and the `fix` routine prompt keep their failing test first (decision 7).
- The declared checks run directly, not through `cached-suite.sh` (decision 6), and `/quality-gate`, `receipt.py` and the pre-push hook are not changed (decisions 5, 10).
- `slice.py` gains no rule for the `Test first` cell (decision 9).
- `AGENTS.md` stays within its 16 KiB budget; the bytes come from step 4's `cached-suite.sh` detail (edge case 7).
- An assertion that pins text this spec removes is deleted with it; one that pins text this spec rewords is rewritten to pin the new wording. Neither is loosened to pass.
```
