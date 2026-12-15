## Plan: simplify-duplicate-rule-in-agents-skills-plan-skill-md
> Spec: specs/simplify-duplicate-rule-in-agents-skills-plan-skill-md.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/579

### Slice 1/1 — system-design-planning cites plan's Write it to be read
- [x] system-design-planning cites plan's Write it to be read <!-- task-id: plan.specs-simplify-duplicate-rule-in-agents-skills-plan-skill-md-md.system-design-planning-cites-plans-write-it-to-be-read --> — `/system-design-planning` cites `/plan` § *Write it to be read* instead of restating the spec-prose rule
  [x] TDD: `tests/test-plan-render.sh` § editorial asserts the five phrases in `/plan` only and the citation in `/system-design-planning` (red until the copy is replaced) -> `/plan`'s label becomes `**Write it to be read.**` and the copy becomes one citation line (AC 1, 2)
  [x] TDD: the before-proof commands match after the change -> no further edit (AC 3)
> Handover: landed on routine/simplify/579-plan-write-it-to-be-read — `/plan` keeps the rule (label `:` → `.`, sentence reordered so the pinned phrases stay lower-case), `/system-design-planning` 334 → 331 lines. `tests/test-plan-render.sh` § editorial repointed: 352 → 353 assertions (the five /system-design-planning phrase assertions become one citation assertion plus five absence assertions).
> Do not re-derive: the resolver in `tests/test-citations.sh` only reads `**<Heading>**` / `**<Heading>.**` labels, so a colon label cannot be cited by name.
> Surface: none
