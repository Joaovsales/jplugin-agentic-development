## Plan: simplify-enforced-prose-in-agents-skills-tidy-skill-md
> Spec: specs/simplify-enforced-prose-in-agents-skills-tidy-skill-md.md
> Issue: https://github.com/Joaovsales/jplugin-agentic-development/issues/561

### Slice 1/1 — tidy description drops check count
- [x] tidy description drops check count <!-- task-id: plan.specs-simplify-enforced-prose-in-agents-skills-tidy-skill-md-md.tidy-description-drops-check-count --> — the `/tidy` description points at its check table instead of counting and listing checks
  [x] TDD: the tidy description gives no check count -> rewrite the description, re-render the README skills table (AC 1, 2)
  [x] TDD: the before-proof commands are green after -> no further edit (AC 3)
> Handover: landed on routine/simplify/561-tidy-description-check-count — the `/tidy` description says "It checks the surfaces that duplicate by design, listed in its check table" in place of "Nine checks over …(8 surfaces)"; README row re-rendered; tests/test-doc-conventions.sh § tidy asserts the description points at the check table and carries no count word. Before/after proofs: doc-conventions 1190→1192 passed (2 new), skills-table 78/78, citations 7/7; affected suite green.
> Do not re-derive: "nine checks" still appears in make-it-simpler/references/lens.md:62, make-it-simpler/SKILL.md:125 and the test comment `# AC-2: nine checks` (test-doc-conventions.sh:205) — pre-existing, another area, reported in the PR. PR #559 renames tidy's `### 1–11. The checks` heading and must keep the test's awk in step; this change touched only line 3.
> Surface: none
