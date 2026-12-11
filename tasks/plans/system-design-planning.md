## Plan: /system-design-planning — upstream architecture review skill
> Spec: specs/system-design-planning.md
> Requested 2026-09-11; skill authored for human review of the SKILL.md itself (the plan gate was the review of the delivered skill, not a pre-approval)

[x] Author `.agents/skills/system-design-planning/SKILL.md` -> iron law, when-to-use bar, 9-step process (intake via task-registry show, read-only recon, spec in fixed order, self-review, conditional critic, render, human gate, upsert per slice, /build handoff)
[x] Author `references/review-card.md`, `templates/architecture-spec-template.md`, `templates/content-model.json` -> review card in dependency order; spec skeleton; renderable content model
[x] Copy to `.claude/skills/system-design-planning/` -> byte-identical parity
[x] Register in `CLAUDE.md` (table + Spec First bullet), `README.md`, `.claude/hooks/session-start.sh`
[x] Pin the contract in `tests/test-doc-conventions.sh` (tokens, section order, iron law, registration, live render of the template) and `tests/test-skill-invocation-chain.sh` (task-registry, visual-render.py, /build handoffs)
