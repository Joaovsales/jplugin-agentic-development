## Plan: simplify-citation-drift-in-agents-skills-build-references-harness-dispatch-md

> Routine: `simplify` #378 · branch `routine/simplify/378-citation-drift-in-harness-dispatch` · spec `specs/simplify-citation-drift-in-agents-skills-build-references-harness-dispatch-md.md`

### Slice 1/1 — harness-dispatch cites the ladder by a resolvable name
[x] TDD: `signals.py rank --path .agents/skills/build` reports `citation-drift` before and none after; `bash tests/test-citations.sh` green both times and red when the label's colon is restored (mutation check) -> label `**Escalation ladder for test regressions.**`, citation in the checked `<path>.md` § form (AC 1, 2, 3)

> Handover: `.agents/skills/build/SKILL.md:29` label colon -> period; `harness-dispatch.md:32` citation moved to the path form and lost its parenthetical. Line counts 592 -> 592 and unchanged. The design reviewer noted two more colon-ended bold labels in `build/SKILL.md` (lines 47, 545) that nothing cites today — not drift, not touched.

Step ledger (routine `simplify`):
- [x] 1. `task-registry select --routine simplify` — #378 (filed this run by `/make-it-simpler --unattended` discovery; #357 and #309 skipped as in flight on open PRs #360 and #310)
- [x] 2. `task-registry claim 378 --routine simplify --apply --approve`
- [x] 3. branch `routine/simplify/378-citation-drift-in-harness-dispatch`
- [x] 4.1 `/make-it-simpler #378` — before-proof recorded, scope re-checked (minor, 1 slice, reproduces), spec with safe-moves § Decisions
- [x] 4.2 `/plan <spec>` — under `/make-it-simpler` § *Overrides*: § Decisions carried, nothing asked, no build prompt
- [x] 4.3 `/build` — the one TDD row above, in place, inline (a two-line edit; no builder dispatch)
- [x] 4.4 `/quality-gate` — Phases 1–3 inline, Phase 4 and the test-engineer dispatched, both GO; 1 advisory NITPICK reported; receipt GO 22f58ae2 policy qg1-27cce9ed
- [x] 5. `/wrap-up-session`
