## Plan: simplify-duplicate-rule-in-agents-skills-slice-skill-md
> Spec: specs/simplify-duplicate-rule-in-agents-skills-slice-skill-md.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/308

### Slice 1/1 — slice cites plan-block grammar
- [x] slice cites plan-block grammar <!-- task-id: plan.specs-simplify-duplicate-rule-in-agents-skills-slice-skill-md-md.slice-cites-plan-block-grammar --> — `/slice` Step 4 cites `references/plan-block.md` instead of restating it
  [x] TDD: tests/test-doc-conventions.sh § slice — the three grammar pins read `references/plan-block.md`; `SKILL.md` no longer carries "`> Issue:` is written when" and cites the reference -> trim the four bullets to a citation (AC 1, 2)
  [x] TDD: before/after proof — `bash tests/affected.sh --run origin/master` and `bash tests/test-citations.sh` give the same result -> no code beyond the row above (AC 3)

> Handover: SKILL.md Step 4 cites references/plan-block.md for the grammar; the three pins in tests/test-doc-conventions.sh now read plan-block.md. Affected set before and after: identical failure set (install-sh 4, task-registry 2, both pre-existing as root).
