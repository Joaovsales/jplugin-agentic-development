## Plan: simplify-duplicate-rule-in-agents-skills-how-skill-md
> Spec: specs/simplify-duplicate-rule-in-agents-skills-how-skill-md.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/363

### Slice 1/1 — how and why cite Codex dispatch
- [x] how and why cite Codex dispatch <!-- task-id: plan.specs-simplify-duplicate-rule-in-agents-skills-how-skill-md-md.how-and-why-cite-codex-dispatch --> — `/how` and `/why` cite `model-routing.md` § *Codex dispatch* instead of restating it
  [x] TDD: the "On Codex, use the named roles" sentence appears in no skill, both skills cite `.agents/references/model-routing.md` § *Codex dispatch*, and signals.py reports no duplicate-rule on those lines -> replace the three lines in each skill with a one-line citation naming its role (AC 1, 2)
  [x] TDD: `bash tests/test-citations.sh` and `bash tests/affected.sh --run master` match the before-proof -> no further edit (AC 3)
> Handover: landed on routine/simplify/363-how-why-codex-dispatch — each skill names its managed role (`explorer` for `/how`, `scout` for `/why`) and cites `.agents/references/model-routing.md` § *Codex dispatch*; -4 lines. Before/after: citations 6/6 both; affected 26/26 before, 30/30 after (the set grew by the four files covering how/why).
> Do not re-derive: the citation lines differ on purpose; one shared line would be a new duplicate-rule hit. The other `how/SKILL.md` duplicate-rule hit (line 68, § *Provenance*) is a different rule.
> Surface: none
