# Lens: `design` — does the spec agree with itself, and can every behaviour be tested?

**Question**: "Is the spec internally consistent, is every stated behaviour pinned by a criterion, and does its design answer the architecture review card?"

Tag every finding from this lens `(lens: design)`.

## Contradictions

Two spec lines that contradict each other are a MUST-FIX that quotes both
lines, with both line numbers: whichever one the builder follows, the other is
violated. Compare especially the Summary, § Decisions, the component contracts,
the illegal-state table and the acceptance criteria.

## Coverage

- **Stated behaviour no acceptance criterion covers**: a refusal, an output
  line, an edge case or a rule the spec states that no criterion asks a test to
  pin. It will be built from prose and never checked.
- **A criterion no test could pin**: "works correctly", "handles errors", or a
  criterion whose pass and fail look the same from outside.

## The review card

Answer the questions of `<jplugin root>/skills/system-design-planning/references/review-card.md`
for the sections the spec carries — Constraints, System design, Component
contracts, Data models, Build order. A question answered "no" is a finding; a
question whose section the spec does not carry is skipped, not reported.

`failure:` names the change or read the defect makes harder, never "design has
no input".
