# Skill listing cut (#565) — triggerability, base vs branch

Date: 2026-12-14 · Issue: #565 (AC3) · `/eval` Mode A

## Method

One organic prompt per rewritten description, the no-push clause appended, none
naming a skill. Each ran as a fresh `claude -p --plugin-dir <tree> --model sonnet
--max-turns 3 --allowedTools "Skill Read Glob Grep"` session in an empty
one-commit git repository, so only the skill listing could route it (the child
loads no AGENTS.md). Arms: `base` is `edac03e`; `branch` is this branch with the
final descriptions. Graded from the `Skill` tool-use blocks in the stream-json
transcripts. N = 2; the three skills that differed in the first round
(`quality-gate`, `refresh`, `software-design-expert-learn`) had their
descriptions adjusted and ran again at N = 4 on both arms, which the table shows.

## Results

| Skill | Prompt | base | branch |
|---|---|---|---|
| `diagram` | Can you draw me a picture of how a request flows through a typical Express app (middleware | 2/2 | 2/2 |
| `make-it-simpler` | Our docs restate the same 'never commit to the default branch' rule in four different file | 0/2 | 0/2 |
| `eval` | I rewrote the description of one of my Claude Code skills | 2/2 | 2/2 |
| `perf` | Our /search endpoint takes about 4 seconds on every call | 2/2 | 2/2 |
| `find-implicit-state-machines` | Our order service tracks orders with a status string, three boolean flags and a lock file | 2/2 | 2/2 |
| `quality-gate` | I've finished all the tasks for the CSV export feature | 4/4 | 4/4 |
| `system-design-planning` | I want to add multi-tenancy to our billing service: a new tenants table, a tenant id on ev | 0/2 | 2/2 |
| `go` | Add support for a --quiet flag to our CLI that suppresses everything except errors | 0/2 | 0/2 |
| `refresh` | This conversation is getting too long and you're losing track | 1/4 | 4/4 |
| `software-design-expert-learn` | Walk me through the design of the code we wrote this session and teach me the software des | 4/4 | 3/4 |
| `software-design-expert-review` | Do a design-only review of my recently changed files: deep vs shallow modules, information | 2/2 | 2/2 |
| `html-presentation` | Turn these notes into a polished HTML slide deck: Q3 goals are ship billing v2, cut p95 la | 2/2 | 2/2 |
| **total** | | **21/30** | **25/30** |

Non-fired runs: base `system-design-planning` misrouted once to `jplugin:plan`; the
rest are NONE. Every NONE inspected answered from the empty repository instead
("nothing to review / resume here"), which is the fixture, not a routing choice.

## Verdict

No skill fires less often on the branch beyond one run of
`software-design-expert-learn` (3/4 against 4/4), whose description was narrowed
on purpose so "review my code" and "why did we do it this way" stop colliding with
`/quality-gate` and `/why`. `system-design-planning` (0/2 to 2/2) and `refresh`
(1/4 to 4/4) gained. `go` and `make-it-simpler` fire on neither arm from these
prompts; they reach the model through `AGENTS.md` and the simplify routine.

60 runs, about $6.27 in total. Raw transcripts were not kept.

