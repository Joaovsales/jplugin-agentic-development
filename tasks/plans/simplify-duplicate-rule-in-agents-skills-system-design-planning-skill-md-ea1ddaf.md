## Plan: simplify-duplicate-rule-in-agents-skills-system-design-planning-skill-md

> Routine: `simplify` #384 · branch `routine/simplify/384-sdp-render-cites-visual-plan` · spec `specs/simplify-duplicate-rule-in-agents-skills-system-design-planning-skill-md.md`

### Slice 1/1 — system-design-planning cites visual-plan's Process
[x] TDD: `signals.py rank --path .agents/skills/system-design-planning` reports the renderer-list `duplicate-rule` before and none after; a broken `/visual-plan` § *Process* pointer raises `citation-drift` (mutation check); the covering tests, `tests/test-plan-render.sh`, `tests/test-skill-invocation-chain.sh` and `tests/test-citations.sh` match the before-proof -> replace the renderer and commit paragraphs of § *6. Render* with one paragraph citing `/visual-plan` § *Process* (AC 1, 2, 3)

> Handover: `system-design-planning/SKILL.md` § *6. Render* 341 -> 336 lines; it keeps the command, its own fix-and-re-render rule, the commit rule and the Required output, and cites `/visual-plan` § *Process* for the typed sections and the refusal format. Before/after are identical: doc-conventions 898, grilling-adoption 97, skill-frontmatter 180, skill-references 268, plan-render 352, invocation-chain 46, citations 6, all with 0 failed.
> Do not re-derive: `tests/test-citations.sh` doesn't check `/<skill>` § citations; `signals.py` citation-drift does, which the mutation check showed.
> Surface: check clean (undeclared: none, untouched: none)

Step ledger (routine `simplify`):
- [x] 1. `task-registry select --routine simplify` — #384 (filed this run by `/make-it-simpler --unattended` discovery)
- [x] 2. `task-registry claim 384 --routine simplify --apply --approve`
- [x] 3. branch `routine/simplify/384-sdp-render-cites-visual-plan`
- [x] 4.1 `/make-it-simpler #384` — before-proof recorded, scope re-checked (minor, 1 slice, reproduces), spec with safe-moves § Decisions
- [x] 4.2 `/plan <spec>` — under `/make-it-simpler` § *Overrides*: § Decisions carried, nothing asked, no build prompt
- [x] 4.3 `/build` — the one TDD row above, in place, inline (a five-line edit; no builder dispatch)
- [x] 4.4 `/quality-gate` — Phases 1–3 inline (no findings), Phase 4 and the test-engineer dispatched, both GO; receipt GO 589ad0f1 policy qg1-694ecceb
- [x] 5. `/wrap-up-session` — `/learn`: one bullet added to an existing process doc; `/memory-maintain` skip: due (75 sessions), but a store sweep would put unrelated churn into a one-simplification PR
