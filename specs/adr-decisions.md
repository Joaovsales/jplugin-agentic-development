---
implementation_paths:
  - .agents/skills/plan/SKILL.md
  - .agents/skills/brainstorm/SKILL.md
  - .agents/skills/brainstorm/references/domain-modeling.md
  - .agents/skills/system-design-planning/SKILL.md
  - .agents/skills/system-design-planning/templates/architecture-spec-template.md
  - .agents/skills/spec-review/SKILL.md
  - .agents/skills/grilling/SKILL.md
  - .agents/skills/learn/SKILL.md
  - .agents/skills/wrap-up-session/references/spec-reconcile.md
  - .agents/skills/yolo/SKILL.md
  - .claude-plugin/plugin.json
  - tasks/solutions/README.md
  - tasks/concepts.md
  - THIRD_PARTY_NOTICES.md
  - .github/upstreams.json
  - README.md
  - tests/test-adr-decisions.sh
  - tests/test-grilling-adoption.sh
  - tests/test-plan-render.sh
  - tests/test-doc-conventions.sh
---

# Spec: ADRs and One Decisions Table

> Review: run 1 · 5 findings — 5 applied, 0 declined, 0 open · spec 8e286209ab8a · adr-decisions.review.md

## Summary

Every planning skill writes the same § Decisions table, and a row that is hard
to reverse, surprising and a real trade-off is marked as an ADR. At wrap-up the
marked rows are written to the one ADR store, `tasks/solutions/architecture/`,
where an agent about to change an area finds the reason with one grep. The
92-line domain-modeling layer that only `/brainstorm` ran is deleted, and the
interview itself writes nothing.

## Behavior

**One word.** An *ADR* is a document in `tasks/solutions/architecture/` with
`problem_type: architecture-decision`. Skill text calls it an ADR and nothing
else: "architecture decision", "decision record" and "hard-to-reverse choices"
as names for it are gone. The folder, the `problem_type` value and the 18
existing documents stay as they are. The glossary defines **ADR**.

**One Decisions table.** `/plan`, `/brainstorm` and `/system-design-planning`
write § Decisions in one shape:

```markdown
| ID | Question | Decision | Why | Source | ADR |
|---|---|---|---|---|---|
| D1 | [question] | [decision] | [reason, and what would make it wrong] | user | yes |
```

- `ID` is `D<n>`; `/spec-review` adds `RV<run>-<n>` and `RV<run>` rows in the same shape.
- `Source` is `user` (the user answered), `assumed` (the planner picked without
  asking, and Why says why) or `open` (nobody has decided). An `open` row lists
  its options in the Decision cell as `A) … B) …` with the recommended one named,
  which is the shape `/spec-review`'s gate rows already use.
- `ADR` is `yes` when all three tests hold: hard to reverse, surprising without
  context, and the result of a real trade-off. Otherwise the cell is empty.
- `/system-design-planning`'s options, recommended option and "wrong when" go in
  the Decision and Why cells; its table has no extra columns. Its SKILL.md
  spec-format row for Decisions and its template's comment describe the same
  six columns, with no Status column and no separate recommended option.

Specs written in earlier shapes are not migrated. The visual-plan parser
already reads both the new table (status from `Source`) and every older
dialect, so `/slice`'s readiness gate and `/spec-review` see the same open rows
as before.

**ADRs reach the store at wrap-up.** `/wrap-up-session` § *Spec
reconciliation* runs after the build, when the spec states what was built. For
each spec it marks `updated`, and for the session's own spec when it is marked
`updated` or `unchanged`, every row with `ADR` = `yes` and a Source other than
`open` is written to the store. A `deferred` spec writes no ADR: its
reconciliation task carries one more criterion, `Write the ADR-marked rows of
<spec> to tasks/solutions/architecture/`, so the rows are written when the spec
is reconciled. Before writing, it greps the store for
the spec path and row ID: a match is updated in place, and no match is scored
for overlap with `/learn` § *Score Overlap Before Writing* on the knowledge
track, so a near-duplicate is merged instead of copied. The ADR body states the
context, the decision and the reason, and ends with one
`Source: specs/<feature>.md § Decisions <ID>.` line per spec row it records, so
an ADR two specs settled carries two lines. An ADR-marked row whose Source is
`open` is written nowhere and is listed in the reconciliation report as
`ADR pending: <spec> <ID>`. A row whose ADR mark was removed
leaves its existing ADR alone; reversing an ADR is a new row whose Why names
the ADR it replaces, and wrap-up updates that ADR.

**Agents read ADRs before they change an area.** `/system-design-planning`'s
recon already greps the store for `architecture-decision` documents in the same
module; that line now calls them ADRs, and `/plan` Step 0 gets the same line.
Agents read only the matches. A decision that reverses an ADR says so in its Why.

**Glossary terms.** No interview writes the glossary. `/learn` § *Capture New
Concepts* also reads the session's spec: a project-specific term the spec uses
that the glossary lacks is added in the existing entry format. `/brainstorm`
no longer says the interview writes the glossary (its overview line) and no
longer reopens the interview for a term the glossary lacks (its Step 6 note):
the spec uses the term and `/learn` adds it. `/grill-me`
still writes nothing, and `/grilling` is unchanged apart from its Integration
line.

**What is deleted.** `brainstorm/references/domain-modeling.md`, `/brainstorm`
Step 3's domain-layer paragraphs (the six moves and the write-before-next-round
rule), and the brainstorm principle that restates the glossary rule. `/brainstorm`
still reads `tasks/concepts.md` and uses its terms. The domain-modeling entry
leaves `THIRD_PARTY_NOTICES.md`, `.github/upstreams.json` and the README credit
line, which keep the grilling and grill-me entries.

## Inputs

- A spec's § Decisions table, written by a planning skill or `/spec-review`.
- The session's spec and the `updated` specs that `/wrap-up-session`'s spec
  reconciliation selects.

## Outputs

- § Decisions tables in the one shape in new specs.
- ADR documents written or updated in `tasks/solutions/architecture/` during wrap-up.
- Glossary entries added by `/learn` from the session's spec.

## Edge Cases

- **An `open` row marked ADR.** Nothing is written until the row is settled;
  wrap-up names it under spec reconciliation's report.
- **A row in an old-shape spec.** Old tables have no ADR column, so nothing is
  promoted from them; their decisions stay where they are.
- **Two specs settle the same decision.** Overlap scoring finds the existing ADR
  and updates it, and the body cites both spec rows.
- **A docs-only session with no spec.** No candidate spec, no ADR write.
- **An ADR row in a spec wrap-up marks `deferred`.** The ADR waits for the
  reconciliation task that defers the spec.

## Decisions

| ID | Question | Decision | Why | Source | ADR |
|---|---|---|---|---|---|
| D1 | Where do ADRs live? | `tasks/solutions/architecture/`, the store's knowledge track; no `docs/adr/` and no index file | It already holds 18 ADRs that agents find by grepping frontmatter, so a second home would split the record | user | yes |
| D2 | What are they called? | ADR, everywhere; folder and `problem_type` unchanged | One word for agents and people to grep; renaming the folder would move 18 docs and break links for no gain | user | |
| D3 | What shape is § Decisions? | The six-column table in § Behavior (ID, Question, Decision, Why, Source, ADR) for all three planning skills; old specs not migrated | 67 specs use 10 layouts today; the parser already reads this shape and the old ones, so no script changes | user | yes |
| D4 | When do marked rows reach the store? | `/wrap-up-session` spec reconciliation | Decisions still change during a build; at wrap-up the spec states what was built | user | yes |
| D5 | Does the interview write anything? | No. `/grilling` and `/grill-me` write nothing; `/learn` takes new terms from the spec | The spec carries the interview's terms and decisions, so wrap-up can take both from there; delete the 92-line layer that produced no glossary entry since September | user | |
| D6 | Does this need `/system-design-planning`? | No | The table change crosses no parser: `plan_sections.parse_decisions` reads the new shape unchanged, so no persisted model or external contract changes | assumed | |
| D7 | How do agents find ADRs before a change? | `/system-design-planning` recon's existing store grep names ADRs, and `/plan` Step 0 gets the same line | That is the cheapest reach, and it reuses a line that exists rather than writing the rule twice | assumed | |
| D8 | Is "architecture decisions" in `/plan`'s model-routing line an ADR name? | No, but it is reworded to "design decisions" so the AC6 grep has no exception | A grep with no exceptions is simpler to keep true | assumed | |

## Acceptance Criteria

- AC1: The § Decisions templates in `/plan`, `/brainstorm` and `/system-design-planning`'s architecture template carry the header `| ID | Question | Decision | Why | Source | ADR |`, each skill defines `Source` and `ADR` with the three tests, and `/system-design-planning`'s SKILL.md Decisions row no longer names a `Status` column.
- AC2: A spec with the new table parses through `plan_sections.parse_decisions`: an `open` Source gives status `open`, `user` and `assumed` give `settled`, and the ADR column does not break parsing; an old-dialect fixture still parses.
- AC3: `/spec-review` § *Gate rows* writes RV rows in the new shape and still describes how to fill an old-shape table.
- AC4: `.agents/skills/wrap-up-session/references/spec-reconcile.md` has an ADR step that names the ADR = `yes` rows of `updated` specs and the session spec, the update-in-place grep on spec path and row ID, `/learn`'s knowledge-track overlap scoring, the store frontmatter (`problem_type: architecture-decision`, `applies_when`) the `Source:` backlink line (one per spec row), the `ADR pending: <spec> <ID>` report line for an open row, and the extra criterion on a `deferred` spec's reconciliation task.
- AC5: `brainstorm/references/domain-modeling.md` is gone, no file under `.agents/`, `README.md`, `THIRD_PARTY_NOTICES.md` or `.github/upstreams.json` names it, and `/brainstorm` keeps reading `tasks/concepts.md`.
- AC6: No file under `.agents/skills/` contains "architecture decision" or "decision record", and `tasks/concepts.md` defines **ADR**.
- AC7: `/learn` § *Capture New Concepts* adds project terms from the session's spec; `/brainstorm` no longer says the interview writes the glossary; `/grill-me` still says it writes no glossary entry.
- AC8: `/system-design-planning` recon's store grep line names ADRs, and `/plan` Step 0 carries the same line.
- AC9: The plugin version in `.claude-plugin/plugin.json` is bumped, and the full suite passes.

## Implementation Paths

- `.agents/skills/plan/SKILL.md` — Decisions template, Source and ADR definitions, Step 0 ADR grep.
- `.agents/skills/brainstorm/SKILL.md` — Decisions template; the domain layer paragraphs and principle removed.
- `.agents/skills/brainstorm/references/domain-modeling.md` — deleted.
- `.agents/skills/system-design-planning/SKILL.md` and `templates/architecture-spec-template.md` — the one table; recon ADR grep.
- `.agents/skills/spec-review/SKILL.md` — gate rows in the new shape.
- `.agents/skills/grilling/SKILL.md` — Integration line no longer mentions a domain layer.
- `.agents/skills/learn/SKILL.md` — terms from the session's spec.
- `.agents/skills/wrap-up-session/references/spec-reconcile.md` — the ADR step and its format (moved from domain-modeling.md).
- `.agents/skills/yolo/SKILL.md` — "Architecture decision" wording.
- `tasks/solutions/README.md`, `tasks/concepts.md` — ADR named and defined.
- `THIRD_PARTY_NOTICES.md`, `.github/upstreams.json`, `README.md` — domain-modeling provenance removed.
- `.claude-plugin/plugin.json` — version bump for the payload change.
- `tests/test-adr-decisions.sh` — AC1 to AC8.
- Slice 2 also rewords `/plan`'s model-routing line ("architecture decisions" to "design decisions", D8) and `/yolo`'s "Architecture decision is unsettled" row.
- `tests/test-grilling-adoption.sh`, `tests/test-plan-render.sh`, `tests/test-doc-conventions.sh` — pins on the deleted layer and the old SDP header updated.

## Build Order

Sizing: 3 slices. Ceiling: per `slice/references/sizing.md`. Over: slices 1, 2 and 3 each touch more than two systems, because one rule (the table, the ADR step, the deletion) is restated in every skill that names it; each slice is a text edit across those skills plus its test. Slice 3 carries 4 ACs because AC6's grep can only pass once `domain-modeling.md` is deleted.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | One Decisions table | `/plan`, `/brainstorm`, `/system-design-planning` and `/spec-review` write the six-column table with an ADR column, and the parser reads it beside the old dialects | `.agents/skills/plan/SKILL.md`, `.agents/skills/brainstorm/SKILL.md`, `.agents/skills/system-design-planning/SKILL.md`, `.agents/skills/system-design-planning/templates/architecture-spec-template.md`, `.agents/skills/spec-review/SKILL.md`, `tests/test-adr-decisions.sh`, `tests/test-plan-render.sh`, `tests/test-doc-conventions.sh` | — | 1, 2, 3 | 2 | `bash tests/test-adr-decisions.sh && bash tests/test-plan-render.sh && bash tests/test-doc-conventions.sh` | 8 files · 5 systems · 3 ACs |
| 2 | ADRs reach the store | Wrap-up writes ADR-marked rows to `tasks/solutions/architecture/`, planners grep ADRs first, and "ADR" is the one name | `.agents/skills/wrap-up-session/references/spec-reconcile.md`, `.agents/skills/plan/SKILL.md`, `.agents/skills/system-design-planning/SKILL.md`, `.agents/skills/yolo/SKILL.md`, `tasks/solutions/README.md`, `tasks/concepts.md`, `tests/test-adr-decisions.sh` | 1 | 4, 8 | — | `bash tests/test-adr-decisions.sh` | 7 files · 6 systems · 2 ACs |
| 3 | Domain layer deleted | `domain-modeling.md` and its provenance are gone, `/learn` takes terms from the spec, and the plugin version is bumped | `.agents/skills/brainstorm/references/domain-modeling.md`, `.agents/skills/brainstorm/SKILL.md`, `.agents/skills/grilling/SKILL.md`, `.agents/skills/learn/SKILL.md`, `THIRD_PARTY_NOTICES.md`, `.github/upstreams.json`, `README.md`, `.claude-plugin/plugin.json`, `tests/test-grilling-adoption.sh`, `tests/test-adr-decisions.sh` | 2 | 5, 6, 7, 9 | — | `bash tests/test-adr-decisions.sh && bash tests/test-grilling-adoption.sh && bash tests/test-plugin-manifest.sh` | 10 files · 7 systems · 4 ACs |

Build prompt:

```
Invoke `/build` for `specs/adr-decisions.md`.
Plan: `## Plan: adr-decisions` in `tasks/plans/adr-decisions.md`, 3 slices, ready set 1.
Files: .agents/skills/plan/SKILL.md, .agents/skills/brainstorm/SKILL.md, .agents/skills/brainstorm/references/domain-modeling.md, .agents/skills/system-design-planning/SKILL.md, .agents/skills/system-design-planning/templates/architecture-spec-template.md, .agents/skills/spec-review/SKILL.md, .agents/skills/grilling/SKILL.md, .agents/skills/learn/SKILL.md, .agents/skills/wrap-up-session/references/spec-reconcile.md, .agents/skills/yolo/SKILL.md, .claude-plugin/plugin.json, tasks/solutions/README.md, tasks/concepts.md, THIRD_PARTY_NOTICES.md, .github/upstreams.json, README.md, tests/test-adr-decisions.sh, tests/test-grilling-adoption.sh, tests/test-plan-render.sh, tests/test-doc-conventions.sh.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: ADRs stay in `tasks/solutions/architecture/` with `problem_type: architecture-decision` (no docs/adr/, no folder rename); old-shape specs are not migrated and the visual-plan parser is not changed; ADR rows reach the store only at wrap-up spec reconciliation; `/grilling` and `/grill-me` write nothing.
```
