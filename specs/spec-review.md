---
implementation_paths:
  - .agents/skills/spec-review/**
  - .agents/skills/quality-gate/scripts/review_evidence.py
  - .agents/skills/plan/SKILL.md
  - .agents/skills/system-design-planning/SKILL.md
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/auto-push/SKILL.md
  - .agents/skills/wrap-up-session/references/routines.md
  - .agents/skills/wrap-up-session/scripts/spec-reconcile.py
  - README.md
  - THIRD_PARTY_NOTICES.md
  - .github/upstreams.json
  - tasks/concepts.md
  - tests/test-spec-review.sh
  - tests/test-quality-receipt.sh
  - tests/test-review-context.sh
  - tests/test-model-tiers.sh
  - tests/test-doc-conventions.sh
  - tests/test-living-spec-reconciliation.sh
---

# Spec: `/spec-review` — one fresh-context review of a spec before it is built

> Origin: "prompt" — adapt the review protocol of google/elephant-goldfish-model (Apache-2.0, revision `70406c4d22cc7ea8299637c2c5b44625c48b3f08`) · Designed 2026-11-19, re-planned 2026-12-11 on master `fa4ee00` as one reviewer with lens files · Review status: **draft** · adversarial review of the re-plan: 1 pass, 18 findings — 14 applied, 3 declined (recorded in D12, D15 and R9), 1 put to the owner and settled (D19)
> Visual: specs/spec-review.plan.html

## Summary

`/spec-review` dispatches one reviewer that has never seen the planning
conversation against a spec. The reviewer is a general agent at Ceiling tier, and it
reads four lens files that live inside the skill: comprehension, zoom-out,
readiness and design. No new persona is added. The author answers every finding,
and a small script writes the answers and the reviewer's report into a sidecar
beside the spec. Both planners call the skill after `/slice`. The decision not
to miss: there is one pass and no re-check, so an applied fix is taken on the
author's word, and only a finding the author left `open` — every MUST-FIX it did
not apply, and any lesser finding it puts to the user — or a review that did
not run keeps the build prompt from printing.

## Problem

A `/build` session starts fresh and reads only the spec, yet no reader outside
the authoring context checks the spec before the build prompt is printed.
`/plan` dispatches no reviewer. `/system-design-planning` dispatches `critic`
only when a slice changes a persisted schema or an external contract, and on
2026-12-11 a planning session pushed a spec with no review at all
(`tasks/solutions/process/review-a-spec-before-wrap-up-and-stop-the-gate-when-findings-turn-to-wording.md`).
The author's self-review cannot find what the author already knows and left out.

Out of scope: code review, new reviewer personas, a re-check loop, a tie-break
agent, the upstream plugin's other skills and its structural, style and
inventive-catalyst reviewers, and vendoring any upstream file.

**Current state** — every path below was read during recon on master `fa4ee00`.

```text
 /plan                          /system-design-planning             /slice
   Step 2 write spec :87          Step 3 write spec :126              readiness gate, SKILL.md:96-110
   Step 3 /slice :219             Step 3.5 /slice :178                plan_model.py:94 — every § Decisions
   Step 4 present :227            Step 4 self-review card :187        row whose status is `open`, plus
   (no reviewer dispatched)       Step 5 critic, conditional :192     blocking questions -> `not ready: <ids>`
                                  Step 6 render :219

 /quality-gate dispatches one fresh reviewer that reads five lens files (SKILL.md:112-132) and keeps an
 output contract of one line per lens and numbered, lens-tagged findings (SKILL.md:133-158).
 review_evidence.py checks that contract and the dispatch evidence; its lens set is the constant at :32,
 and receipt.py:68-70 lists the file among the gate's policy files.
 critic.md was read-only, with a tie-break mode entered on a nonce plus disputed findings; #572 (2026-12-14) removed it
 and every persona, and skills now dispatch a general agent by tier.
 system-design-planning/SKILL.md:213-217 applies a `gated_auto` finding at confidence 75 or above and turns
 `manual` and `advisory` findings into § Decisions rows for the human.
 plan_sections.py:145-148 — a § Decisions status opens with `settled` or `open`; a table with no Status
 column reads `open` from its Source cell.
 spec-reconcile.py:261-271 collects every `.md` under specs/ except README.md as a spec.
 yolo/SKILL.md:140 answers an `open` row at /plan Step 1; no caller states what it does on `not ready:`.
```

## Constraints

| Constraint | Value | Source | Detected by |
|------------|-------|--------|-------------|
| No new persona | the change adds no file under `.agents/agents/` or `.claude/agents/` and edits none | user | `git diff --stat` of the build; `tests/test-agents.sh` is untouched and passes |
| Reviewer isolation | the reviewer's prompt never carries conversation text, an interview answer the spec does not state, the review record, or the author's account of why the design is right | user | `spec_review.py` refuses a transcript that carries the builder canary; `tests/test-spec-review.sh` pins the never-carried list in the skill |
| Cost per run | one reviewer dispatch, and one more only when the first returns no report or breaks the output contract | user | `spec_review.py record` accepts exactly one pass |
| The gate | a finding the author left `open` — every MUST-FIX it did not apply, and any lesser finding it puts to the user — or a review that did not run leaves an `open` row | user | `spec_review.py record` refuses a blocking answer with no `open` row; one fixture per cause |
| No silent pass | a review with no verified report is recorded `not run`, never as zero findings; a missing `finding-model.md` is a review that did not run; there is no inline review | user | fixture: an outcome with `"dispatch": "inline"` is refused; the skill's not-run causes are pinned as wording |
| A settled decision is not overridden | a finding whose fix would change what a `settled` § Decisions row decides is never applied: a MUST-FIX is `open`, and a lesser finding is declined naming the row or put to the user | inferred | pinned as skill wording in `tests/test-spec-review.sh` |
| `/quality-gate` keeps its behaviour | `receipt.py` and the gate's five lenses accept and refuse what they do today. Its policy hash changes once, because `review_evidence.py` is a policy file, so a branch open when this merges needs one full gate run | inferred | `tests/test-quality-receipt.sh` passes unedited apart from its new cases |
| Planner steps keep their numbers | no existing step of `/plan` or `/system-design-planning` is renumbered, and the line that invokes `/slice` still starts with the word Invoke | inferred — `tests/test-doc-conventions.sh:654` and `:1136` pin the line start | those assertions keep passing |
| A spec with no record keeps working | `/slice`, `plan_render.py` and spec reconciliation behave as today for a spec that was never reviewed | inferred | existing suites |
| The record is not a spec | spec reconciliation never collects `specs/<feature>.review.md` as a spec | inferred — `spec-reconcile.py:261-271` | new assertion in `tests/test-living-spec-reconciliation.sh` |
| Rollback | deleting the skill directory and reverting the planner steps restores today's behaviour; a record left on disk is inert markdown and an `RV` row is an ordinary § Decisions row | inferred | no migration step exists to undo |
| Licence | every upstream file adapted is named, with the pinned revision and the Apache-2.0 notice | user | `tests/test-spec-review.sh` asserts the `THIRD_PARTY_NOTICES.md` entry and the `.github/upstreams.json` source |

## System design

### Ownership

| Component | Owns (source of truth for) | Reads |
|-----------|----------------------------|-------|
| `/spec-review` (skill, new) | what the reviewer's prompt carries; the answer to each finding; the spec edits that fix a finding; the `RV` rows | the spec; `finding-model.md`; `review-dispatch-contract.md` |
| lens files (new, inside the skill) | what each lens looks for and which severity it gives | — |
| the reviewer (a general agent at Ceiling tier) | the review itself, including who should act on each finding | the spec, the lens files, the tree |
| `spec_review.py` (new) | the run number; the nonce pair; which answers are legal; the review record; the `> Review:` line | the reviewer's output and transcript; § Decisions through the visual-plan parser, as `slice.py` reads it |
| `review_evidence.py` (changed) | the output contract and the dispatch evidence, for any lens set | — |
| `specs/<feature>.review.md` (new) | the latest run's report, verbatim, and the answer to each finding | — |
| spec § Decisions (unchanged shape) | which decisions are open | — |
| `/slice` readiness (unchanged) | whether a build prompt prints | § Decisions, § Open questions |
| `/plan`, `/system-design-planning` (changed) | when the review runs; the edit that follows a settled `RV` row | the skill's closing lines |

No existing fact changes owner, and the gate stays where it is. The skill writes
rows the gate already reads; the script reads § Decisions and never writes it.

### Interaction

```flow
caption: one /spec-review run: the planner calls the skill once, and the skill calls its script three times
planner (changed) -> /spec-review (new) : (1) spec path
/spec-review (new) -> spec_review.py (new) : (2) begin (4) findings (6) record
/spec-review (new) -> reviewer : (3) one fresh dispatch
/spec-review (new) -> spec : (5) fixes, open rows
spec_review.py (new) -> review record (new) : (7) answers, report
spec_review.py (new) -> spec : (8) Review line
planner (changed) -> /slice : (9) re-run
/slice -> spec : (10) reads open rows
```

The skill and the reviewer each run once. `/slice` is what runs twice: once
before the review, so the reviewer can read § Build Order, and once after it,
at arrow (9), so the readiness gate sees the rows the review left. Both runs
are a script and a render, with no agent.

| Arrow | Mode | On timeout | On duplicate |
|-------|------|------------|--------------|
| (1) | sync skill invocation | nothing is written yet | a second run is a new run |
| (2) | sync script; stores the run number and the nonce pair under the git common directory and writes nothing in the worktree | no run exists; run it again | a second `begin` computes the number again by the same rule and replaces what was stored |
| (3) | sub-agent dispatch with the write-partial-and-stop escape hatch and no tool-call number (#576) | one fresh retry with the same prompt, then the review is `not run` | the retry's report is the only one used |
| (4) | sync script, reads only | exit 2 names what does not hold; the skill retries arrow (3) once | prints the same lines |
| (5) | local file writes; the `open` `RV` rows of earlier runs are removed here, once this run has a verified report or is known not to have run, never before | a crash leaves edits and rows with no record; an earlier run's rows are gone only if this run's rows could already be written | an edit already present is not applied twice |
| (6), (7), (8) | sync script; validates everything, then writes the record, then the line | a refusal writes nothing; a crash between the two writes leaves a record whose line is missing, and running `record` again repairs it | the same outcome writes the same bytes |
| (9), (10) | as today | as today | `/slice` already replaces its section and plan block in place |

### Failure unit

One planning session. A review that could not run writes its record, a
`> Review: run <n> · not run — <reason>` line and an `open` `RV<run>` row, so
`/slice` prints `not ready: RV<n>`. A skill that refuses before it can write
anything, or a session that stops between arrows (3) and (6), writes nothing:
the spec keeps whatever `> Review:` line and `open` rows an earlier run left,
and a planner that gets a refusal prints no build prompt. What a stopped
session can still leave behind is risk R4.

## Component contracts

### `/spec-review <spec path>`

```text
/spec-review specs/<feature>.md
```

| Aspect | Contract |
|--------|----------|
| Inputs | a path to an existing spec; nothing else. Callers pass no lens list and no pass count |
| Order | `begin`; resolve `finding-model.md`; dispatch; `findings`; compare the reviewer's two paraphrases with what the spec is meant to say; remove the `open` `RV` rows of earlier runs; answer every finding; `record` |
| Outcomes | relays what `record` printed: `✓ Review record written: <abs path>`, `Review: <summary>`, and `open: <ids>` when a row of this run is open; then `Paraphrase: matches` or `Paraphrase: differed — <what was made clearer>`; then, when the spec carries § Build Order, `re-run /slice <spec>` |
| Refuses | `spec-review refused: <path> not found` and `spec-review refused: <path> has no § Decisions table`, relayed from `begin`, before anything is written; and a refusal of `record`, relayed as printed. A planner that receives either stops and prints no build prompt |
| Not run | no report or a broken contract after one retry, a session that cannot dispatch, and a `finding-model.md` missing beside the installed skill (`<this skill>/../../references/finding-model.md`, `specs/plugin-resolved-payload.md` D19). Each is recorded through `record` with its reason and an `RV<run>` row; the missing reference uses the reason `finding-model.md not found beside this skill — reinstall jplugin` |
| Idempotency | a second run is a full fresh review of the spec as it now stands. Its record replaces the earlier one, which stays in git history; `RV` rows a person settled stay |
| Versioning | n/a — internal skill |

### Reviewer prompt (skill to reviewer)

| Aspect | Contract |
|--------|----------|
| Agent | a general agent (`.agents/references/model-routing.md` § *Agents* names it per harness), in a fresh context, never a fork. Ceiling tier with a planner floor: no model is passed unless the session model is below planner tier. The skill names tiers and never a model alias |
| Carries | `review-nonce: <value>` and the instruction to echo it as the first line; the seven items in their spec form — (1) the spec path, the spec being the diff, (2) the spec path and its acceptance criteria verbatim, never `no spec — …`, (3) `tasks: none — spec review, nothing built`, (4) `[AMBIGUITY]: none`, (5) `deferrals: none`, (6) the boundary below, (7) § *Emission format* of `finding-model.md`, pasted verbatim; the four lens files, in the order comprehension, zoom-out, readiness, design; the output contract; the escape hatch of `subagent-resilience.md` with no number of tool calls |
| Boundary | "review this spec; the repository is evidence for its claims, never the subject; never open `specs/*.review.md`, `tasks/checkpoint.md` or `tasks/history.md`, which hold earlier findings and the author's account of the session; an `open` § Decisions row whose ID begins `RV` and the `> Review:` line are this review's bookkeeping, not part of the design; a `settled` row whose ID begins `RV` is a decision like any other" |
| Never carried | conversation text, an interview answer the spec does not state, the review record, the builder canary, the author's account of why the design is right |
| Reading order | the comprehension lens runs first: until its two paraphrases are written, the reviewer opens nothing beyond the spec, `AGENTS.md` and `tasks/concepts.md`. The other three lenses read every file a spec link or `path:line` names, the plan file `tasks/plans/<feature>.md` when the spec carries § Build Order, and the tree |

### Reviewer output (reviewer to skill)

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

The two paraphrase lines come before the lens lines. One line per lens, each on
its own line, even when it reports `none`, all before the first finding. Every
finding is numbered, anchored to a spec line, and ends with the one lens that
found it. Each lens line's count equals the findings tagged with that lens.
`evidence:` quotes the spec line, and for readiness and zoom-out the repository
line that contradicts or already provides it; `failure:` names what a builder
does wrong because of it.

### `spec_review.py`

```text
python3 .agents/skills/spec-review/scripts/spec_review.py begin    <spec>
python3 .agents/skills/spec-review/scripts/spec_review.py findings <spec> --outcome <json>
python3 .agents/skills/spec-review/scripts/spec_review.py record   <spec> --outcome <json>
```

The outcome file lives outside the worktree and is one of two shapes:

```text
{"review": {"dispatch": "dispatched",
            "passes": [{"agent": "general-purpose", "dispatch_id": "…", "transcript": "<path>", "output": "<path>"}]},
 "answers": [{"finding": 1, "answer": "applied"},
             {"finding": 2, "answer": "declined", "basis": "<reason>"},
             {"finding": 3, "answer": "open"}]}

{"not_run": "<reason>"}
```

| Aspect | Contract |
|--------|----------|
| `begin` outcomes | prints `run: <n>`, `review-nonce: <32 hex>` and `builder-canary: <32 hex>`. The run number is one above the higher of the record's `> Run:` number and the highest run in an `RV<m>` or `RV<m>-<k>` ID of § Decisions, so neither a deleted record nor a run that stopped after writing its rows yields a duplicate ID. The number and the pair are stored together under the git common directory of the working directory the command runs in, keyed by branch and spec path; the spec itself may sit outside the repository. Exit 2 with `spec-review refused: <spec> not found`, or `spec-review refused: <spec> has no § Decisions table` when the table is missing or has neither a Status nor a Source column |
| `findings` outcomes | reads only, and ignores `answers`. Verifies the dispatch evidence and the output contract, then prints one line per finding, `<n> <severity> <confidence> <autofix_class> <owner> <lens>`. Exit 2 naming the first thing that does not hold |
| `record` outcomes | takes the run number `begin` stored and never computes one. Verifies as `findings` does, then the answers and rows of § *Illegal states*; exit 2 and nothing written when any fails. Otherwise writes the record, then the `> Review:` line, and prints the first lines of § `/spec-review` Outcomes |
| Dispatch evidence | exactly one pass; `dispatch` is `dispatched`; the agent is named and is not a fork; the transcript carries this run's review nonce and not the builder canary; the output carries a `review-nonce: <value>` line and both paraphrase lines; its lens lines appear in the transcript |
| `> Review:` line | `> Review: run <n> · <k> findings — <a> applied, <d> declined, <o> open · spec <hash> · <record file name>`, or `> Review: run <n> · not run — <reason> · spec <hash> · <record file name>`, or, after `waive`, `> Review: run <n> · waived — <words> · not run — <reason> · spec <hash> · <record file name>`; `spec <hash>` is `plan_model.review_sha256` of the spec as `record` reads it (specs/spec-review-trigger.md D16); written as the last line of the blockquote under the spec's title, replacing an earlier `> Review:` line, or as a new blockquote directly under the title when there is none |
| `waive` outcomes | refuses unless the line is `not run`, its `RV<run>` row is settled with a chosen cell that picks `B`, and `--words` is non-empty; then rewrites the line as the waived form and appends `· waived — <words>` to the record's `> Run:` line (specs/spec-review-trigger.md D18) |
| Idempotency | `begin` and `findings` never write in the worktree; `record` with the same outcome writes the same bytes |

### `review_evidence.py` (changed)

| Aspect | Contract |
|--------|----------|
| Interface | `verify_review(review, nonce, unresolved, lenses=LENSES)`; every check that names a lens reads the set it was given |
| Added | `review_findings(text, lenses)` returns each finding's number, its four axes and its lens for an output that keeps the contract |
| Unchanged | `receipt.py` calls `verify_review` as it does today and gets the gate's five lenses |

### Planner call sites

| Aspect | Contract |
|--------|----------|
| `/plan` | a new Step 3.5 between Step 3 and Step 4: invoke `/spec-review specs/<feature>.md`, then re-run Step 3, so the reviewer reads § Build Order and `/slice` reads the rows the review left |
| `/system-design-planning` | Step 5 invokes `/spec-review specs/<feature>.md` for every spec, dispatches no reviewer itself, and then re-runs Step 3.5. The `Review status:` field of the `> Origin:` line keeps recording the human review |
| A refusal | a planner whose `/spec-review` call ends in a refusal stops there, relays it and prints no build prompt |
| A settled `RV` row | when the user settles an `RV<run>-<n>` row on option A, the planner makes the edit that finding asks, reading it from the record's report, and then re-runs `/slice`. Option B changes nothing in the spec's body |
| Change requests | a change request after the review re-runs `/slice` only; the review runs once per planning session unless the user types it again |
| Unattended callers | no caller crosses a `not ready:` line. `/yolo`'s Step 1 override never answers a row whose ID begins `RV`; `/auto-push` asks no `y`; an ownerless lane run stops without building. `/make-it-simpler` runs no planner since master #581, so it never meets the line |

```sequence
caption: a MUST-FIX from the review to the readiness gate
participant planner
participant /spec-review
participant reviewer
participant spec_review.py
planner -> /spec-review : spec path
/spec-review -> spec_review.py : begin
spec_review.py --> /spec-review : run 1, nonce, canary
/spec-review -> reviewer : fresh dispatch, four lens files
alt the reviewer reports finding 1 and the author applies it
reviewer --> /spec-review : 1. MUST-FIX
/spec-review -> spec_review.py : record, finding 1 applied
spec_review.py --> /spec-review : Review line, no open id
else the author does not apply finding 1
reviewer --> /spec-review : 1. MUST-FIX
/spec-review -> spec_review.py : record, finding 1 open, row RV1-1 present
spec_review.py --> /spec-review : Review line, open RV1-1
else no verified report after one retry
reviewer --> /spec-review : no report, or a broken contract
/spec-review -> spec_review.py : record, not run, row RV1 present
spec_review.py --> /spec-review : Review line, open RV1
end
/spec-review --> planner : closing lines
```

## Data models

### Entities

The review record, `specs/<feature>.review.md`, holds the latest run only.

```text
# Review record: specs/<feature>.md
> Run: <n> · general-purpose · dispatch <id>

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

A run that did not run writes `> Run: <n> · not run — <reason> · spec <hash>`
and neither section. A `not run` review never satisfies the gate: only the
owner's waiver, option B of its `RV<run>` row written through `waive`, lets an
attended build go ahead without a review, and an unattended run never takes
one (specs/spec-review-trigger.md D8, D18).

| Field | Type | Invariant | Enforced by |
|-------|------|-----------|-------------|
| Run | integer | the number `begin` stored | `record` |
| Finding | integer | one row per numbered finding of the report, in its order | `record` |
| Lens, Severity, Confidence, Class, Owner | text | as the reviewer wrote them; the author never changes any | `record` reads all five from the report, never from the outcome |
| Answer | `applied`, `declined` or `open` | legal for the row's severity | `record` |
| Basis | free text | a reason for `declined`; the `RV` row's ID for `open`; `—` for `applied` | `record` |

### Gate rows

The skill writes each row in the table's own shape, with no `|` in any cell it
fills. The ID goes in the `ID` or `#` cell and the title in the `Decision` or
`Question` cell of an architecture-format table. A `/plan`-format table has no
Options column: there the title goes in the `Question` cell and the options in
the `Decision` cell. `open` goes in the `Status` cell or, in a table with no
Status column, the `Source` cell.

| ID | Title | Options | Written when | Removed when |
|----|-------|---------|--------------|--------------|
| `RV<run>-<n>` | one sentence saying what finding `<n>` asks the spec to change | A) change the spec as the finding asks, B) keep the spec as written, with the author's reason when it has one | a finding is answered `open` | a later run reaches arrow (5) while the row is still `open` |
| `RV<run>` | Spec review run `<run>` did not run: `<reason>` | A) run `/spec-review` again, B) build without a review — the owner's waiver, through `waive` | the review is `not run` | as above |

A row a person changed to `settled` is the person's decision and is never
rewritten or removed, and a later reviewer reads it as part of the design.

### Illegal states

| Illegal combination | Made unrepresentable by |
|---------------------|-------------------------|
| an inline review, a fork, or a second pass | `findings` and `record`: one pass, `dispatched`, a named agent that is not a fork |
| a review from another context | `findings` and `record`: the transcript carries the nonce and not the canary |
| a lens with no line, a repeated lens line, an unnumbered or untagged finding, a count that disagrees, or a missing paraphrase line | `findings` and `record`, through `review_evidence.py`, for the four spec lenses |
| a reported finding with no answer, or an answer naming no finding | `record` |
| a MUST-FIX answered `declined` | `record`: a MUST-FIX is `applied` or `open` |
| `declined` with no reason | `record` |
| an `open` answer with no row | `record`: § Decisions holds `RV<run>-<n>` and its status is `open` |
| an `open` row of this run that no `open` answer explains | `record`: every `open` `RV<run>-<n>` row's finding is answered `open`, and an `open` `RV<run>` row only accompanies a `not run` review |
| a `not run` review with no row | `record`: § Decisions holds `RV<run>` and its status is `open` |
| an `open` `RV` row of an earlier run left in the spec | `record` names it and refuses |
| a § Decisions table the parser no longer reads | `record` relays the parser's `<spec>:<line>: <reason>` |

### Transitions — `Answer`

| From | To | Trigger |
|------|----|---------|
| (finding reported) | `applied` | the author edits the spec to fix it |
| (finding reported) | `declined` | a SHOULD-FIX or NITPICK the author does not fix, with a reason |
| (finding reported) | `open` | a MUST-FIX the author does not apply, or any finding the author puts to the user |

All three are final. A later run writes a new record. Whether an `open`
finding still blocks is not stored: it blocks while its `RV` row is `open`,
and the user settles that row the way any other decision is settled.

### Migration and compatibility

No migration. A spec with no record carries no `> Review:` line, and no spec on
disk gains a record until someone runs the skill on it. `spec-reconcile.py`
skips `*.review.md`.

## Interfaces

### `/spec-review`

- **Path:** `.agents/skills/spec-review/SKILL.md`
- **Hides:** which agent reviews, which lenses it reads, what the prompt carries, how a finding is answered, and how a blocking finding reaches the gate
- **Interface:** `/spec-review <spec path>`
- **Alternative considered:** three new reviewer personas plus `critic`, dispatched in parallel with a re-check loop; it lost because the owner is retiring personas in favour of skills, and master's `/quality-gate` measured one reviewer reading lens files at recall parity and half the cost on code diffs (issue #507)
- **Depth:** one call dispatches, checks, answers and records; the caller reads the closing lines

### `spec_review.py`

- **Path:** `.agents/skills/spec-review/scripts/spec_review.py`
- **Hides:** the run number, the nonce pair and where both are stored, which answers are legal for which finding, and the record's layout
- **Interface:** `spec_review.py begin <spec>`, `findings <spec> --outcome <json>` and `record <spec> --outcome <json>`
- **Alternative considered:** the script writing the `RV` rows into § Decisions itself; it lost because a script that edits a table it may misread can break the spec, and refusing to write the record while a blocking finding has no row gives the same guarantee from a read
- **Depth:** the skill never decides whether a review counts or which answer is legal

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|----|------|------------|--------|------------|-------|
| R1 | One reviewer reading four lenses finds less on a spec than separate reviewers would; master's studies measured code diffs on a cheaper model, not specs | M | M | the live run of AC11 is read before merge; a second pass can be added later the way `/quality-gate` §1.4 added one; PR #558 keeps a withdrawn eval design (`specs/spec-reviewer-comparison.md` at commit `80cfedf`, reachable through `refs/pull/558/head`) if the doubt returns | 5 |
| R2 | The author marks a MUST-FIX `applied` with an edit that does not fix it, and nothing re-checks | M | H | the record shows every applied finding with its four axes and keeps the report verbatim; the human reviews the rendered page next; `/quality-gate` reviews the built code against the spec. Accepted by the owner in D19: the author may apply any finding it accepts, one the reviewer marked `owner: human` included, and the record's Owner and Answer columns show each such case | 4 |
| R3 | The reviewer misses the output shape, as lens-in-prompt reviewers did in master's studies | M | L | `findings` checks the shape at once and the skill retries once; a second miss is `not run` and blocks | 4 |
| R4 | A planner skips the review, or its session stops before `record`, while the first `/slice` run has already put a build prompt in the spec | L | H | accepted: the planner step is pinned by tests, the planner's hand-over comes after the skill's closing lines, and the page shows no `> Review:` line for a spec never reviewed; the 2026-12-11 learning names the failure | 5 |
| R5 | the reviewer's habits compete with the lens contract the prompt carries | M | L | the prompt states the contract last and `findings` enforces it; since #572 the reviewer is a general agent with no persona output format of its own | 4 |
| R6 | A run stops on `not ready:` because a review did not run: a provider failure in an unattended run, or a harness whose transcript `review_evidence.py` cannot be pointed at | M | M | accepted: the evidence rule is the one `/quality-gate` already holds every harness to; an attended owner settles the `RV<run>` row on option B once and runs `waive` with their own words, and an unattended loop stopping is the behaviour the user chose | 6 |
| R7 | The change to `review_evidence.py` alters what `/quality-gate` accepts, and it changes the gate's policy hash | L | H | the lens set defaults to the gate's five and `receipt.py` is untouched; `tests/test-quality-receipt.sh` runs its unedited cases first. The policy hash changes once: every branch open at merge reads `stale` and re-runs the gate, which the pull request states | 1 |
| R8 | A `/build` sub-agent is asked to run the live review and cannot dispatch | M | M | AC11 is the build session's own walkthrough on a copy of this spec, stated in the build prompt's constraints | 5 |
| R9 | The `> Review:` line is read as covering text that changed after the review: a change request re-runs `/slice` only | M | M | closed by specs/spec-review-trigger.md D9, D16, D17: the line carries `spec <hash>`, taken by `record` after the author's answers, so applied findings, the `/slice` re-run and a settled `RV` row leave it fresh; any other change labels it a review of an earlier version, which an attended run sees and an unattended run refuses as `review stale` | 5 |

## Build Order

Sizing: 7 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 4: 4 systems — the skill becomes a dispatch site and a planner-floor site in the same commit as the two tests that list it; slice 5: 4 systems — each planner's call site moves with the test that pins it; slice 6: 5 systems — one rule stated once and cited from three callers; slice 7: 5 systems — the notice, the registry entry, the skill's provenance and the glossary describe one adaptation.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Lens set argument | `review_evidence.py` checks the output contract for any lens set and reports each finding's number, four axes and lens; `/quality-gate` behaves as before. | `.agents/skills/quality-gate/scripts/review_evidence.py`, `tests/test-quality-receipt.sh` | — | 1 | `bash tests/test-quality-receipt.sh` | 2 files · 2 systems · 1 AC |
| 2 | Record script | `spec_review.py` numbers a run, mints its nonce pair, checks a review and writes the record and the `> Review:` line, and the skill file shows the record's layout; contract exposed: `begin`, `findings` and `record`. | `.agents/skills/spec-review/SKILL.md`, `.agents/skills/spec-review/scripts/**`, `README.md`, `tests/test-spec-review.sh` | 1 | 2, 3, 4 | `bash tests/test-spec-review.sh && bash tests/test-skills-table.sh` | 4 files · 2 systems · 3 ACs |
| 3 | Record exclusion | Spec reconciliation never collects a review record as a spec. | `.agents/skills/wrap-up-session/scripts/spec-reconcile.py`, `tests/test-living-spec-reconciliation.sh` | — | 5 | `bash tests/test-living-spec-reconciliation.sh` | 2 files · 2 systems · 1 AC |
| 4 | Lenses and review skill | The four lens files exist and `/spec-review` dispatches its reviewer once, answers every finding and records the run; contract exposed: its closing lines. | `.agents/skills/spec-review/SKILL.md`, `.agents/skills/spec-review/references/**`, `tests/test-spec-review.sh`, `tests/test-review-context.sh`, `tests/test-model-tiers.sh` | 2 | 6, 7, 8 | `bash tests/test-spec-review.sh && bash tests/test-review-context.sh && bash tests/test-model-tiers.sh` | 8 files · 4 systems · 3 ACs |
| 5 | Planner wiring | `/plan` Step 3.5 and `/system-design-planning` Step 5 invoke the skill and re-run `/slice`, and the build session's live run on a copy of this spec is logged. | `.agents/skills/plan/SKILL.md`, `.agents/skills/system-design-planning/SKILL.md`, `tests/test-doc-conventions.sh`, `tests/test-review-context.sh` | 4 | 9, 10, 11 | `bash tests/test-doc-conventions.sh && bash tests/test-review-context.sh` | 4 files · 4 systems · 3 ACs |
| 6 | Unattended callers | No caller crosses a `not ready:` line, and the callers that build in place say so. | `.agents/skills/wrap-up-session/references/routines.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `tests/test-doc-conventions.sh` | 5 | 12 | `bash tests/test-doc-conventions.sh` | 4 files · 4 systems · 1 AC |
| 7 | Attribution | The upstream revision, the adapted files and the Apache-2.0 notice are recorded in the notices file, the upstream registry and the skill's body, and the glossary defines the two new terms. | `THIRD_PARTY_NOTICES.md`, `.github/upstreams.json`, `.agents/skills/spec-review/SKILL.md`, `tasks/concepts.md`, `tests/test-spec-review.sh` | 4 | 13, 14 | `bash tests/test-spec-review.sh && bash tests/test-upstream-drift.sh` | 5 files · 5 systems · 2 ACs |

Build prompt:

```
Invoke `/build` for `specs/spec-review.md`.
Plan: `tasks/plans/spec-review.md`, 7 slices, ready set <1, 3>.
Files: .agents/skills/spec-review/**, .agents/skills/quality-gate/scripts/review_evidence.py, .agents/skills/plan/SKILL.md, .agents/skills/system-design-planning/SKILL.md, .agents/skills/yolo/SKILL.md, .agents/skills/auto-push/SKILL.md, .agents/skills/wrap-up-session/references/routines.md, .agents/skills/wrap-up-session/scripts/spec-reconcile.py, README.md, THIRD_PARTY_NOTICES.md, .github/upstreams.json, tasks/concepts.md, tests/test-spec-review.sh, tests/test-quality-receipt.sh, tests/test-review-context.sh, tests/test-model-tiers.sh, tests/test-doc-conventions.sh, tests/test-living-spec-reconciliation.sh.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints:
- D2, D3: no persona file is added (#572 removed `.agents/agents/` and `.claude/agents/`); a general agent is dispatched at its tier and the skill carries the brief and the output contract.
- D1: no upstream file is vendored; the four lens files are adapted text, attributed in slice 7.
- D6, D8, D12: one reviewer pass, with no re-check, no tie-break agent and no inline review.
- D10: the skill writes the `RV` rows; `spec_review.py` reads § Decisions and never writes it.
- D11: `receipt.py` is untouched, and the pull request states that the gate's policy hash changes once.
- D18: AC11 is the build session's own run of `/spec-review` on a copy of this spec in its scratch directory, never delegated to a sub-agent.
- D19: the author may apply any finding it accepts; `record` enforces no rule on class or owner.
- D20: the reviewer's boundary names `specs/*.review.md`, `tasks/checkpoint.md` and `tasks/history.md` as files it never opens.
```

## Decisions

| ID | Decision | Options | Recommended | Wrong when | Status |
|----|----------|---------|-------------|------------|--------|
| D1 | Adapt or import upstream | A) adapt the review protocol into this workflow's formats, B) install or vendor the plugin | A | the project stops maintaining its own planners and finding model | settled |
| D2 | Reviewers | A) one fresh-context reviewer reading lens files, no new persona, B) `critic` plus three new personas, C) upstream's ten agents | A | a spec eval shows separate reviewers clearly beating one | settled (owner, 2026-12-11: personas are being retired in favour of skills) |
| D3 | Which agent is dispatched | A) a general agent at Ceiling tier with a planner floor, briefed by the skill's lens files and output contract, B) a general agent briefed by `references/adversarial-review.md`, C) a new brief file beside the skill | A | the reviewer misses the output shape more often than one retry absorbs | settled (2026-12-14: was `critic`, unchanged; master's #572 removed the personas, so the skill dispatches a general agent by tier as every other skill now does) |
| D4 | Lenses | A) four: comprehension, zoom-out, readiness, design, B) three, leaving design to the adversarial brief | A | the reviewer is briefed by `references/adversarial-review.md` and it covers what the design lens asks | settled (inferred — the design lens carries what Step 5's conditional pass looked for, so the skill does not depend on the persona's text) |
| D5 | When the review runs | A) both planners, the same lenses, B) `/system-design-planning` only, C) standalone only | A, narrowed by specs/spec-review-trigger.md: both planners call `slice.py review-trigger` | below-the-bar specs prove too small to be worth a Ceiling dispatch | settled |
| D6 | Passes | A) one fresh pass and no re-check, B) one fresh pass, then resumed scoped re-checks, cap 3, C) fresh passes until one is clean | A | applied fixes are found wrong often enough in the build to pay for a re-check | settled (inferred — changed from B: master's gate has no re-check, and the 2026-12-11 learning records that passes over a spec do not converge; the reviewer may reopen) |
| D7 | What blocks the build prompt | A) a finding the author left `open` — every MUST-FIX it did not apply, and any lesser finding it puts to the user — or a review that did not run, B) nothing, C) any unapplied finding | A | SHOULD-FIX findings turn out to cause build failures | settled (owner, 2026-12-14: reworded in answer to RV1-1 to state what the code does; the rule is unchanged) |
| D8 | A finding the author thinks is wrong | A) no tie-break agent: a MUST-FIX becomes an `open` row the user settles, and a lesser finding is declined with a reason, B) a `critic` tie-break as in `/quality-gate` Phase 3 | A | unattended runs stop too often on MUST-FIX findings that are wrong | settled (inferred — the user is present in a planning session; the reviewer may reopen) |
| D9 | Where the record lives | A) a sidecar `specs/<feature>.review.md`, B) a section in the spec, C) outside the tree, as quality receipts are | A | reviewers are no longer given the spec file whole | settled |
| D10 | Who writes the `RV` rows | A) the skill, with `record` refusing while a blocking finding has no `open` row, B) the script | A | a run is found that stopped before writing its rows and still printed a build prompt | settled (inferred — changed from B; the reviewer may reopen) |
| D11 | Proof of a separate dispatch | A) the nonce, canary and output contract of `review_evidence.py`, with the lens set as an argument, B) a second checker inside the new skill, C) none | A | the two skills' contracts diverge enough that one module serves neither, or the one-time stale receipts of R7 cost more than a second checker | settled (inferred — the reviewer may reopen) |
| D12 | A review that cannot run | A) blocks through an `open` row; there is no inline review, B) reported only, C) an inline review the owner approves, as `/quality-gate` §1.5 allows | A | a harness in use cannot hand over a transcript, so every plan there ends on an `RV<run>` row; the adversarial pass raised this and it was declined because option B of that row already lets the user build | settled |
| D13 | Order against `/slice` | A) `/slice`, then the review, then `/slice` again, so the reviewer reads § Build Order, B) the review first | A | a second `/slice` run costs more than the Build Order defects it catches | settled (inferred — the reviewer may reopen) |
| D14 | The reviewer comparison eval | A) not run; its withdrawn design, `specs/spec-reviewer-comparison.md`, is not kept in the tree; PR #558 keeps it (commit `80cfedf`, reachable through `refs/pull/558/head` after a squash merge), B) run before this is built | A | the first live reviews miss defects a human then finds | settled (owner, 2026-12-11) |
| D15 | Form | A) a skill `/spec-review`, with "goldfish" in the glossary and used in the skill's overview, B) `/goldfish-review`, C) a shared reference with no command | A | — | settled (the adversarial pass called the glossary term unused; it stays by the owner's choice and the skill's overview now uses it) |
| D16 | What the record keeps | A) the latest run only; earlier runs are in git history, B) every run | A | someone needs to compare two runs without reading history | settled (inferred — the reviewer may reopen) |
| D17 | `AGENTS.md` | A) unchanged; the planners own their steps, B) name the review in the workflow section | A | a downstream reader needs to know the review exists before opening a planner | settled (inferred — the reviewer may reopen) |
| D18 | What the live run of AC11 reviews | A) a copy of this spec in the scratch directory, B) this spec in place | A | the skill's handling of a spec under `specs/` is itself in doubt | settled (inferred — the reviewer may reopen) |
| D19 | Which findings the author may apply without asking | A) any finding it accepts, as the author of the spec, B) only a `gated_auto` finding at confidence 75 or above, as `/system-design-planning` Step 5 does today; every other MUST-FIX becomes a row for the user, C) a finding the reviewer marked `owner: agent`; one marked `owner: human` or `owner: release` is never applied by the author | A | the user finds applied fixes it would have refused, most likely ones the reviewer marked `manual` or `owner: human` | settled (owner, 2026-12-11; raised by the adversarial pass as a MUST-FIX for the owner, and the author had recommended C) |
| D20 | What the reviewer must not open | A) the review record and the session files `tasks/checkpoint.md` and `tasks/history.md`, B) the review record only | A | a spec's claim about past work can only be checked against `tasks/history.md` | settled (inferred — added 2026-12-11 when the owner asked how the reviewer's context is kept clean; both files are tracked and hold the author's account of a session; the reviewer may reopen) |
| D21 | The rendered architecture page | A) not committed: `specs/spec-review.architecture.json` stays and the page is re-rendered from it on demand, B) committed beside the spec, as `/system-design-planning` Step 6 states | A | a reader needs the reviewed page and cannot render it | settled (owner, 2026-12-14: trimmed from PR #558 for size; the 826 KB page is an exception to Step 6 for this spec only) |

## Open questions

| ID | Question | Blocks | Needed from |
|----|----------|--------|-------------|
| Q1 | Where does Pi or Codex write a sub-agent's transcript? `/quality-gate` records "the path of the reviewer's own transcript" and names the location for Claude Code only. Until it is known, a run there is `not run` (R6). | none | the first run on each harness |

## Acceptance Criteria

- AC1: `review_evidence.py` reads its lens set from an argument. `verify_review` takes `lenses`, defaulting to the gate's five, and `review_findings(text, lenses)` returns each finding's number, its four axes and its lens. `receipt.py` is unchanged. `tests/test-quality-receipt.sh` passes, with new cases that run the contract against a four-lens set and see a missing lens line, a count that disagrees and an untagged finding each refused by name.
- AC2: `spec_review.py begin <spec>` prints `run: <n>`, `review-nonce:` and `builder-canary:` lines, stores the number and the pair under the git common directory of its working directory, and writes nothing in the worktree; a fixture runs it on a spec outside the repository. The run number is one above the higher of the record's `> Run:` number and the highest run named by an `RV` ID in § Decisions. It exits 2 with `spec-review refused: <spec> not found` for a missing spec and `spec-review refused: <spec> has no § Decisions table` for a spec with no table or a table with neither a Status nor a Source column.
- AC3: `spec_review.py findings <spec> --outcome <json>` prints one `<n> <severity> <confidence> <autofix_class> <owner> <lens>` line per finding, writes nothing, and exits 2 for each of the first three rows of § *Illegal states*. `spec_review.py record <spec> --outcome <json>` uses the run number `begin` stored, writes the record in the layout of § Data models and the `> Review:` line in the format of § Component contracts, prints its closing lines, and writes the same bytes when run twice. It exits 2 and writes nothing for every row of § *Illegal states*, one fixture per row; the fixtures cover both § Decisions table shapes, and a spec that `record` has written still parses with the visual-plan parser.
- AC4: `.agents/skills/spec-review/SKILL.md` exists with exactly this frontmatter — `name: spec-review`, `description: Review a spec with one reviewer that never saw the planning conversation, answer every finding, and turn what still blocks into open decisions. Use after a spec is written and sliced, or on any spec by path.`, `argument-hint: "<spec path>"`, `disable-model-invocation: false`, `harness: universal` — and shows the record's layout under § *Review record*. `README.md` carries the skills-table row `scripts/render-skills-table.py` generates from it, and `tests/test-skills-table.sh` passes.
- AC5: `spec-reconcile.py` does not collect `specs/<feature>.review.md` as a spec: with a record beside a spec in a fixture tree, discovery returns the spec and not the record.
- AC6: `.agents/skills/spec-review/references/` holds `lens-comprehension.md`, `lens-zoom-out.md`, `lens-readiness.md` and `lens-design.md`. Each opens `# Lens: ` with its name in backticks, carries a `**Question**` line and tells the reviewer to tag its findings `(lens: <name>)`. The comprehension lens has the reviewer write **What this proposes** and **How the existing system works, per this spec** before it opens any file beyond the spec, `AGENTS.md` and `tasks/concepts.md`, reports a section it cannot paraphrase as MUST-FIX, and flags a term only when it is specific to this project and defined neither in the spec nor in `tasks/concepts.md`. The zoom-out lens searches the tree before any reuse finding and judges the spec against the seven rungs of `AGENTS.md` § *Code Economy*. The readiness lens checks every path and symbol the spec says exists against the tree, reports a statement the code contradicts as MUST-FIX, reports a choice left to the builder, reports a slice whose Surface cannot deliver its criteria or whose Verify does not run a test its criteria name, and does not report a path the spec marks `NEW` or lists only as a path to create. The design lens reports two spec lines that contradict each other as MUST-FIX quoting both, reports stated behaviour no acceptance criterion covers and a criterion no test could pin, and answers the questions of `system-design-planning/references/review-card.md` for the sections the spec carries. `tests/test-spec-review.sh` pins each.
- AC7: the skill takes one argument and calls `spec_review.py begin` before anything else. It reads `finding-model.md` beside the installed skill, `<this skill>/../../references/finding-model.md`, and never a project's vendored copy (`specs/plugin-resolved-payload.md` D19), pastes its § *Emission format* verbatim, and when it is missing prints `review dispatch refused: finding-model.md not found beside this skill — reinstall jplugin` and records the review as `not run`. It dispatches a general agent at Ceiling tier once, in a fresh context and never a fork, states the planner floor, names tiers and never a model alias, and builds the prompt from § *Reviewer prompt*, boundary included, citing `<this skill>/../../references/review-dispatch-contract.md` with the texts `deferrals: none` and `no spec —` present. `tests/test-review-context.sh` lists `skills/spec-review/SKILL.md` among its dispatch sites, and `tests/test-model-tiers.sh` lists `spec-review` among the skills that state the planner floor.
- AC8: the skill follows the Order of § `/spec-review`. It runs `spec_review.py findings` on the reviewer's output and, on exit 2 or no report, dispatches once more with the same prompt; a second failure is `not run`. It compares the two paraphrases with what the spec is meant to say, edits the spec where the reviewer misread it, and prints the `Paraphrase:` line. It removes the `open` `RV` rows of earlier runs only after that, never before the dispatch. It gives every finding one of the three answers: it may apply any finding it accepts, whatever class or owner the reviewer gave it, unless the fix would change what a `settled` § Decisions row decides, declines a SHOULD-FIX or NITPICK only with a reason, and writes an `RV<run>-<n>` row in the shape of § *Gate rows* for each `open` answer and an `RV<run>` row for a review that did not run. It dispatches no second reviewer and no tie-break, never reviews inline, ends by calling `spec_review.py record`, relays its output or its refusal, and prints `re-run /slice <spec>` when the spec carries § Build Order.
- AC9: `/plan` carries a Step 3.5 that invokes `/spec-review` and then re-runs Step 3; it states that a refusal ends the step with no build prompt, that an `RV` row settled on option A is a change request whose edit is read from the record, and that a change request large enough to doubt the review is a reason to run it again. No existing step is renumbered, and the line that invokes `/slice` in Step 3 still starts with the word Invoke.
- AC10: `/system-design-planning` Step 5 invokes `/spec-review` for every spec, dispatches no reviewer itself, re-runs Step 3.5 and states the same three rules as AC9; its *Model Routing* and *Integration* sections name the skill; and `tests/test-review-context.sh` no longer lists `skills/system-design-planning/SKILL.md` as a dispatch site.
- AC11: `/spec-review`, run by the build session itself on a copy of `specs/spec-review.md` in its scratch directory, writes a record beside the copy; `spec_review.py findings` on the outcome it used exits 0; and the walkthrough, with the `Review:` and `Paraphrase:` lines it printed, is logged in `tasks/e2e-log.md`.
- AC12: `routines.md` § *Crossing the plan handover* states that no caller crosses a `not ready:` line, and `/yolo` and `/auto-push` each name that rule beside their `/plan` overrides (`/make-it-simpler` has run no planner since master #581); `/yolo` states that its Step 1 override never answers a row whose ID begins `RV`.
- AC13: `THIRD_PARTY_NOTICES.md` carries an entry for google/elephant-goldfish-model at revision `70406c4d22cc7ea8299637c2c5b44625c48b3f08` listing the upstream files adapted — `agents/comprehension.md`, `agents/zoom_out.md`, `agents/implementation_readiness.md`, `resources/document_standards/zoom-out-standard.md` and `resources/document_standards/implementation-readiness-standard.md` — stating they were modified, with the Apache-2.0 notice. `.github/upstreams.json` carries a source with `id` `elephant-goldfish-model`, `url` `https://github.com/google/elephant-goldfish-model.git`, `ref` `refs/heads/main`, that `baseline`, those five `paths` plus `LICENSE`, and `source_notice` `THIRD_PARTY_NOTICES.md`. `tests/test-spec-review.sh` asserts the source's id, its baseline, each path and the notices entry, and `tests/test-upstream-drift.sh` still passes. The skill's § *Provenance* says what is upstream's and what is local.
- AC14: `tasks/concepts.md` defines **goldfish** and **review record** in alphabetical position under *Project vocabulary*, the existing **round** entry is unchanged, the skill's overview calls its reviewer a goldfish, and `tests/test-spec-review.sh` asserts both entries and that use.

## Implementation Paths

- `.agents/skills/spec-review/**` — the skill, its four lens files and `scripts/spec_review.py`
- `.agents/skills/quality-gate/scripts/review_evidence.py` — the lens set becomes an argument; `review_findings` is added
- `.agents/skills/plan/SKILL.md` — Step 3.5
- `.agents/skills/system-design-planning/SKILL.md` — Step 5, *Model Routing*, *Integration*
- `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md` — the `not ready:` rule beside each `/plan` override
- `.agents/skills/wrap-up-session/references/routines.md` — the rule itself, in § *Crossing the plan handover*
- `.agents/skills/wrap-up-session/scripts/spec-reconcile.py` — skips `*.review.md`
- `README.md` — the generated skills-table row
- `THIRD_PARTY_NOTICES.md`, `.github/upstreams.json` — attribution and the pinned upstream baseline
- `tasks/concepts.md` — two glossary entries
- `tests/test-spec-review.sh` — the script's fixtures, the skill's and the lenses' pinned wording, attribution, the glossary
- `tests/test-quality-receipt.sh` — the contract against a lens set other than the gate's
- `tests/test-review-context.sh`, `tests/test-model-tiers.sh` — the dispatch-site list and the planner-floor list
- `tests/test-doc-conventions.sh` — the planner steps and the unattended-caller rule
- `tests/test-living-spec-reconciliation.sh` — the record is not collected as a spec
