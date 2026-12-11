## Plan: simplify-citation-drift-in-agents-skills-brainstorm-skill-md

> Routine: `simplify` #326 · branch `routine/simplify/326-citation-drift-in-agents-skills-brainstorm-skill-md` · spec `specs/simplify-citation-drift-in-agents-skills-brainstorm-skill-md.md`

### Slice 1/1 — brainstorm cites plan by its heading
[x] TDD: `signals.py rank --path .agents/skills/brainstorm` reports `citation-drift` before and none after; `bash tests/test-citations.sh` green both times -> cite `/plan` § *2. Write the Spec (MUST persist to disk)* (AC 1, 2, 3)

> Handover: one citation corrected at `.agents/skills/brainstorm/SKILL.md:142`; `/plan` untouched. Line count 187 -> 187.

Step ledger (routine `simplify`):
- [x] 1. `task-registry select --routine simplify` — #326 (filed this run by `/make-it-simpler --unattended` discovery)
- [x] 2. `task-registry claim 326 --routine simplify --apply --approve`
- [x] 3. branch `routine/simplify/326-citation-drift-in-agents-skills-brainstorm-skill-md`
- [x] 4.1 `/make-it-simpler #326` — before-proof recorded, scope re-checked (minor, 1 slice, reproduces), spec with safe-moves § Decisions
- [x] 4.2 `/plan <spec>` — under `/make-it-simpler` § *Overrides*: § Decisions carried, nothing asked, no build prompt
- [x] 4.3 `/build` — the one TDD row above, in place
- [x] 4.4 `/quality-gate` — Phases 1–4 inline, no findings; receipt GO 235a124a policy qg1-b8f4dc32
- [x] 5. `/wrap-up-session`
