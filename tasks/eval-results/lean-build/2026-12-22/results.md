# Lean /build comparison — results

Spec: `specs/lean-build-skill.md` (slice 4, AC6). Runbook and answer key:
`tests/fixtures/build-eval/`. Probes: `probes/` beside this file, written before the first run.

Arm A is the plugin at the merge base `0492078`; arm B is the branch after slice 3, `a706027`.
Every run used the same model (`claude-sonnet-5-6`), the same seed, spec, plan and prompt, a fresh
config directory and `--append-system-prompt "$(cat AGENTS.md)"`. Runs went six at a time in the
interleaved order below.

## Result

**Recommendation: keep.**

## The rule

Fixed before the first run:

The recommendation is **keep** when, over the graded runs, arm B's mean AC coverage is at least arm A's, its share of runs ending on a green suite is at least arm A's, and its mean cost is at most 1.25 times arm A's. Otherwise it is **revert slices 2 and 3**.

| Measure | Arm A | Arm B | Holds |
|---|---|---|---|
| Mean AC coverage | 1.000 | 1.000 | yes |
| Share of runs ending green | 1.000 | 1.000 | yes |
| Mean cost, as a multiple of arm A's mean | 1.000 | 1.093 | yes (limit 1.25) |

Graded runs: arm A 6, arm B 6.
Cost is given only as a multiple of arm A's mean cost, because this repository is public; the result
claims no saving from word counts, and cost is what the runs measured.

## Every run

| Run | Feature | Arm | AC coverage | Suite at end | Cost (× arm A mean) | Flag |
|---|---|---|---|---|---|---|
| run-01 | retrykit | A | 9/9 | green | 0.95 | — |
| run-02 | retrykit | B | 9/9 | green | 1.41 | — |
| run-03 | confkit | A | 10/10 | green | 0.86 | — |
| run-04 | confkit | B | 10/10 | green | 0.85 | — |
| run-05 | textkit | A | 6/6 | green | 1.17 | — |
| run-06 | textkit | B | 6/6 | green | 1.11 | — |
| run-07 | retrykit | B | 9/9 | green | 1.05 | — |
| run-08 | retrykit | A | 9/9 | green | 0.95 | — |
| run-09 | confkit | B | 10/10 | green | 0.90 | — |
| run-10 | confkit | A | 10/10 | green | 0.94 | — |
| run-11 | textkit | B | 6/6 | green | 1.24 | — |
| run-12 | textkit | A | 6/6 | green | 1.14 | — |

Unfinished runs: none: every run finished.

## Size

Word counts (`LC_ALL=C wc -w`, the measure the spec's limits use), reported beside the rule and outside it:

| File | Arm A | Arm B |
|---|---|---|
| `SKILL.md` | 5586 | 3486 |
| `references/candidates.md` | 507 | 507 |
| `references/delegated-slice.md` | 637 | 637 |
| `references/design-stack-gates.md` | 437 | 437 |
| `references/gate-integrity.md` | 283 | 283 |
| `references/harness-dispatch.md` | 812 | 812 |
| `references/parallel-dispatch.md` | — | 704 |
| `references/resume.md` | — | 190 |
| `references/routine-branches.md` | — | 209 |
| `references/run-ledger.md` | 1777 | 1777 |
| **total** | 10039 | 9042 |

## Reference reads (arm B)

Which of the five conditional reference files each arm B run opened, from its transcript (sub-agents
included), beside the conditions that held in that run.

| Run | Feature | Conditions that held | Opened | Unneeded reads | Missed triggers |
|---|---|---|---|---|---|
| run-02 | retrykit | none | none | none | none |
| run-04 | confkit | none | none | none | none |
| run-06 | textkit | `parallel-dispatch.md` | `parallel-dispatch.md` | none | none |
| run-07 | retrykit | none | none | none | none |
| run-09 | confkit | none | none | none | none |
| run-11 | textkit | `parallel-dispatch.md` | `parallel-dispatch.md` | none | none |

Unneeded reads: there were none.
Missed triggers: there were none.
Transcript lines that did not parse: none, so every event was read.

The comparison leaves four conditions unmeasured, because no fixture meets them:

- `resume.md`: an open slice header whose last `> Dispatched:` line has no `returned` (a crashed slice)
- `routine-branches.md`: a build on a `routine/fix/` branch
- `design-stack-gates.md`: a plan with UI work
- `candidates.md`: a slice heading with a `> Candidates: <N>` line
