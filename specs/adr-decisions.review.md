# Review record: specs/adr-decisions.md
> Run: 1 · general-purpose · dispatch a50ceaf4369feaf37 · spec 8e286209ab8a

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | design | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 3 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 4 | zoom-out | SHOULD-FIX | 100 | manual | agent | applied | — |
| 5 | design | SHOULD-FIX | 75 | manual | agent | applied | — |

## Report

~~~
review-nonce: 12da2cf0624edcf9a50c3a7c87f77990
What this proposes: `/plan`, `/brainstorm` and `/system-design-planning` all write one six-column § Decisions table (`ID | Question | Decision | Why | Source | ADR`). A row that is hard to reverse, surprising without context and the result of a real trade-off gets `ADR = yes`. At wrap-up, spec reconciliation writes or updates those rows as ADR documents in `tasks/solutions/architecture/`, so a planner can find the reason for a past decision with one grep before changing an area. "ADR" becomes the only name for these documents. The 92-line domain-modeling layer that only `/brainstorm` runs is deleted, and `/learn` takes new glossary terms from the session's spec.
How the existing system works, per this spec: Today the planning skills write § Decisions in about ten different layouts. The visual-plan parser already reads all of them, taking status from a Status or Source column. ADRs are offered during `/brainstorm`'s interview by a domain-modeling reference that also writes the glossary, and that layer has produced no glossary entries since September. The store already holds 18 `architecture-decision` documents that agents find by grepping frontmatter. Skill text calls them by several names ("architecture decision", "decision record", "hard-to-reverse choices").
comprehension: none
zoom-out: 1 finding
readiness: 2 findings
design: 2 findings

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/adr-decisions.md:71 — The session's own spec is promoted whatever outcome it gets, yet the edge case at line 119 says a `deferred` spec's ADR rows wait. The waiting rows also have no owner. (lens: design)
  evidence: line 70–71 "For each spec it marks `updated`, and for the session's own spec, every row with `ADR` = `yes` and a Source other than `open` is written to the store" vs line 119–120 "An ADR row in a spec wrap-up marks `deferred`. The ADR waits for the reconciliation task that defers the spec." The session spec is always a candidate and can itself be marked `deferred` (spec-reconcile.md discovery item 1 and § *Assign an outcome*). The deferred task's `--criterion` lines in spec-reconcile.md § *Persist deferred work* ("Determine the current behavior", "Update <spec> and its implementation_paths to match", ...) contain nothing about ADRs.
  failure: When the session spec is marked `deferred`, a builder following line 71 writes ADRs from a spec whose behavior could not be confirmed. A builder following line 119 skips them, and because no reconciliation-task criterion or AC asks for the ADR write, the "waiting" ADR is never written.

2. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/adr-decisions.md:170 — Slice 2 has to pass AC6, but the file that breaks AC6 is only deleted in slice 3 and is outside slice 2's Surface. (lens: readiness)
  evidence: Build Order row 2 lists ACs "4, 6, 8", and its Surface does not include `brainstorm/references/domain-modeling.md`. AC6: "No skill under `.agents/skills/` uses "architecture decision" ... as the name of an ADR". The repo has `.agents/skills/brainstorm/references/domain-modeling.md:51` "the content goes to the spec or to an architecture decision instead" and `:53` "## Offer an architecture decision sparingly". That file is deleted in slice 3 (row 3, AC5).
  failure: The AC6 check in `tests/test-adr-decisions.sh` fails when slice 2 closes. The builder then edits a file that slice 3 deletes, which goes outside the Surface, or weakens the test to exclude it. Either way the slice does not close cleanly as written.

3. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/adr-decisions.md:151 — The `/system-design-planning` step says only "the one table". It does not name the SKILL.md spec-format row that still tells planners to write a `Status` column and a recommended option. (lens: readiness)
  evidence: spec line 151 "`.agents/skills/system-design-planning/SKILL.md` and `templates/architecture-spec-template.md` — the one table; recon ADR grep". The repo has `.agents/skills/system-design-planning/SKILL.md:149` "| Decisions | hard-to-reverse choices with `ID` and `Status` (`settled` / `open`), recommended option, what makes each option wrong |" and `architecture-spec-template.md:179` "Hard-to-reverse choices only. The recommended option and what makes each option wrong". AC1 only checks the template header.
  failure: A builder changes the template header and the AC1 test passes, but SKILL.md:149 still says the table has a `Status` column and a recommended option. `/system-design-planning` then keeps producing the old layout, and nothing catches it.

4. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/adr-decisions.md:81 — D7 and AC8 ask for a new ADR grep line in `/system-design-planning` recon, but recon already greps the store for `architecture-decision` documents in the same module. (lens: zoom-out)
  evidence: spec line 80–82 "`/plan` Step 0 and `/system-design-planning`'s recon grep the store for `problem_type: architecture-decision` with the area's `module:`". The repo already has `.agents/skills/system-design-planning/SKILL.md:80` "`tasks/solutions/` frontmatter for `architecture-decision` and `pattern` documents in the same module", and `.agents/skills/brainstorm/SKILL.md:28` already greps `architecture-decision` too. Only `/plan` Step 0 (`plan/SKILL.md:29–53`) lacks the grep.
  failure: A builder adds a second, slightly different grep line to `/system-design-planning` recon next to the existing one, so the same rule is written twice. The spec should say to extend line 80 (naming ADRs) and copy its wording into `/plan` Step 0.

5. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/adr-decisions.md:112 — Several ADR-step behaviors stated in the spec are not covered by any acceptance criterion. (lens: design)
  evidence: line 112–113 "An `open` row marked ADR. Nothing is written until the row is settled; wrap-up names it under spec reconciliation's report". Line 116–117 "the body cites both spec rows". Line 77–78 "A row whose ADR mark was removed leaves its existing ADR alone; reversing an ADR is a new row whose Why names the ADR it replaces, and wrap-up updates that ADR". AC4 covers only the selection, the grep, overlap scoring, the frontmatter and the `Source:` line. The reconciliation report format in spec-reconcile.md § *Reconciliation report* has no line for open ADR rows.
  failure: A builder has to invent the report line for open ADR rows (its label and where it goes), whether the ADR body uses one or several `Source:` lines when two specs cite it, and how the reversal update works. No test pins any of these, so they are built from prose and can drift without anyone noticing.

## Not verified
- I did not run the full suite or `tests/test-plugin-manifest.sh` (AC9).
- I did not confirm that every one of the 18 ADR documents carries `applies_when`.
- I did not confirm that `tests/test-doc-conventions.sh` has no other pin on the SDP Decisions header beyond what I grepped.
~~~
