## Plan: simplify-enforced-prose-in-agents-skills-wrap-up-session-references-routines-md

> Routine: `simplify` #453 · branch `routine/simplify/453-priority-not-a-selector` · spec `specs/simplify-enforced-prose-in-agents-skills-wrap-up-session-references-routines-md.md`
> Spec: specs/simplify-enforced-prose-in-agents-skills-wrap-up-session-references-routines-md.md
> Issue: #453

### Slice 1/1 — Priority section states the rule only
[x] Before-proof recorded: routines-contract 131 passed, citations 7 passed -> replace the measurement sentence in § *Priority is not a selector* with a one-clause reason, keep `never select a routine` and `total function` (AC 1, 2)

> Handover: § *Priority is not a selector* is 6 lines (was 7); routines.md 629 (was 630). Before → after: routines-contract 131 → 131, citations 7 → 7, affected (`tests/affected.sh --run origin/master`) all green, 0 failed.
> Do not re-derive: the measurement's home is `specs/category-routines.md`; the test comment at `tests/test-routines-contract.sh:61` is the test's own rationale and stays.
> Surface: check clean (undeclared: none, untouched: none)

Step ledger (routine `simplify`):
- [x] 1. `task-registry select --routine simplify` — #453 (already filed; this run's discovery filed nothing new — the build and quality-gate duplicate-rule ids are done, every enforced-prose cue dropped in deep review, the planner persona is out of scope under safe-moves § *Cross-area deduplication*)
- [x] 2. `task-registry claim 453 --routine simplify --apply --approve`
- [x] 3. branch `routine/simplify/453-priority-not-a-selector`
- [x] 4.1 `/make-it-simpler #453` — before-proof recorded; scope re-checked (minor, 1 slice, one file, reproduces at ae1df57); spec with safe-moves § Decisions
- [x] 4.2 `/plan <spec>` — under `/make-it-simpler` § *Overrides*: § Decisions carried, nothing asked, no build prompt
- [x] 4.3 `/build` — the one row above, in place, inline (a one-paragraph prose edit)
- [x] 4.4 `/quality-gate` — Phase 0 clean; one dispatched code-reviewer pass: 1 SHOULD-FIX (manual) on the spec's Edge Cases wording, fixed in wrap-up Bookkeeping and re-reviewed at delta scope; receipt GO 417f0396
- [x] 5. `/wrap-up-session` — `/learn`: no patterns captured; `/memory-maintain` skip: a store sweep would add unrelated churn to a one-simplification PR
