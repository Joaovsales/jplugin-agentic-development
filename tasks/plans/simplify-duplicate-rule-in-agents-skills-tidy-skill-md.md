## Plan: simplify-duplicate-rule-in-agents-skills-tidy-skill-md
> Spec: specs/simplify-duplicate-rule-in-agents-skills-tidy-skill-md.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/231

### Slice 1/1 — tidy cites sweep dedupe set
- [x] tidy cites sweep dedupe set <!-- task-id: plan.specs-simplify-duplicate-rule-in-agents-skills-tidy-skill-md-md.tidy-cites-sweep-dedupe-set --> — `/tidy` cites `/sweep` § *2. Read the backlog* instead of restating it
  [x] TDD: the escalation-label sentence appears in exactly one skill, and tidy/SKILL.md cites `/sweep` § *2. Read the backlog* -> replace tidy's dedupe paragraph with the citation (AC 1, 2)
  [x] TDD: `bash tests/test-citations.sh` and `bash tests/affected.sh --run origin/master` match the before-proof -> no further edit (AC 3)
> Handover: landed 6313da7 — `/tidy` § *Filing a Tier 2 finding* cites `.agents/skills/sweep/SKILL.md` § *2. Read the backlog* for the dedupe set; the escalation sentence has one home (sweep:73). Before/after proofs identical: citations 6/6; affected 8/40 red on Windows, the same 152 assertion names.
> Do not re-derive: tidy § *Outputs*' six record sections are pinned by order in tests/test-doc-conventions.sh (tidy AC-11) and stay; sweep § 2 still says "at step 5" and "sweep record" (advisory, out of scope).
> Surface: none
