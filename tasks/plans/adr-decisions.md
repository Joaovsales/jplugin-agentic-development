## Plan: adr-decisions
> Spec: specs/adr-decisions.md
> Issue: #463

### Slice 1/3 — One Decisions table
- [x] One Decisions table — `/plan`, `/system-design-planning` and `/spec-review` write one § Decisions shape with an ADR column

> Dispatched: attempt 1 · gate base 0a51bd82fac61975fa248c37b6a5fca15a521e32 · 2026-12-23T18:38:42Z · returned 2026-12-23T19:05:00Z

> Handover: landed d4178be — the six-column table in /plan, the SDP SKILL.md row and template, /spec-review gate rows; tests/test-adr-decisions.sh AC1–AC3
> Do not re-derive: `plan_sections.parse_decisions` already reads the new header (title Question, chosen Decision, status from Source); no parser change was needed, so AC2's test passed on first run
> Outcome: agent_result=True verification_result=False slice_result=False VERIFICATION_FAILED — the one failing assertion is tests/test-gate-integrity.sh "clean filter fixture: git diff sees no change", which fails the same way on untouched origin/master 2ae6d12 in this container (git 2.43) and passes in CI on 2ae6d12 (owner environment); every other test file passes
> Surface: slices were built in one tree and verified together; `check` reports cumulative paths, nothing outside the union of the three surfaces

### Slice 2/3 — ADRs reach the store
- [x] ADRs reach the store — wrap-up writes ADR-marked rows to `tasks/solutions/architecture/`, planners grep ADRs first, "ADR" is the one name

> Handover: landed 756b777 — spec-reconcile.md § Write the ADRs, store README writer line, ADR glossary entry, ADR grep in /plan Step 0 and SDP recon, D8 rewording
> Do not re-derive: cite `/learn` § *4. Score Overlap Before Writing* with its number, or tests/test-citations.sh fails
> Outcome: agent_result=True verification_result=False slice_result=False VERIFICATION_FAILED — the one failing assertion is tests/test-gate-integrity.sh "clean filter fixture: git diff sees no change", which fails the same way on untouched origin/master 2ae6d12 in this container (git 2.43) and passes in CI on 2ae6d12 (owner environment); every other test file passes
> Surface: none beyond the declared surface

### Slice 3/3 — Retire /brainstorm
- [x] Retire /brainstorm — skill and domain layer deleted, pointers repointed, `/plan` Step 1 through `/grilling` with the approaches round, plugin version bumped

> Handover: landed 003c5f4..HEAD — skill deleted, pointers repointed, /plan Step 1 through /grilling with the approaches round, /learn reads the spec, plugin 1.8.101
> Do not re-derive: the session-recap fixture's unrouted skill is now `diagram` (session id s-diagram) and its expected-failures row follows; the deleted assertions are the ones that pinned the retired skill's own text
> Outcome: agent_result=True verification_result=False slice_result=False VERIFICATION_FAILED — the one failing assertion is tests/test-gate-integrity.sh "clean filter fixture: git diff sees no change", which fails the same way on untouched origin/master 2ae6d12 in this container (git 2.43) and passes in CI on 2ae6d12 (owner environment); every other test file passes
> Surface: none beyond the declared surface
