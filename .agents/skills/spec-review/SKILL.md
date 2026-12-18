---
name: spec-review
description: Review a spec with one reviewer that never saw the planning conversation, answer every finding, and turn what still blocks into open decisions. Use after a spec is written and sliced, or on any spec by path.
argument-hint: "<spec path>"
disable-model-invocation: false
harness: universal
---

# /spec-review — one fresh-context review of a spec before it is built

```text
/spec-review specs/<feature>.md
```

## Overview

A `/build` session starts fresh and reads only the spec, so the spec is read once
more before it is built by a reader who has never seen the planning
conversation: a **goldfish**. The goldfish is a general agent at Ceiling tier, dispatched
once in a fresh context with four lens files from this skill as its brief — comprehension,
zoom-out, readiness and design. The author answers every finding it reports, and
`scripts/spec_review.py` records the answers and the report in a sidecar beside
the spec.

There is one pass and no re-check: an applied fix is taken on the author's word.
What reaches the readiness gate is a MUST-FIX the author did not apply, a finding
the author puts to the user, or a review that did not run — each as an `open`
§ Decisions row, which `/slice` reads as `not ready: <ids>`.

**When it runs.** One review costs a Ceiling-tier dispatch, so the planners —
`/plan` Step 3.5 and `/system-design-planning` Step 5 — call this skill only
when `slice.py review-trigger` prints `review: required`
(specs/spec-review-trigger.md); otherwise the spec carries a
`> Review: skipped — <reason>` line. A user may run it on any spec at any time:
`record` writes its `> Review: run <n>` line over a skipped one.

**Input:** one argument, the path to a spec that has a § Decisions table. Callers
pass no lens list and no pass count.

## Order

Run these steps in this order, and nothing before step 1:

1. **Begin.** `python3 <this skill>/scripts/spec_review.py begin <spec>`. It prints `run: <n>`,
   `review-nonce: <value>` and `builder-canary: <value>`. A refusal —
   `spec-review refused: <path> not found` or `spec-review refused: <path> has no § Decisions table` — is relayed as
   printed, and the skill stops: nothing is written, and a planner that receives it prints no build prompt.
2. **Resolve the output format.** Item 7 is read, not remembered. Read
   `<this skill>/../../references/finding-model.md`, the copy installed with this skill, so the skill body and the
   reference come from one release on every harness, and paste its § *Emission format* into the prompt verbatim. A
   project's vendored references directory is never read. When the file is missing, print
   `review dispatch refused: finding-model.md not found beside this skill — reinstall jplugin`,
   dispatch nothing, and record the review as `not run` with the reason
   `finding-model.md not found beside this skill — reinstall jplugin` (§ *A review that did not run*). Never dispatch
   a reviewer with no output format.
3. **Dispatch the goldfish** once (§ *The reviewer prompt*).
4. **Check the report.** Save the reviewer's final message to a file outside the worktree (the session's scratch
   directory), write the outcome file there (§ *The outcome file*) with no `answers` yet, and run
   `spec_review.py findings <spec> --outcome <json>`. On exit 2, or when the dispatch returned no report, dispatch
   once more with the same prompt and check again. A second failure is a review that did not run.
5. **Compare the paraphrases.** Read the report's **What this proposes** and **How the existing system works, per
   this spec** against what the spec is meant to say. Where the reviewer misread the spec, edit the spec so the
   next reader cannot misread it the same way. Print `Paraphrase: matches`, or
   `Paraphrase: differed — <what was made clearer>`.
6. **Remove the earlier rows.** Delete every § Decisions row whose ID begins `RV` and whose status is `open` and
   that an earlier run wrote. Do this only now, once this run has a verified report or is known not to have run —
   never before the dispatch. A row a person changed to `settled` is the person's decision: never rewrite or
   remove it.
7. **Answer every finding** (§ *Answering a finding*), editing the spec for each applied finding and writing an
   `RV<run>-<n>` row for each `open` answer.
8. **Record.** Add the `answers` to the outcome file and run `spec_review.py record <spec> --outcome <json>`.
   Relay what it prints; a refusal is relayed as printed and the planner prints no build prompt.

### Closing lines

```text
✓ Review record written: <abs path>
Review: <summary>
open: <ids>                                  (only when a row of this run is open)
Paraphrase: matches | Paraphrase: differed — <what was made clearer>
re-run /slice <spec>                         (only when the spec carries § Build Order)
```

The first three lines are `record`'s own; this skill adds the last two. A spec
that carries § Build Order is sliced again so the readiness gate sees the rows
this review left.

## The reviewer prompt

Dispatch a general agent in a **fresh context, never a fork**: a fork inherits the planning conversation, which is
exactly the prior this review exists to keep out. It runs at Ceiling tier with a **planner floor**: pass no model
unless the session model is below planner tier, and then pass the planner tier's alias for the harness. The agent
each harness dispatches for that tier is `<this skill>/../../references/model-routing.md` § *Agents*. This skill
names tiers only. Its brief is this skill's four lens files and the output contract below, both carried by the
prompt; the reviewer reports and edits no file.

The prompt is built under `<this skill>/../../references/review-dispatch-contract.md` and carries, in this order:

- `review-nonce: <value>`, and the instruction to echo it as the output's first line;
- the seven items in their spec form:
  1. the spec path — the spec is the diff under review;
  2. the spec path and its acceptance criteria verbatim. Item 2 is never `no spec — …` here: the spec under review
     is the spec;
  3. `tasks: none — spec review, nothing built`;
  4. `[AMBIGUITY]: none`;
  5. `deferrals: none`;
  6. the boundary, verbatim: "review this spec; the repository is evidence for its claims, never the subject;
     never open `specs/*.review.md`, `tasks/checkpoint.md` or `tasks/history.md`, which hold earlier findings and
     the author's account of the session; an `open` § Decisions row whose ID begins `RV` and the `> Review:` line
     are this review's bookkeeping, not part of the design; a `settled` row whose ID begins `RV` is a decision like
     any other". For a spec outside `specs/`, add its record's path — the spec's path with `.md` replaced by
     `.review.md` — to the files the boundary names;
  7. § *Emission format* of `finding-model.md`, pasted verbatim (step 2);
- the jplugin root, the absolute path two levels above this skill's directory, and the four lens files to read, in
  this order, each by its absolute path under it: `<jplugin root>/skills/spec-review/references/lens-comprehension.md`,
  `lens-zoom-out.md`, `lens-readiness.md`, `lens-design.md`. They are the reviewer's whole brief, and they come from
  the install, not from the project (`<this skill>/../../references/review-dispatch-contract.md`);
- the reading order: the comprehension lens runs first, and until its two paraphrases are written the reviewer
  opens nothing beyond the spec, `AGENTS.md` and `tasks/concepts.md`. The other three lenses read every file a
  spec link or `path:line` names, the plan file `tasks/plans/<feature>.md` when the spec carries § Build Order, and the
  tree;
- the output contract below, stated last;
- the escape hatch of `<this skill>/../../references/subagent-resilience.md` Rule 1, with no number of tool calls:
  when you have gone as far as you usefully can, stop exploring and write the output with what you have, listing
  what you could not verify under `## Not verified`; then return it as your next action.

**Never carried:** conversation text, an interview answer the spec does not state, the review record, the builder
canary, and the author's account of why the design is right. Share intent, withhold conclusions.

### The output contract

```text
review-nonce: <value>
What this proposes: <two to five sentences>
How the existing system works, per this spec: <two to five sentences>
comprehension: none
zoom-out: 1 finding
readiness: 2 findings
design: none

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/<feature>.md:<line> — ... (lens: readiness)
  evidence: ...
  failure: ...
```

- The two paraphrase lines come before the lens lines.
- One line per lens, each on its own line, even when it reports `none`, all before the first finding.
- Every finding is numbered, anchored to a spec line, and ends with the one lens that found it, `(lens: <name>)`.
- Each lens line's count equals the findings tagged with that lens.
- `evidence:` quotes the spec line, and for readiness and zoom-out the repository line that contradicts or already
  provides it; `failure:` names what a builder does wrong because of it.

## The outcome file

Written outside the worktree, beside the saved report. Record the harness's dispatch id and the path of the
reviewer's own transcript (on Claude Code, `~/.claude/projects/<project>/<session>/subagents/agent-<id>.jsonl`).
The saved report is the reviewer's final message verbatim, taken from that transcript rather than retyped: a
reviewer that hands its report back through a tool call carries it in that call's `message` input.

```json
{"review": {"dispatch": "dispatched",
            "passes": [{"agent": "general-purpose", "dispatch_id": "…", "transcript": "<path>", "output": "<path>"}]},
 "answers": [{"finding": 1, "answer": "applied"},
             {"finding": 2, "answer": "declined", "basis": "<reason>"},
             {"finding": 3, "answer": "open"}]}

{"not_run": "<reason>"}
```

`findings` ignores `answers`; `record` needs one answer per finding.

## Answering a finding

Every finding gets exactly one of three answers, and all three are final:

- **`applied`** — the author edits the spec to fix it. The author may apply any finding it accepts, whatever class
  or owner the reviewer gave it: as the spec's author it owns the text. The record shows every applied finding with
  its four axes, so the human reviewing the page next sees each one.
- **`declined`** — a SHOULD-FIX or NITPICK the author does not fix, only with a reason in `basis`. A MUST-FIX is
  never declined.
- **`open`** — a MUST-FIX the author does not apply, or any finding the author puts to the user. The author writes
  an `RV<run>-<n>` row in § Decisions (§ *Gate rows*), and the user settles it the way any decision is settled.

**A settled decision is not overridden.** A finding whose fix would change what a `settled` § Decisions row decides
is never applied: a MUST-FIX is answered `open`, and a lesser finding is declined naming the row, or put to the
user as `open`.

This skill dispatches no second reviewer and no tie-break, and never reviews inline: a finding the author thinks is
wrong is a MUST-FIX left `open` for the user, or a lesser finding declined with its reason.

### A review that did not run

The review did not run when there is no report or a broken contract after one retry, when the session cannot
dispatch a sub-agent, or when `finding-model.md` is missing beside this skill. Each is recorded through
`record` with the outcome `{"not_run": "<reason>"}` after writing an `RV<run>` row. A review with no verified report
is never recorded as zero findings.

A `not run` review never satisfies the gate: where a review is required, `slice.py readiness` prints
`not ready: RV<run>, review missing` until `/spec-review` runs again and its `record` replaces the line. Option B of
the `RV<run>` row is the owner's waiver, and only the owner gives it. Settle the row on B (its chosen cell reads `B`
or `B) build without a review`), then run `spec_review.py waive <spec> --words "<the owner's words>"` with the words
the owner typed in chat. `waive` refuses unless the line is `not run`, the row is settled on B and the words are
given; it rewrites the line as `waived — <words> · not run — …`. A waiver lets an attended build go ahead and never
an unattended one, and no unattended run settles the row on B or calls `waive`.

### Gate rows

Write each row in the table's own shape, with no `|` in any cell you fill. In an architecture-format table the ID
goes in the `ID` or `#` cell and the title in the `Decision` or `Question` cell. A `/plan`-format table has no
Options column: there the title goes in the `Question` cell and the options in the `Decision` cell. `open` goes in
the `Status` cell or, in a table with no Status column, the `Source` cell.

| ID | Title | Options |
|----|-------|---------|
| `RV<run>-<n>` | one sentence saying what finding `<n>` asks the spec to change | A) change the spec as the finding asks, B) keep the spec as written, with the author's reason when it has one |
| `RV<run>` | Spec review run `<run>` did not run: `<reason>` | A) run `/spec-review` again, B) build without a review |

`spec_review.py` never writes § Decisions; `record` refuses while an `open` answer or a review that did not run has
no `open` row, and while an `open` row of an earlier run is still there.

## The script

`scripts/spec_review.py` keeps the run's bookkeeping, so this skill never decides
whether a review counts or which answer is legal:

```bash
python3 <this skill>/scripts/spec_review.py begin    <spec>
python3 <this skill>/scripts/spec_review.py findings <spec> --outcome <json>
python3 <this skill>/scripts/spec_review.py record   <spec> --outcome <json>
python3 <this skill>/scripts/spec_review.py waive    <spec> --words "<the owner's words>"
```

- **`begin`** prints `run: <n>`, `review-nonce: <32 hex>` and `builder-canary: <32 hex>`, and stores all three under
  the git common directory of the working directory, keyed by branch and spec path. It writes nothing in the
  worktree. The run number is one above the higher of the record's `> Run:` number and the highest run named by an
  `RV` ID in § Decisions.
- **`findings`** reads only. It checks the outcome's one pass — the dispatch evidence and the output contract,
  through `<this skill>/../quality-gate/scripts/review_evidence.py` with this skill's four lenses — and prints one
  `<n> <severity> <confidence> <autofix_class> <owner> <lens>` line per finding, or exits 2 naming what does not
  hold.
- **`record`** checks the same, then every answer against § Decisions, and writes nothing unless all of it holds.
  Then it writes the record beside the spec, then the spec's `> Review:` line, and prints its closing lines. The
  same outcome writes the same bytes.
- **`waive`** writes the owner's waiver of a review that did not run (§ *A review that did not run*), on the
  spec's line and the record's `> Run:` line.

## Review record

`specs/<feature>.review.md` holds the latest run only; earlier runs are in git history.

```text
# Review record: specs/<feature>.md
> Run: <n> · general-purpose · dispatch <id> · spec <hash>

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | zoom-out | SHOULD-FIX | 75 | advisory | agent | declined | <reason> |
| 3 | design | MUST-FIX | 100 | manual | human | open | RV<n>-3 |

## Report

~~~
<the reviewer's final message, verbatim, paraphrases included>
~~~
```

A review that did not run writes `> Run: <n> · not run — <reason> · spec <hash>` and neither section; `waive`
appends `· waived — <words>`. The Lens, Severity, Confidence, Class and Owner cells are read from the report, never
from the outcome: the author answers a finding and never re-grades it. The spec's `> Review:` line is the last line
of the blockquote under its title:

```text
> Review: run <n> · <k> findings — <a> applied, <d> declined, <o> open · spec <hash> · <feature>.review.md
> Review: run <n> · not run — <reason> · spec <hash> · <feature>.review.md
> Review: run <n> · waived — <words> · not run — <reason> · spec <hash> · <feature>.review.md
```

`spec <hash>` is the review hash of the spec as `record` reads it, after the author's answers: the first 12
characters of `plan_model.spec_sha256` over the spec without this line, the whole § Build Order and the `RV` rows,
so the `/slice` re-run and a settled `RV` row never make the review stale (`plan_model.review_sha256`). When the
spec changes afterwards the line stays, read as a review of an earlier version: `slice.py review-trigger` and the
plan page name both hashes, an attended run goes on, and an unattended run refuses it as `review stale`.

A second run is a full fresh review of the spec as it now stands. Its record replaces the earlier one; `RV` rows a
person settled stay.

## Provenance

This skill adapts the document-review protocol of
[google/elephant-goldfish-model](https://github.com/google/elephant-goldfish-model) (Apache-2.0), pinned at revision
`70406c4d22cc7ea8299637c2c5b44625c48b3f08` in `.github/upstreams.json`; the notice is in `THIRD_PARTY_NOTICES.md`. No
upstream file is vendored.

- **Upstream's:** the idea of a stateless reviewer that never saw the authoring conversation — the goldfish — and three
  of its review personas, adapted as lenses (upstream keeps the personas in its `agents/` directory and the
  standards in `resources/document_standards/`): the comprehension reader's paraphrase-first audit and its rule for
  which terms to flag (`comprehension.md`), the skeptical architect's YAGNI and reuse audit with its zoom-out standard
  (`zoom_out.md`, `zoom-out-standard.md`), and the implementing engineer's zero-decision rule with its readiness
  standard (`implementation_readiness.md`, `implementation-readiness-standard.md`). `THIRD_PARTY_NOTICES.md` lists
  their full upstream paths.
- **Local:** the `design` lens, built on `<this skill>/../system-design-planning/references/review-card.md`; one general-agent dispatch in
  place of upstream's parallel agents; the four-axis finding model and its output contract; the nonce and canary
  proof of a separate dispatch; the answers, the `RV` gate rows and the review record; `spec_review.py`; the Code
  Economy ladder in the zoom-out lens and the Surface and Verify checks in the readiness lens.
