# Review record: specs/adr-decisions.md
> Run: 2 · general-purpose · dispatch a207e16713c57de73 · spec 0b806479a6a3

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 2 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 3 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 4 | readiness | NITPICK | 75 | gated_auto | agent | applied | — |
| 5 | design | SHOULD-FIX | 75 | manual | agent | applied | — |

## Report

~~~
review-nonce: adac3e946d6cbc22e77306f858f926ed
What this proposes: `/plan` and `/system-design-planning` (and `/spec-review`'s gate rows) would all write one six-column § Decisions table: ID, Question, Decision, Why, Source (`user`/`assumed`/`open`) and ADR. The ADR column is `yes` only when a row is hard to reverse, surprising, and a real trade-off. At wrap-up, spec reconciliation copies the settled ADR-marked rows of `updated` specs and the session spec into the existing store `tasks/solutions/architecture/`. It updates a match in place, merges near-duplicates through `/learn`'s overlap scoring, adds a `Source:` backlink, and reports an open ADR row as `ADR pending`. "ADR" becomes the only name for these documents. `/brainstorm` and its domain-modeling layer are deleted: `/plan` Step 1 runs through `/grilling` with an approaches round, `/learn` takes glossary terms from the spec, and every live pointer is repointed.
How the existing system works, per this spec: Specs carry § Decisions in about 10 layouts, and the visual-plan parser already reads all of them and takes status from Status or Source. `/system-design-planning` uses an Options/Recommended/Wrong when/Status table and its recon already greps the store for `architecture-decision` documents. 18 such documents exist in `tasks/solutions/architecture/`. `/brainstorm` writes a spec in `/plan`'s format through `/grilling` with a 92-line domain-modeling layer that is meant to write glossary entries and offer decision records, and the `/go` `none` lane, `/grill-me`, README, AGENTS.md, tests and several skills point at it.
comprehension: none
zoom-out: none
readiness: 4 findings
design: 1 finding

1. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/adr-decisions.md:191 — The ADR step names only `problem_type` and `applies_when` as store frontmatter. The store schema also requires `title`, `date`, `module` and `tags`, and the spec never says how a § Decisions row becomes a `module` value. `module` is the very key that D7's recon grep matches on. (lens: readiness)
  evidence: spec: "the store frontmatter (`problem_type: architecture-decision`, `applies_when`)". Repo: tasks/solutions/README.md "### Required by both tracks … `module` | Non-empty; what part of the system this is about … `tags` | Inline list, at least one entry". .agents/skills/system-design-planning/SKILL.md:80 "`tasks/solutions/` frontmatter for `architecture-decision` and `pattern` documents in the same module"
  failure: a builder who writes the step from AC4 lists two fields, and the ADRs it writes break the schema. Or the builder invents a `module` rule (the feature name, the spec path, the spec's implementation_paths), and the Step 0 and recon grep "in the same module" then misses the ADR an agent was supposed to find before changing that area.

2. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/adr-decisions.md:80 — The spec says no script changes are needed because the parser reads the new shape. That holds for status. But the visual-plan renderer builds the open-decision picker from an `Options` column and the reversal callout from a `Wrong when` column, and the new shape drops both. `/system-design-planning` open rows would lose their lettered pick dropdown and their "Wrong when" callout, and the spec neither accepts nor handles that. (lens: readiness)
  evidence: spec: "The visual-plan parser already reads both the new table (status from `Source`) and every older dialect" and line 75 "options, recommended option and 'wrong when' go in the Decision and Why cells". Repo: .agents/skills/visual-plan/scripts/plan_sections.py:161 `options=_pick(row, "options")`, `wrong_when=_pick(row, "wrong when")`; plan_cards.py:89 `review_controls(d.id, pick_from=d.options if is_open else None)`; plan_review.py:31-32 falls back to a free-text Pick input when there are no option labels
  failure: the builder follows the "visual-plan parser is not changed" constraint, and every `/system-design-planning` spec rendered afterwards shows a free-text Pick box with no reversal callout. The spec has no criterion that notices. Or the builder edits the renderer outside every slice's Surface.

3. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/adr-decisions.md:69 — The spec defines Source as `user`/`assumed`/`open` but never says how an `open` row becomes settled in the new shape. `/plan` Step 4's review-export rules still describe a `settled` row and an `Options cell`, neither of which the new table has, and Step 4 is not among the edits the spec names for `/plan`. (lens: readiness)
  evidence: spec: "`Source` is `user` (the user answered), `assumed` … or `open` (nobody has decided). An `open` row lists its options in the Decision cell as `A) … B) …`". Repo: .agents/skills/plan/SKILL.md:300-304 "move it into § Decisions as a `settled` row … lettered in the order its Options cell lists them"; implementation path line 201 lists only "Decisions template, Source and ADR definitions, Step 0 ADR grep, Step 1"
  failure: the slice 1 builder leaves Step 4 as it is, so a pasted `pick B` or `answer` export makes the planner either write `settled` into a Source cell or look for an Options cell that does not exist. Nothing states that settling means Source `open`→`user` with the Decision cell rewritten to the chosen option.

4. [NITPICK | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/adr-decisions.md:208 — Wrap-up spec reconciliation becomes a third writer of the store. The store README's header still names only `/learn` and `/debug`, and the spec's README edit covers only naming ADR. (lens: readiness)
  evidence: spec: "`tasks/solutions/README.md`, `tasks/concepts.md` — ADR named and defined; frontier entry repointed". Repo: tasks/solutions/README.md:3-4 "Written by `/learn` and `/debug`; swept by `/memory-maintain`"
  failure: an agent that reads the README to find who writes `architecture/` documents is not told about wrap-up's ADR step, and a later change to the store's write rules updates `/learn` and misses spec-reconcile.md.

5. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/adr-decisions.md:101 — No acceptance criterion pins two rules the spec states. A removed ADR mark leaves the existing ADR alone. A reversing row's Why names the ADR it replaces, and wrap-up updates that ADR. The second rule also does not say how wrap-up finds "that ADR": the update-in-place grep keys on spec path and row ID, and a new reversing row has a new ID. (lens: design)
  evidence: spec: "A row whose ADR mark was removed leaves its existing ADR alone; reversing an ADR is a new row whose Why names the ADR it replaces, and wrap-up updates that ADR." AC4 (line 191) lists the grep, scoring, frontmatter, backlink, pending line and deferred criterion, but neither rule.
  failure: the builder writes spec-reconcile.md without the reversal rule, or names the replaced ADR by title instead of by path, and no test fails. Then a reversal row (new ID, no grep match) is overlap-scored and may be written as a second ADR next to the stale one it was meant to replace.

## Not verified
- Whether `tests/test-instruction-budget.sh` or another budget test caps the word count of `.agents/skills/plan/SKILL.md`, `system-design-planning/SKILL.md` or `spec-reconcile.md` after the added text. I found no such cap for these files, but did not read the whole test.
- Whether README's skills table is generated from or tested against SKILL.md descriptions. If it is, the `/system-design-planning` description at SKILL.md:3 and README.md:443 must change together. AC5's grep catches both, but I did not run the README-sync test.
- Whether the full suite has other pins on `/plan` Step 1's current prose beyond tests/test-doc-conventions.sh:964-975, which keeps the six questions and "DECISIONS CARRIED" and lists "/brainstorm" as a token to remove.
~~~
