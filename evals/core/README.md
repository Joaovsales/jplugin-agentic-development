# core suite

Five everyday coding tasks on one small Python CLI. It is the yardstick for
harness changes: before a guardrail, budget or scaffold is removed, run the
suite on the build with it and on the build without it, and compare.

| Case | Tag | Task |
|---|---|---|
| bugfix-empty-csv | work | fix an IndexError on an empty CSV |
| feature-quiet-flag | work | add a `--quiet` flag that drops two header lines |
| plan-json-output | plan | plan a `--format json` mode and write the plan, no code |
| review-uncommitted | review | review an uncommitted diff that hides an off-by-one |
| trivial-rename | control | rename one local variable |

`base.sh` builds the shared fixture in the run workspace: `csvtool.py`, two
pytest tests, a sample and an empty CSV, a git history, and a `CLAUDE.md` that
imports an `AGENTS.md` carrying the managed block of the checkout under test,
as a project that ran `/sync` would have. Each `fixture.sh` calls it;
`review-uncommitted` then leaves its buggy diff uncommitted.

Every grader with a `weight` counts toward the score. `graders/skill.md`
(`tool_used: Skill`) is with-only under the default with-without ablation, so
it reports whether a plugin skill fired and is not scored. In `trivial-rename`
a fired skill is overhead, not credit.

## Prerequisites

The cases grant `Bash`, so the runner needs a sandbox backend. On Linux,
install `bubblewrap` and `socat` first, or every run is refused and the judge
is still billed. `tests/test-core-evals.sh` checks the case shapes and runs
every scaffold for free; run it before a paid run.

## Run

```
claude plugin eval . --eval-dir evals/core --scaffold --allow-tools Bash Edit Write --runs 2 --max-cost-usd 5 --json core.json
```

The run has two arms by default: `with` loads this checkout as the plugin,
`without` is the same model with no plugin. The result's per-case
`aggregates.delta` and the top-level `meanDelta` are the score change the
plugin makes; `costUsd` per run is the agent's spend.

The eval child does not load the workspace `CLAUDE.md` or `AGENTS.md`
(observed on Claude Code 2.1.346), so the `with` arm measures the plugin's
skills, hooks and listing, not the managed block. To include the managed
block, drive a child session yourself with
`claude -p --plugin-dir . --append-system-prompt "$(cat AGENTS.md)"` in a
scaffolded workspace.

## Compare two builds

A harness change is judged by running the suite on the build before it and the
build after it, with the same model and run count, then comparing the two
results:

```
out="$PWD"
git worktree add ../before <base-commit>
(cd ../before && claude plugin eval . --eval-dir evals/core --scaffold --allow-tools Bash Edit Write --runs 2 --json "$out/before.json")
claude plugin eval . --eval-dir evals/core --scaffold --allow-tools Bash Edit Write --runs 2 --json after.json
python3 evals/core/compare.py before.json after.json
```

`compare.py` prints one row per case and arm: mean score, mean agent cost and
mean turns in each result, and the after-minus-before change. A removal is
safe when the `with` arm's score holds and its cost does not rise; the
`without` arm is the control for model and runner drift between the two runs.
With two runs per case one judge flip moves a score by 0.5, so read a single
changed case as noise until a rerun repeats it.

## Reads, compactions and handoffs

Add `--keep-temp` to a run and
`python3 .agents/skills/eval/scripts/context-efficiency.py core.json` reads
every kept transcript: necessary and redundant rereads, compactions, handoff
bytes, first-turn context and unknown usage, per case and arm. The same works
on a read-shunt result. The 2026-12-21 figures, the before number for the
token-efficiency issues, are in
`tasks/eval-results/session-efficiency/baseline-2026-12-21.md`.

## Baseline, 2026-12-14

Plugin 1.8.53, Claude Code 2.1.346, Sonnet 5.5, two runs per case. Cost is
the `with` arm's mean agent cost divided by the `without` arm's:

| Case | with score | without score | cost, with ÷ without |
|---|---|---|---|
| bugfix-empty-csv | 1.00 | 1.00 | 1.48× |
| feature-quiet-flag | 0.50 | 0.50 | 0.97× |
| plan-json-output | 1.00 | 1.00 | 1.11× |
| review-uncommitted | 1.00 | 1.00 | 1.24× |
| trivial-rename | 1.00 | 1.00 | 1.51× |

No plugin skill fired in any `with` run, and the score delta was 0 on every
case. `feature-quiet-flag` fails its judge in both arms: the runs widen the
argument check or skip the test, which the judge counts as scope creep or an
unverified change.
