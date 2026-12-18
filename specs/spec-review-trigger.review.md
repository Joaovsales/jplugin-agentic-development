# Review record: specs/spec-review-trigger.md
> Run: 1 · general-purpose · dispatch a8d221bb38c8d4a65

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 90 | manual | human | applied | — |
| 2 | readiness | MUST-FIX | 90 | manual | human | applied | — |
| 3 | readiness | MUST-FIX | 95 | manual | agent | applied | — |
| 4 | design | SHOULD-FIX | 75 | manual | agent | applied | — |

## Report

~~~
review-nonce: 60857f3116b56c27ac2d08e470ff2f93
What this proposes: `/spec-review` costs too much to run on every spec, so the spec stops running it on all of them. `slice.py review-trigger` decides from the spec, its § Build Order and the tree whether a review is required. It is required for a system-design spec, an unattended run, two or more slices, more than one component, or a contract change. When none of those holds, it writes a visible `> Review: skipped — <reason>` line. The `readiness` gate then refuses a required review that never ran (`review missing`). Every review line also carries a 12-character hash of the spec version it covers: a later edit makes the review "of an earlier version", which an attended run only labels and an unattended run refuses (`review stale`). A review that did not run never counts unless the owner waives it with `spec_review.py waive`, and a waiver counts only when someone is attending the run.
How the existing system works, per this spec: Today `/plan` Step 3.5 and `/system-design-planning` Step 5 run `/spec-review` on every spec. `/spec-review`'s `record` writes a `> Review: run <n> …` line under the spec's title through a private `_with_review_line`, and writes a `specs/<feature>.review.md` record. `slice.py readiness` prints the open decision and question ids, and `slice.py` recognises a run line with `REVIEW_RUN_RE`, so a `not run` line currently counts as a run. `plan_model.spec_sha256` hashes the whole spec text, and the plan page and `plan_render.py --hash` show it. Slices 1 to 5 (the trigger, the component and import rules, the readiness gate, the planner wiring and the unattended flags) are already built.
comprehension: none
zoom-out: none
readiness: 3 findings
design: 1 finding

1. [MUST-FIX | confidence: 90 | autofix_class: manual | owner: human] specs/spec-review-trigger.md:37 — the spec says the hash is of "the spec version it read", but `record`, the step that stamps it, runs after `/spec-review` has already edited the spec. The spec never says which text gets hashed.
  evidence: spec:37 "Every review line carries the 12-character hash of the spec version it read." and spec:98 "It also writes `· spec <hash>` at the end of the record's `> Run:` line"; repository `.agents/skills/spec-review/SKILL.md:58-71` — Step 5 "edit the spec so the next reader cannot misread it", Step 7 "editing the spec for each applied finding", and only then Step 8 "Record … run `spec_review.py record`"
  failure: The builder has to pick one of two readings. (a) Hash at `record` time: this is the post-edit text, which the reviewer never read, so the spec's own premise is false. (b) Hash at `begin` time, stored in the run state: any applied finding or paraphrase fix then makes the review stale the moment `record` returns, and every unattended loop refuses with `review stale` (D17). AC12 passes under both readings because its test applies no finding, so the wrong reading ships unnoticed.
  (lens: readiness)

2. [MUST-FIX | confidence: 90 | autofix_class: manual | owner: human] specs/spec-review-trigger.md:124 — `waive` refuses unless "its `RV<run>` row is settled on B", but the spec never says how a script reads which option a settled row chose.
  evidence: spec:124 "its `RV<run>` row is settled on B;"; repository `.agents/skills/spec-review/SKILL.md:201-202` "A `/plan`-format table has no Options column: there the title goes in the `Question` cell and the options in the `Decision` cell. `open` goes in the `Status` cell or, in a table with no Status column, the `Source` cell"; `.agents/skills/visual-plan/scripts/plan_sections.py:145` derives only `status` (settled/open), and `Decision.chosen` for a `/plan` table is the whole Decision cell, which still holds "A) run `/spec-review` again, B) build without a review"
  failure: A user who settles the row by changing only its Source cell from `open` leaves a row that is settled but names both A and B. A builder who matches `B)` anywhere in `chosen` accepts it as a waiver. A builder who requires the cell to start with `B` rejects it. An architecture-format table (a `Recommended` column) needs a third rule. AC16's refusal test can be written to pass under any of these readings.
  (lens: readiness)

3. [MUST-FIX | confidence: 95 | autofix_class: manual | owner: agent] specs/spec-review-trigger.md:317 — slice 6 is assigned AC12, but AC12 requires `review-trigger` to print `done — run <n> at <hash>`, and slice 6's Surface does not include `slice.py`, the only file that prints that line.
  evidence: spec:317 Surface "`.agents/skills/visual-plan/scripts/plan_model.py`, `.agents/skills/spec-review/scripts/spec_review.py`, `tests/test-spec-review.sh`" with ACs "12, 13"; spec:374 "Afterwards `review-trigger` prints `review: done — run <n> at <hash>`"; repository `.agents/skills/slice/scripts/slice.py:569` `print(f"review: done — run {run}")`
  failure: The slice 6 builder either cannot make the AC12 test pass inside its Surface, or edits `slice.py` outside the Surface, which collides with slice 7's switch and produces an `undeclared:` surface report. AC12 belongs with slice 7, or slice 6's Surface needs `slice.py`.
  (lens: readiness)

4. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/spec-review-trigger.md:218 — the spec defines a special output for a `not run` line on a spec that needs no review, but no acceptance criterion tests that output.
  evidence: spec:218-221 "The trigger keeps the line, prints `review: skipped — <reason> (run <n> did not run)` and exits 0."; AC2 (spec:364) covers only a spec "that … carries no `> Review:` line", and AC14 (spec:376) covers only "With a criterion holding"
  failure: The `(run <n> did not run)` suffix and the rule that the `not run` line is kept rather than overwritten by a skip line get built from prose alone. A builder who lets `_write_skip_line` replace the `not run` line breaks no test.
  (lens: design)

## Not verified
- I did not run any test or script. Slices 1 to 5 were taken as built from the code and the plan file's handovers.
- I did not check the plan page header's current markup against AC17 beyond `plan_page.py:149`.
- I did not check whether the D14 branch fetch for `specs/spec-review.md` D7 is still needed.
~~~
