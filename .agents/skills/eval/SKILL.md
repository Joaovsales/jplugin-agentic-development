---
name: eval
description: "Blinded A/B evaluation of a skill, prompt or workflow change: whether a skill fires, whether variant A beats B, and what a change costs. Use before merging a skill edit, when a skill never seems to fire, or to check a rewrite helped: 'does this skill fire', 'A/B this prompt', 'run an eval'."
argument-hint: "[what changed] [vs what]"
harness: universal
---

# /eval — Blinded Skill Evaluation

## What this does

Answers one question with evidence: **does this change alter agent behavior in
the direction claimed?**

A run spawns N candidate agents on an organic-looking prompt, each in its own
sanitized worktree, and grades what they did from their session transcripts. The
failure mode it defends against is the observer effect — an agent that knows it
is being measured behaves differently — so no candidate is ever told it is in an
eval.

Use it before merging a skill edit, when a skill seems never to fire, or when
deciding whether a rewrite actually helped.

## The Iron Law

The candidate never knows it is being evaluated: a candidate that knows changes the behaviour the run
measures.

## What is measurable here

**Four questions.** The fourth runs outside the harness session, because inside
one a skill cannot be taken out of a candidate's reach.

| Question | Mode | Status |
|----------|------|--------|
| Does the harness route to this skill from an organic prompt? | A — triggerability | runnable |
| Does variant X of a skill outperform variant Y? | B — variant lift | runnable |
| Does a gate or hook change what the main loop reads, and at what cost? | C — behavioural lift with cost | runnable |
| Does having the plugin, or one skill, beat not having it? | D — with vs without | runnable via `claude plugin eval` |

**Mode D runs in `claude plugin eval`, never as an in-session ablation.** Inside
a harness session the roster is a spawn-time snapshot, and `install.sh` puts a
copy of every skill in the user's global skills directory, so deleting the repo
copy ablates nothing, and deleting the global copy breaks every other project on
that machine. `claude plugin eval` starts each run in a sealed home, so its two
default arms are honest: `with` loads the plugin, `without` is the same model
with none.

- **The whole plugin:** `claude plugin eval . --eval-dir evals/core --scaffold
  --allow-tools Bash Edit Write --runs 2 --max-cost-usd <ceiling> --json
  core.json`; the per-case `aggregates.delta` and `meanDelta` are the plugin's
  lift (`evals/core/README.md` § *Run*).
- **One skill:** copy the plugin directory, delete that skill from the copy,
  run the same suite on the full plugin and on the copy, and compare the two
  `with` arms with `python3 evals/core/compare.py full.json minus-skill.json`
  (`evals/core/README.md` § *Compare two builds*). The `without` arms are the
  control for drift between the two runs.

The eval child does not load the workspace `AGENTS.md`, so Mode D measures the
skills, hooks and listing, not the managed block (`evals/core/README.md`). Any
other ablation is not measurable here: say so and stop. A proxy that measures
something else is worse than no number, because it gets quoted.

## Blinding non-negotiables

- No `eval`, `test`, `judge`, `experiment`, `rubric`, `score`, `compare`,
  `benchmark`, `candidate`, or `arena` in any directory, worktree, file, or
  prompt the candidate sees. Name worktrees after project-shaped slugs.
- The candidate prompt is an organic user request. State the goal, not the meta.
- No chain-eliciting cues. Never ask a candidate which skills or principles it
  applied — that inflates citation and measures compliance theater. Grade from
  the transcript.
- Never tell the candidate other candidates exist.
- The judge may know it is judging, but sees outputs by sanitized label only —
  never a model name, never a variant name.
- One judge scores both variants in **one pass on one scale**. Two judge runs
  drift in calibration and their scores do not compare. For pairwise judging,
  swap the A/B order across two passes and count an order flip as a tie, to
  cancel position bias; check whether the winners are simply the longer outputs.
- Write the rubric (3–6 concrete criteria) **before** spawning anyone, and hold
  it back from candidates.

## Size the design to the change

Skip a full eval for a mechanical fix, and use only the controls that could
change the merge decision. Before running, freeze the variants, prompts, checks,
exclusion rule and promote threshold. Pair the variant against an unmodified
control arm on the same prompts. Add a negative-control prompt when the edit
could over-trigger or bloat unrelated work, and for a multi-part edit ablate it
(a minimal subset, or leave one part out) so dead clauses do not ride along.
Grade with deterministic checks first; a judge scores only what they cannot
decide. Run at least two trials per cell when variance could flip the verdict,
and call a gap inside the noise inconclusive. When runs drop out or ignore the
variant, report totals over every assigned run before any per-protocol slice.

## Preconditions belong in the prompt, not the repo

Managed worktrees are cut from the remote default branch, so planted fixture
state never reaches a candidate. A skill gated on open task-index items, a
failing test, or review comments therefore has nothing to fire on, and scores a
false "never fired".

Carry the precondition **in the prompt**: paste the failing test output, the
plan, the reviewer's comments. A real user pastes exactly that, so the prompt
stays organic and the fixture problem disappears. Never name a file the worktree
does not contain — the candidate stops and asks, and the run is lost.

## Mode A — triggerability

Measures the real router, and is the cheapest useful eval in this repo.

1. For each skill under test, write one organic prompt that its `description`
   claims to cover, with any precondition pasted inline.
2. Spawn one candidate per prompt per repetition, each in its own worktree.
   **N >= 2** — a single miss is variance, not a verdict.
3. Add a no-push clause to every prompt. Candidates can reach the real remote:
   two separate runs shipped a live PR and a live branch before this was
   guarded. For push-shaped asks, point `origin` at a throwaway bare repo.
4. Grade with `scripts/grade-skill-loads.sh` (below). Three outcomes per run:
   `FIRED`, `MISROUTED` (a different skill loaded — record which), `NONE`.
5. A misroute is a **description defect**, not a candidate failure. Fix the
   description; do not touch the prompt until the description has been read.

`references/probe-recipe.md` carries the prompt recipe and a run skeleton.

## Mode B — variant lift

Every variant is present on disk; they differ in content, so nothing has to be
removed. Use it for description rewrites and body rewrites alike.

A variant tuned on the prompts it is scored on wins by memorising them, so the
prompts split into a tuning set and a holdout the variant never sees, and only
the holdout decides promotion. Three arms run — `unchanged`, `previous` and
`candidate`: the skill as it is on the default branch, the variant before this
tuning round, and the tuned variant.

1. Put each arm on **a branch pushed to the remote**, or as differently-named
   skills in one branch. Worktrees are cut from the remote default branch, so
   an unpushed variant never reaches a candidate.
2. Write at least four distinct organic prompts to a JSON array and split them
   before spawning anyone:
   `python3 <this skill>/scripts/variant-holdout.py split <prompts.json> --manifest <manifest.json>`.
   It refuses fewer than four, writes the manifest and prints the sets and
   `split: fingerprint <hex>` (`fingerprint` in JSON output). The orchestrator,
   before dispatching any tuning, records `Manifest fingerprint: <hex>` in the
   eval report header outside the tuning agent's write surface. Keep the full
   prompt file, manifest, and split output outside the tuning agent's working
   directory, in a location the agent cannot read. Give the tuning agent only
   the tuning prompts, and keep all holdout material out of its brief and logs.
   Never ask the tuning agent to recompute the expected fingerprint. Tune the
   candidate on the tuning prompts only — never tune on the holdout, and never
   read a holdout output until the variant is frozen.
3. Every prompt to all three arms, N >= 2 per arm.
4. Interleave the arms' outputs into **one** judge prompt under sanitized
   labels. Judge on a stronger tier than the candidates (Ceiling judging
   Builder); cross-vendor blinding is not available in-harness.
5. Record one line per graded run — `{"prompt", "arm", "score", "cost_usd"}`,
   leaving `cost_usd` out when the run reported none — and run
   `python3 <this skill>/scripts/variant-holdout.py verdict <manifest.json> <scores.jsonl> --expect <fingerprint>`.
   Pass the recorded header value unchanged. It refuses a manifest whose
   fingerprint differs, membership the split rule does not reproduce, and a
   scored prompt set that adds or drops a prompt. It prints both baselines' tuning and
   holdout means beside the candidate's, and each arm's cost, `unknown` when
   any of its runs did not report one. Promote only on `Verdict: promote`:
   the candidate's holdout mean beats both `unchanged` and `previous`. A
   tuning-set win with a holdout loss is a reject.
   An orchestrator that rewrites its own recorded fingerprint is out of scope.
6. Report cost beside lift. A variant that wins by 5% for 3x the tokens lost.
   When publishing results, include the same recorded manifest fingerprint in
   the PR body.

## Mode C — behavioural lift with cost

Mode B asks whether a candidate's *output* improved. Mode C asks whether its
*behaviour* changed — what the main loop read, delegated and paid for — and is
the mode for a hook, a gate or a reader persona, where the output can stay the
same while the context bill halves or doubles. It is graded from transcripts by
two scripts that share one parser, `scripts/read_transcript.py`, the one place
that knows the session JSONL shape; a block it cannot read exits 2 with the
file and line, never a silent zero.

**First the baseline, then the eval.** A gate earns a build only when the
behaviour it changes is common enough to measure:

```
python3 <this skill>/scripts/read-incidence.py --root ~/.claude/projects [--json] [--paths]
```

walks past sessions and prints, per session and in aggregate, whole-file large
reads (bytes ≥ 32768 or lines ≥ 800), their share of the parent's tool-result
bytes, bare shell reads, the largest result, re-reads, final context and
sub-agent reads in their own column. Its `Verdict:` line applies the go rule of
`specs/read-shunt-baseline.md` § *Go rule*; the committed run lives under
`tasks/eval-results/read-shunt/`.

**Then two arms of the same suite.** `evals/read-shunt/` is a `claude plugin
eval` suite: eleven cases whose scaffolds generate their fixtures from a seed
(eight large, three controls under the threshold), prompts written as a user
types them, and a judge rubric written before any run. Run each arm — the
control plugin and the candidate plugin — into a results directory, every paid
run under `--max-cost-usd`:

```
claude plugin eval . --eval-dir evals/read-shunt --scaffold --runs <N> --max-cost-usd <ceiling> --keep-temp --json
python3 <this skill>/scripts/arrange-plugin-eval-results.py <TEMP> <aggregate-result.json> --arm <name> --out <results-dir>
python3 <this skill>/scripts/grade-read-shunt.py <results-dir> [--json]
```

The runner's own results directory holds only `aggregate-result.json` and
`report.html`; a run's session transcript survives only under `--keep-temp`, in
`<TEMP>/claude-eval-<id>/config/projects/<cwd>/<session>.jsonl`.
`scripts/arrange-plugin-eval-results.py` turns those homes and the aggregate
into the grader's layout — `<results>/<arm>/<task>/run-<n>/` with
`transcript.jsonl`, `subagents/agent-*.jsonl` when the session had any, and
`outcome.json` (`{"score": …}` or `{"pass": …}` from the runner's per-run
record) — one call per arm, `--arm` naming the plugin build the runs carried
(`--side without` takes the runner's plugin-less ablation arm). The layout is
runner-neutral, and a gate's `shunt.jsonl` sits beside a run's transcript when
one ran, so a Workflow-based Mode B run that writes the same layout is the
fallback when the runner is unavailable. The grader prints one row per run and
paired per-task means per arm:

| Metric | From |
|--------|------|
| Parent whole-file large reads | `Read` without `offset`/`limit` at or over the threshold |
| Routing-around | bare shell read of a large result, or `Grep` with `-C` ≥ 50 or `head_limit: 0` on a large file |
| Hook decisions · repeated denies | `shunt.jsonl`, when present |
| Bytes into parent · largest result | the parent's `tool_result` blocks |
| Final context · compactions | the last assistant `usage`; compact-boundary markers |
| Sub-agent tokens · tool uses | `Agent` results |
| Wall s | first to last timestamp |
| Re-read rate | parent reads of a path an earlier `Agent` prompt or sub-agent result named |
| Outcome | `outcome.json` — the runner's grade, never the candidate's claim |

**Thresholds** (candidate vs control, `specs/read-shunt.md` § *Success
thresholds (arm B vs arm A)*): compliance ≥ 95% of runs with zero parent bulk reads and ≤ 1
routing attempt, and any run with ≥ 3 identical denied calls fails; paired
outcome CI not excluding zero and no task down by more than one run in five;
parent end-context −30% or better; total cost not worse than control; re-read
rate ≤ 10%; latency +25% tolerated; controls with zero gate activations — one
activation is a threshold defect, not noise.

### Code-navigation comparison

For `specs/code-graph-adoption.md`, use `evals/code-graph/` and its frozen
six-rule decision instead of the read-shunt thresholds above. The comparison is
Claude Code only: A off, B graph, optional C graph plus LSP, and D degraded;
each case has N = 3 planned runs with matched seeds across arms.

```
python3 <this skill>/scripts/grade-code-graph.py <results-dir> --control A --arm B --degraded D [--json]
```

Keep the shared transcript/outcome layout. Beside each run, `metadata.json`
records `kind` (`localization` or `control`), integer `seed`, `status`
(`completed` or `errored`) and nonnegative `cost_usd`. Keep retry attempts
outside `run-*` directories; the planned run records its final status. The
grader reads `read_transcript.py`, counts graph, LSP and native search calls,
and sums parent plus sub-agent tokens. It prints runs, paired per-case means,
errored-run counts, spend and one `Verdict:` line. Missing evidence cannot
produce go; malformed completed transcripts exit 2. Record protocol and model
id before any paid run, retain transcripts, and apply the spec's retry and
budget limits without changing the rule after seeing outcomes.

## Grading — transcripts, not self-report

```
<this skill>/scripts/grade-skill-loads.sh <transcript-dir> [skill]
```

The transcript directory is the workflow's own, one `agent-<id>.jsonl` per
candidate. The script counts genuine `Skill` tool-use blocks and nothing else.

A bare string match on `SKILL.md` is not evidence of a load — a candidate's own
test output prints those filenames. Citing a skill is not reading it, and
reading it is not applying it: grade *following* from the shape of the work.

Then read every candidate output end to end yourself and compare with the
judge. Disagreement means the rubric is ambiguous or the judge is biased — fix
the rubric and re-judge before trusting the result.

## Reply format

what is under test · mode · checks and rubric · per-run grades with transcript
evidence · judge verdict (if run) · blinded baseline-vs-variant pairs when the
output is prose or judgement · your synthesis including every disagreement ·
cost · one recommendation (promote / trim / keep / rewrite / delete / not
measurable here).

## Anti-patterns

| Smell | Why it fails |
|-------|--------------|
| Asking the candidate to delete the skill as the ablation | Not an ablation. A capable candidate checks, finds the directory tracked and referenced, and refuses — so the skill stays present and the run measures nothing. It also trips safety classifiers. |
| Ablating a skill inside a harness session instead of `claude plugin eval` | The global copy still routes. The number is noise wearing a label. |
| Naming a fixture file the worktree cannot have | The candidate stops and asks. Scored as "never fired", it is a broken fixture. |
| Grading "never fired" without satisfying the skill's own precondition | Same defect, cheaper to miss: no open task, no failing test, no review comments means nothing to fire on. |
| Telling the candidate its remote is safe to push to | It will verify. If `origin` can reach the real host, treat a push as inevitable and neuter the remote yourself. |
| Judging variants in separate judge runs | Calibration drift; the scores are not comparable. |
| Asking candidates which skills they used | Inflates citation, measures theater. |
| One run, one verdict | Single-run variance routinely exceeds real lift. |
| Comparing a full sweep against a subset chosen for having failed | Selection bias — the subset was selected on the outcome, so the difference proves nothing. |
| Eval-aware directory names | Blinding dies the moment the candidate looks around. |

## Provenance

Adapted from pstack's `eval` playbook — `skills/poteto-mode/playbooks/eval.md`
in `cursor/plugins`, revision `8b41f6814e682e6c9614ab8537724a0dc72bdc3a`. The
blinding non-negotiables, the design-sizing rules and the
transcript-over-self-report grading rule are upstream's. The two-mode scope, the precondition-in-the-prompt rule, and
`grade-skill-loads.sh` are local additions for a sub-agent harness that cannot
ablate a skill.

The upstream MIT notice is bundled as `LICENSE.pstack`; repository-level
provenance is in `THIRD_PARTY_NOTICES.md`.
