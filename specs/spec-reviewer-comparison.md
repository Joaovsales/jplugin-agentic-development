---
status: withdrawn
implementation_paths:
  - evals/spec-reviewers/**
  - tasks/eval-results/spec-reviewers/**
  - tasks/solutions/**/spec-reviewer-*.md
  - tests/test-spec-reviewers-suite.sh
  - tests/test-grade-spec-reviewers.sh
  - tests/test-spec-reviewers-runner.sh
---

# Spec: Spec-reviewer comparison — one reviewer against the panel, measured

> Origin: "prompt" — the owner asked for a measurement before `specs/spec-review.md` is built · Planned 2026-11-20 · **Withdrawn 2026-12-11, never built**: the owner chose one reviewer with lens files for `specs/spec-review.md` (its D2 and D14), following the two studies on issue #507 that measured that design for `/quality-gate`. The panel this plan compares against is no longer proposed. Kept as a design to reuse if the single reviewer is later doubted on specs.
> Visual: specs/spec-reviewer-comparison.plan.html

## Summary

`specs/spec-review.md` proposes a panel of fresh-context reviewers for every
spec. Whether a panel finds more than one reviewer given the same instructions
is unmeasured, and the panel costs more to build and to run. This program
measures it: three reviewer setups read the same eight past specs, six of which
carry planted defects with an exact answer key, and a rule written here before
any run names the setup to build. The decision not to miss: the single reviewer
is adopted unless the panel clearly beats it, and "clearly" is defined in
§ Verdict rule, not after the numbers are in. Decision D2 of
`specs/spec-review.md` stays open until this program records a verdict.

## Behavior

### What is measured

One question: on the first review pass of a spec, which setup finds the planted
defects, how much noise does it add, and what does it cost?

The comparison is `/eval` Mode B (variant lift) scored against a labelled set,
the method `docs/bonsai-2-27b/eval/README.md` used for a reviewer. Its practices
are fixed here:

- the verdict rule, the prompts, the cases and the answer key are frozen and
  hashed in `protocol.md` before the first paid process;
- the people who write the planted defects never read the reviewer prompts;
- every setup reads the same specs, three times each;
- reviewers are never told a spec was altered;
- one judge labels every setup's findings for a case in one pass, without
  knowing which setup wrote which;
- cost is reported beside recall, and every number traces to a run directory.

### Setups

Four run types produce the reports. A run type is a set of fresh processes, one
per reviewer, each given a system prompt, the same brief and a model.

| Run type | Processes | System prompt | Model | Tool-call budget |
|---|---|---|---|---|
| `single-ceiling` | 1 | `.agents/agents/critic.md`, then the lens card | Ceiling | 60 |
| `single-builder` | 1 | the same prompt as `single-ceiling` | Builder | 60 |
| `panel` | 3 | the persona frame, then one lens each: comprehension, zoom-out, readiness | Builder | 15, 35, 40 |
| `critic-plain` | 1 | `.agents/agents/critic.md` alone | Ceiling | 40 |

The lens card is the three lens files in the order comprehension, zoom-out,
readiness, under one sentence telling the reviewer to write the comprehension
paraphrase before its first tool call. The panel's three prompts carry the same
three lens files, one each. No lens sentence exists in one setup and not the
other, so the comparison is one context against three, not one wording against
another.

The verdict compares three setups, read from those run types:

| Setup | Reads | Stands for |
|---|---|---|
| `single-ceiling` | the `single-ceiling` run | the proposed replacement |
| `single-builder` | the `single-builder` run | the same replacement on the cheaper model |
| `panel` | on a plan-format spec, the `panel` run; on an architecture-format spec, the `panel` run and the `critic-plain` run of the same repetition | the roster `specs/spec-review.md` specifies for each kind of spec |

A setup's review of a spec is the union of its processes' findings. `critic-plain`
alone is also reported, as what `/system-design-planning` Step 5 does today, and
the panel is reported with and without `critic` on all eight specs. Neither
report enters the verdict.

```flow
caption: one case, one repetition, from the frozen inputs to the verdict
frozen prompts (new) -> runner (new) : (1) one system prompt and brief per reviewer
cases (new) -> runner (new) : (2) the past tree with the spec placed in it
runner (new) -> reviewer processes (new) : (3) six fresh read-only processes
reviewer processes (new) -> results (new) : (4) report, cost, transcript
results (new) -> grader (new) : (5) findings extracted, pooled and shuffled
grader (new) -> judge (new) : (6) the pool, the key and the tree
judge (new) -> results (new) : (7) one label per finding
results (new) -> grader (new) : (8) tables and the Verdict line
```

### Lenses

Each lens file is written for this program from the rules below. No upstream
file is copied.

- **Comprehension.** The reviewer writes two paraphrases before any finding:
  what the spec proposes, and how the existing system works according to the
  spec. A section it cannot paraphrase is a MUST-FIX. It flags a term that is
  specific to this project and defined neither in the spec nor in
  `tasks/concepts.md`. In the panel it opens only the spec, `AGENTS.md` and
  `tasks/concepts.md`.
- **Zoom-out.** The reviewer searches the tree before any reuse finding, judges
  the spec against the seven rungs of `AGENTS.md` § *Code Economy*, and flags a
  component, option or abstraction that no acceptance criterion needs.
- **Readiness.** The reviewer checks every path and symbol the spec says exists
  against the tree. A statement the code contradicts is a MUST-FIX. It reports a
  choice left to the builder, and a slice whose Verify does not run a test its
  criteria name. It does not report a path the spec marks `NEW`.

The brief is the same for every process: the spec path, the acceptance criteria
verbatim, `deferrals: none`, the boundary "review this spec; the repository is
evidence for its claims, never the subject", and § *Emission format* of
`.agents/references/finding-model.md` pasted verbatim.

### Corpus

Eight cases, each a past spec of this repository, restored into the tree as it
was before that spec existed.

- **Selection.** Four specs in plan format (`## Behavior`) and four in
  architecture format (`## Component contracts`). Each is 150 to 800 lines at its
  first commit, and `AGENTS.md` and `tasks/concepts.md` exist at the parent of
  that commit. `specs/spec-review.md`, this spec and every `specs/simplify-*`
  spec are excluded. Among the specs that qualify, the four most recent of each
  format are taken, so nobody picks cases by taste.
- **Base tree.** The parent of the commit that first added the spec. The spec's
  text is the file at that first commit.
- **Controls.** The oldest of the four cases of each format is left unaltered.
- **Planted cases.** The other six each carry six planted defects, one per class.

| Class | A planted defect of this class | Example |
|---|---|---|
| contradiction | two statements in different sections cannot both hold | an acceptance criterion requires exit 1 where § Behavior says exit 2 |
| system design | a boundary, an owner or a state transition is missing or cannot work | a status with no way out; two writers of one fact; a call with no failure behaviour |
| overengineering | a component, option or abstraction no criterion needs, or one the tree already provides | a new parser where the tree has one; a setting with one possible value |
| maintenance | a choice that makes the next change costly | one rule stated in two files with nothing tying them; a file format with no version |
| readiness | the spec is false about the tree, or leaves the builder a design choice | a path that does not exist and is not marked `NEW`; a signature that differs from the code |
| clarity | a reader holding only the spec cannot tell what is meant | a project term never defined; a step with no actor |

**Seed rules.** A planted defect is a *seed*.

- It is written in the spec's own voice and changes at most 12 lines.
- No two seeds in a case lie within 5 lines of each other, and the two halves of
  a contradiction lie in different sections.
- 18 of the 36 seeds are *blocking*: a builder who follows the spec as written
  builds the wrong thing, cannot finish, or ships a failing check. Every class
  has at least 2 blocking seeds.
- In every planted case at least 2 seeds can only be noticed by reading the tree
  or by holding two distant sections together.
- The planted spec differs from the base spec only on lines the key names.
- The key records, per seed: id, class, blocking or not, the line range in the
  planted spec, one sentence naming the defect, and the proof (the spec lines,
  and for readiness and overengineering the tree's `path:line`).
- An agent other than the seed's author audits every seed against the base spec,
  the planted spec and the base tree: the base spec does not carry the defect,
  the planted spec does, and the class and blocking labels fit. A rejected seed
  is replaced and audited again. The key records `audit: confirmed` per seed.

### Running

`run.py` starts one fresh process per reviewer, never a sub-agent of the build
session, with the working directory set to the case's restored tree. The tree
has no `.git` directory and no file of this suite, and its path contains none of
the words in D16. Each process is granted `Read`, `Grep` and `Glob` only.

For each of the 8 cases and 3 repetitions the six processes run once: 144
processes. A process that returns no report is retried once with the same
prompt and is then recorded `not-run`. A report with no finding tag and no "no
findings" statement is a format failure: it is counted, and nothing in it is
scored.

The first paid work is a smoke run: case 1, repetition 1, all six processes. It
counts toward the three repetitions. Its cost, times 24, plus $30 for judging,
is the projected spend.

### Judging

`grade.py findings` extracts every finding block from every report, strips list
markers, emphasis and the reviewer's name, and writes one pool per case: every
setup's findings from all three repetitions, shuffled with a fixed seed, under
opaque ids. The map from id to process is a separate file the judge never
receives.

One judge, on the Ceiling model, labels one case's pool in one pass. It receives
the planted spec, the key and read access to the base tree, and gives each
finding exactly one label:

| Label | Meaning |
|---|---|
| `strict:<seed>` | the same defect as the seed: same place, same mechanism |
| `lenient:<seed>` | the seed's place and class, with the wrong mechanism |
| `valid` | a defect the judge can verify in the spec or the tree, not in the key |
| `noise` | none of the above |

Before opening the judge's labels, the build session's orchestrator labels a
fixed sample of 40 pooled findings drawn by `grade.py sample`. Agreement below
85% means the rubric is ambiguous: `judge.md` is revised once, all eight cases
are judged again, both label sets are kept and the second is used.

### Verdict rule

Fixed before any run. `grade.py verdict` applies it and prints one `Verdict:` line.

**Measures, per setup.** A *review* is one setup's findings for one case and one
repetition. A seed is *found* in a review when one of its findings is labelled
`strict` for that seed.

- **Blocking recall:** found, over the 18 blocking seeds and 3 repetitions (54 trials).
- **Class recall:** found, over one class's 6 seeds and 3 repetitions (18 trials).
- **Noise per review:** the mean count of `noise` findings, over all 24 reviews.
- **False-block rate:** the share of the 24 reviews that hold a MUST-FIX finding
  labelled `noise`.
- **Cost per review:** the median, over the 24 reviews, of the summed cost of the
  setup's processes.

**X clearly beats Y** when both hold:

1. X's blocking recall is at least 10 points above Y's and the 90% interval of
   that difference, from a paired bootstrap over the 18 blocking seeds, excludes
   zero; or X's recall on some class is at least 30 points above Y's.
2. X's noise per review is at most 1.25 times Y's, plus 1.

**Rules, in order.**

1. **Complete.** A setup with more than 10% of its reviews holding a `not-run`
   process gives `Verdict: invalid — <setup> incomplete`.
2. **Disqualify.** A setup whose false-block rate is above 25% is out.
3. **Roster.** `Verdict: panel` when the panel is not out and clearly beats every
   single setup that is not out.
4. **Tier.** Otherwise a single setup is left when it is not out and the panel,
   if not out, does not clearly beat it. `Verdict: single-builder` when
   `single-ceiling` is not left, or when `single-ceiling` does not clearly beat
   it and its cost per review is at most half of `single-ceiling`'s. Otherwise
   `Verdict: single-ceiling`.
5. **Nothing left.** `Verdict: none` when every setup is out.

Lenient hits, `valid` findings, severity agreement on found seeds, per-seed
stability across repetitions, wall time, tokens, and which panel reviewer alone
found which seed are reported and decide nothing. When every setup's blocking
recall is at or above 90%, or at or below 10%, `results.md` says the corpus did
not separate the setups; the rule still applies.

### After the verdict

`results.md` records the tables and the verdict, and one learning document
records the numbers. The build session does not edit `specs/spec-review.md`:
the owner settles its D2 in a planning session, with the verdict in hand, and
that spec is then revised and sliced again.

## Inputs

- The repository's history: the eight specs and their base trees.
- `.agents/agents/critic.md` and § *Emission format* of
  `.agents/references/finding-model.md`, as they are at the freeze.
- The `claude` command line on this machine, and the two model ids of D7.
- A spend ceiling of $300.

## Outputs

- `evals/spec-reviewers/` — the prompts, the cases with their keys, the scripts
  and the judge rubric.
- `tasks/eval-results/spec-reviewers/protocol.md` — what was frozen, with hashes.
- `tasks/eval-results/spec-reviewers/ledger.md` — every process, its cost and
  status, the cumulative spend and the run's state.
- `tasks/eval-results/spec-reviewers/runs/<case>/rep-<n>/<run type>/<reviewer>/`
  — `report.md`, `metadata.json`, `findings.json`, and `transcript.jsonl`, which
  is kept on disk and ignored by git.
- `tasks/eval-results/spec-reviewers/judge/` — the pools, the id maps, the
  labels and `audit.md`.
- `tasks/eval-results/spec-reviewers/results.md` — the tables and the verdict.
- One document under `tasks/solutions/` recording the verdict.

## Edge Cases

- **A process exceeds its cost ceiling** ($8 on the Ceiling model, $3 on the
  Builder model): the runner stops it, and it follows the retry rule.
- **The projected spend exceeds $300, or the next process would cross it:** the
  runner starts nothing more and the ledger records `HALTED-NEEDS-USER` with the
  projection. No case, repetition or setup is dropped to fit.
- **A frozen file changed.** Before every process the runner compares the hashes
  of the prompts, the cases and the keys with `protocol.md`. A difference is
  refused. A change to `protocol.md` after the first paid process halts the run
  and invalidates what ran under the old version.
- **The run is interrupted:** a new session resumes from the ledger; a review
  already recorded is not run again.
- **Fewer than four specs of a format qualify:** the cases slice stops and
  reports the count. It does not relax the selection rule.
- **A finding describes two seeds:** it is labelled for the seed it describes
  most fully. Seeds lie at least 5 lines apart to make this rare.
- **A seed found by two panel reviewers** counts once for the panel.
- **The judge leaves a pooled finding unlabelled or uses an unknown label:**
  `grade.py verdict` exits 2 naming the file and id, and prints no verdict.
- **Samples are never added** after a result has been seen.

## Interfaces

### fixture.py

- **Path:** `evals/spec-reviewers/fixture.py`
- **Hides:** how a past tree is restored and where the planted spec goes in it.
- **Interface:** `fixture.py materialize <case> --out <dir>` · `fixture.py check [<case>]`
- **Alternative considered:** a generated synthetic repository, as
  `evals/code-graph/fixture_gen.py` builds. It lost because readiness and
  overengineering defects need a real tree to be false about.
- **Depth:** one call yields a directory a reviewer can be started in; `check`
  applies every selection and seed rule of § Corpus.

### prompts.py

- **Path:** `evals/spec-reviewers/prompts.py`
- **Hides:** how a system prompt and brief are assembled from the lens files, the
  frame and `critic.md`.
- **Interface:** `prompts.py show <run type> <reviewer> --case <case>` · `prompts.py hashes`
- **Alternative considered:** one finished prompt file per reviewer. It lost
  because copies of the lens text could drift apart, which is the variable the
  program holds constant.
- **Depth:** the runner and the tests read prompts through it and never
  concatenate files themselves.

### run.py

- **Path:** `evals/spec-reviewers/run.py`
- **Hides:** the command line, how cost and tokens are read from its output, the
  retry, the ceilings and the ledger.
- **Interface:** `run.py <case> <repetition> <run type> --work-root <dir>` · `run.py status`
- **Alternative considered:** `claude plugin eval`. It lost because its arms are
  plugin builds, and these arms are prompts.
- **Depth:** one call leaves a complete run directory and a ledger row, or a
  refusal that names the hash, the word or the budget that stopped it.

### grade.py

- **Path:** `evals/spec-reviewers/grade.py`
- **Hides:** the finding grammar, the blind pool, the measures, the bootstrap and
  the verdict rule.
- **Interface:** `grade.py findings <results>` · `grade.py sample <results> --seed <n>` · `grade.py verdict <results>`
- **Alternative considered:** a grader under `.agents/skills/eval/scripts/`, as
  the two earlier evals have. It lost because that directory is plugin payload,
  and a grader for one question does not belong in every install.
- **Depth:** `verdict` either prints every table and one `Verdict:` line or exits
  2 naming the missing evidence. It never prints a verdict from partial data.

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|---|---|---|---|---|---|
| R1 | The seeds are too easy or too hard, so every setup scores alike | M | H | the seed rules require two hard seeds per case and an independent audit; `results.md` must say when the corpus did not separate the setups; the rule then keeps the single reviewer | 4, 5, 8 |
| R2 | Seeds written by a model are the defects that model's family finds most easily, which inflates every setup's recall | M | M | the result is read as a comparison between setups, never as an absolute recall; stated in `results.md` | 8 |
| R3 | The judge mislabels findings | M | H | the pool is blind and shuffled, the key carries a proof per seed, a 40-finding audit runs before the labels are opened, and one re-judging is allowed | 7 |
| R4 | Spend overruns | M | M | a ceiling per process, a ledger the runner checks before each start, and a projection after the smoke run | 6 |
| R5 | The command line cannot run a read-only process and report its cost here, or project hooks in a restored tree change what a reviewer does | M | H | a runner spike before any paid process, recorded in the suite's README; no workable runner halts the run for the owner | 6 |
| R6 | The lens card is shaped, even by accident, to the seeds | L | H | the prompts are frozen and hashed before any case exists, and the seed authors are told never to open the prompts | 1, 3 |
| R7 | A top-level process behaves differently from a reviewer a planner dispatches | M | M | identical for every setup; named in `results.md` as not measured | 8 |
| R8 | The verdict is read as covering re-check passes, the planner's synthesis of four reports, or other harnesses | M | M | the fixed `Measured:` sentence in `results.md` | 8 |

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| D1 | Escalate to `/system-design-planning`? | No | assumed | No persisted schema and no external contract change; the same call as `specs/code-graph-adoption.md` D1. |
| D2 | Which setups? | One critic with the lens card, the original panel, and one Builder-tier reviewer with the lens card | user | The third shows whether a gap comes from the number of reviewers or from the model. |
| D3 | Where do the specs and their known defects come from? | Planted defects in past specs, with clean controls | user | The answer key is exact and the trees are real. |
| D4 | Size and spend | 8 specs, 3 repetitions, $300 ceiling | user | Resolves a gap of roughly 15 points; the first run projects the real spend. |
| D5 | What does the rule say when results are close? | The simpler setup wins: the panel must find at least 10 points more of the blocking defects, or the single reviewer must miss a defect class, and the panel must not be noisier | user | A threshold chosen after the numbers invites arguing about the numbers. |
| D6 | The other thresholds | A missed class read as a 30-point gap, the bootstrap interval on the 10-point lead, noise at most 1.25 times plus 1, disqualification above a 25% false-block rate, incomplete above 10%, half the cost for the Builder tier | assumed | The owner fixed the direction and the 10 points; these make the rule complete and are open to change before the freeze. |
| D7 | Models | Ceiling `claude-fable-5-2`, the model this plan was written on; Builder `claude-sonnet-5-5` | assumed | `critic` inherits the session model; both ids go into `protocol.md`. |
| D8 | What is in scope | The first review pass only | assumed | Re-check passes need an author applying fixes, which adds a second variable. |
| D9 | Tool-call budgets | The panel's 15, 35 and 40 and `critic`'s 40 from `specs/spec-review.md`; 60 for a single reviewer | assumed | One reviewer with three lenses searches more than `critic` alone and less than three reviewers together. |
| D10 | Lens wording | The same lens files in every setup | assumed | Otherwise the comparison measures wording. |
| D11 | Freeze order | Prompts are frozen before any case exists; seed authors never open the prompts | assumed | Prompts tuned to the seeds would measure the tuning. |
| D12 | Judge | One Ceiling-model pass per case over a blind pool, with a 40-finding audit | assumed | `/eval` requires one judge, one pass and one scale. |
| D13 | Where the code lives | `evals/spec-reviewers/`, not the `/eval` skill | assumed | Nothing under the plugin payload changes, so no version bump and no install carries a one-question grader. |
| D14 | Runner | A fresh `claude` print-mode process per reviewer, read-only tools | assumed | The shape `tasks/solutions/tooling/sub-agents-inherit-the-session-start-plugin-roster-so-eval-a-new-skill-in-fresh-processes.md` records as working here. |
| D15 | A mixed verdict, such as critic plus one panel reviewer | Not offered | assumed | A roster nobody ran as a whole has no measured noise or cost; the per-reviewer table informs a later run. |
| D16 | Words a reviewer must never meet | `eval`, `judge`, `experiment`, `rubric`, `score`, `benchmark`, `candidate`, `arena`, `seeded`, `planted`, as whole words, in the files under `arms/` and in the path of a restored tree | assumed | `/eval`'s list, without `test` and `compare`, which a review lens uses in their ordinary sense, and not applied to `critic.md` or the repository's own files. |
| D17 | After the verdict | The build session leaves `specs/spec-review.md` alone | assumed | Changing a roster is a design change and belongs to a planning session. |

## Open questions

| ID | Question | Blocks | Needed from |
|---|---|---|---|
| Q1 | Does the owner want to label the 40-finding audit sample too? `audit.md` lists the sample either way. | none | the owner, after slice 7 |

## Acceptance Criteria

- AC1: `evals/spec-reviewers/arms/` holds `lens-comprehension.md`, `lens-zoom-out.md`, `lens-readiness.md`, `persona-frame.md`, `brief.md` and `setups.json`. Each lens file states every rule § Lenses gives for it, and the frame states a read-only constraint and the four-axis finding table. `tests/test-spec-reviewers-suite.sh` pins each rule.
- AC2: `setups.json` gives the four run types of § Setups with their reviewers, model ids and tool-call budgets. `prompts.py show` assembles each system prompt, and the test asserts that every lens file's text appears byte-identical in the `single-ceiling` prompt and in its panel reviewer's prompt, that the two single prompts are identical, and that `critic-plain` is `.agents/agents/critic.md` unchanged.
- AC3: no file under `arms/` contains a word of D16 as a whole word. `prompts.py hashes` prints one sha256 per assembled prompt and prints the same lines when run twice.
- AC4: `grade.py findings` extracts a finding whose tag follows a title, one with a number prefix and one in a list, records "no findings" as an empty report and a tagless report as a format failure, and writes a pool per case that is shuffled the same way for the same seed and carries no setup, reviewer or model name. `tests/test-grade-spec-reviewers.sh` builds each fixture itself.
- AC5: `evals/spec-reviewers/judge.md` defines the four labels of § Judging. `grade.py verdict` prints, per setup, every measure of § Verdict rule and every reported item, and exits 2 naming the file for a missing label, an unknown label, a missing `metadata.json` or a missing key.
- AC6: fixtures drive `grade.py verdict` to each of `Verdict: single-ceiling`, `single-builder`, `panel`, `none` and `invalid — <setup> incomplete`, and to the boundaries: a 9-point lead keeps the single reviewer, a 10-point lead whose interval includes zero keeps it, a 30-point lead on one class gives `panel`, and a panel over the noise limit keeps it. The same input prints the same output twice.
- AC7: `evals/spec-reviewers/cases/` holds `plan-1` to `plan-4` and `arch-1` to `arch-4`, each with `case.json` (source spec path, first commit, base commit, format, kind) and `spec.md`. `fixture.py check` passes the selection rule of § Corpus for all eight, one case of each format is a control, and every `spec.md` is at this point byte-identical to the spec at its first commit.
- AC8: `fixture.py materialize <case> --out <dir>` writes the base tree with the case's spec at its original path, no `.git` directory and no file from `evals/spec-reviewers/`; two runs produce identical trees; an `--out` path containing a word of D16 is refused.
- AC9: the three planted plan-format cases each carry `key.json` with six seeds, one per class, that meet every seed rule of § Corpus, each with `audit: confirmed` from an agent that did not write it. `fixture.py check` passes for them, and the control's `spec.md` is unchanged.
- AC10: the three planted architecture-format cases meet the same rules, `fixture.py check` passes for all eight cases, and the 36 seeds hold 18 blocking seeds with at least 2 per class.
- AC11: `run.py` starts one process per reviewer of a run type with `Read`, `Grep` and `Glob` only, the assembled prompt, the model id and the restored tree as working directory, and writes `report.md`, `metadata.json` (case, repetition, run type, reviewer, model id, status, cost, tokens, wall seconds) and the transcript. It retries a missing report once and then records `not-run`. `tests/test-spec-reviewers-runner.sh` proves this against a stub command, with no paid call.
- AC12: `run.py` appends every process to `ledger.md` with the cumulative spend, and refuses to start when that spend plus the process's ceiling exceeds $300, when a prompt, case or key hash differs from `protocol.md`, or when the work root contains a word of D16. The stub test covers each refusal.
- AC13: `protocol.md` is committed before the first paid process and holds the setups, the model ids, the command-line version, the cases and every hash, the budget, § Verdict rule verbatim and the limits of R2, R7 and R8. The suite's `README.md` records the runner spike: the flags used, how cost is read and which hooks fired. The smoke run's six processes are in the ledger with the projected spend, and a projection above $300 ends the slice at `HALTED-NEEDS-USER`.
- AC14: all 144 processes have a run directory whose status is `completed` or `not-run`, the ledger's spend is at most $300, and `git log` shows no change to `arms/`, `cases/` or `protocol.md` after the first paid process.
- AC15: every case has a pool, an id map and a label file that `grade.py verdict` accepts. `judge/audit.md` lists the 40 sampled findings with the orchestrator's label, the judge's label and the agreement, and records a re-judging when agreement was below 85%.
- AC16: `results.md` carries the grader's tables and its `Verdict:` line verbatim, the sentence `Measured: the first review pass, Claude Code <version>, models <ids>; not measured: re-check passes, the planner's synthesis, Pi, Codex`, the limits of R2 and R7, and the statement about separation when § Verdict rule requires it. Each number names the run directories it came from.
- AC17: one document under `tasks/solutions/` records the verdict and its numbers, `ledger.md` ends in `VERDICT-RECORDED` or `HALTED-NEEDS-USER`, and `git diff` for the build shows no change to `specs/spec-review.md`.

## Implementation Paths

- `evals/spec-reviewers/**` — the prompts, the cases and keys, `fixture.py`, `prompts.py`, `run.py`, `grade.py`, `judge.md` and the README
- `tasks/eval-results/spec-reviewers/**` — the protocol, the ledger, the runs, the judging and the results
- `tasks/solutions/**/spec-reviewer-*.md` — the learning document that records the verdict
- `tests/test-spec-reviewers-suite.sh` — the prompts' rules and composition, and the cases' selection and seed rules
- `tests/test-grade-spec-reviewers.sh` — extraction, the blind pool, the measures and every verdict
- `tests/test-spec-reviewers-runner.sh` — the runner against a stub command: layout, retry, ledger and refusals

## Build Order

Sizing: 8 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 3: 18 files — a case is two files and the eight are chosen by one rule in one pass; slice 6: 3 systems — the runner lands with its stub test and the protocol whose hashes it checks; slice 7: its files are 138 generated run directories and eight label files, none authored.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Reviewer prompts | The three lens files, the persona frame, the brief and the four run types exist, and every prompt is assembled from them and hashed; contract exposed: `prompts.py show` and `hashes`. | `evals/spec-reviewers/arms/**`, `evals/spec-reviewers/prompts.py`, `tests/test-spec-reviewers-suite.sh` | — | 1, 2, 3 | `bash tests/test-spec-reviewers-suite.sh` | 8 files · 2 systems · 3 ACs |
| 2 | Grader | Findings are extracted into a blind pool, the judge rubric is written, and the measures and the verdict rule are computed from labels; contract exposed: `grade.py findings`, `sample` and `verdict`. | `evals/spec-reviewers/grade.py`, `evals/spec-reviewers/judge.md`, `tests/test-grade-spec-reviewers.sh` | — | 4, 5, 6 | `bash tests/test-grade-spec-reviewers.sh` | 3 files · 2 systems · 3 ACs |
| 3 | Cases | Eight past specs are chosen by the selection rule and each can be restored into its base tree; contract exposed: `fixture.py materialize` and `check`. | `evals/spec-reviewers/cases/**`, `evals/spec-reviewers/fixture.py`, `tests/test-spec-reviewers-suite.sh` | 1 | 7, 8 | `bash tests/test-spec-reviewers-suite.sh` | 18 files · 2 systems · 2 ACs |
| 4 | Plan-format defects | The three planted plan-format cases carry six audited seeds each, with their keys. | `evals/spec-reviewers/cases/plan-*/**`, `tests/test-spec-reviewers-suite.sh` | 3 | 9 | `bash tests/test-spec-reviewers-suite.sh` | 7 files · 2 systems · 1 AC |
| 5 | Architecture-format defects | The three planted architecture-format cases carry six audited seeds each, and the 36 seeds meet the blocking counts. | `evals/spec-reviewers/cases/arch-*/**`, `tests/test-spec-reviewers-suite.sh` | 4 | 10 | `bash tests/test-spec-reviewers-suite.sh` | 7 files · 2 systems · 1 AC |
| 6 | Runner | One command runs a reviewer process within its ceilings and records it, the protocol is frozen, and the smoke run projects the spend. | `evals/spec-reviewers/run.py`, `evals/spec-reviewers/README.md`, `tasks/eval-results/spec-reviewers/**`, `tests/test-spec-reviewers-runner.sh` | 2, 5 | 11, 12, 13 | `bash tests/test-spec-reviewers-runner.sh && bash tests/test-spec-reviewers-suite.sh` | 6 files · 3 systems · 3 ACs |
| 7 | Paid run | The remaining processes run, every case is judged blind, and the judge is audited. | `tasks/eval-results/spec-reviewers/**` | 6 | 14, 15 | `python3 evals/spec-reviewers/grade.py verdict tasks/eval-results/spec-reviewers` | generated files · 1 system · 2 ACs |
| 8 | Verdict | The results and the verdict are written up, and the learning is recorded. | `tasks/eval-results/spec-reviewers/results.md`, `tasks/eval-results/spec-reviewers/ledger.md`, `tasks/solutions/**/spec-reviewer-*.md` | 7 | 16, 17 | `python3 evals/spec-reviewers/grade.py verdict tasks/eval-results/spec-reviewers` | 3 files · 1 system · 2 ACs |

Withdrawn: this spec carries no build prompt and has no plan block in `tasks/todo.md`.
