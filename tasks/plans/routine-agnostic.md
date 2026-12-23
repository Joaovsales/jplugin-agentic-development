## Plan: routine-agnostic
> Spec: specs/routine-agnostic.md
- [ ] routine-agnostic <!-- task-id: plan.specs-routine-agnostic-md --> ([plan.specs-routine-agnostic-md](tasks/details/plan.specs-routine-agnostic-md.md))

### Slice 1/4 — Remove escalation
- [x] Remove escalation — `escalate`, `escalation.py`, the hold path in `upsert` and `/debug`'s escalation owner are gone

> Dispatched: attempt 1 · gate base da3e45b53a78fbf116f125508c9b8f76d8bc3ff8 · 2026-12-23T19:49Z · returned 2026-12-23T20:12Z

> Handover: landed 615186c..HEAD — escalate, registry/escalation.py, escalation_label, the held-upsert path (`upsert_task_result`, `UpsertResult`) and /debug's escalation owner are gone; /debug § *Unattended stop* replaces it; three escalation-only test files deleted
> Do not re-derive: gate-integrity needs `tests/expected-failures.txt` named in a slice Surface (added to the spec for every slice); the container's git breaks test-gate-integrity's clean-filter fixture, so slice checks run with `TEST_IN_DOCKER=1` (dockerd started); provider `add_labels` is now dead and goes with slice 2's provider cleanup
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/details/plan.specs-routine-agnostic-md.md, tasks/plans/routine-agnostic.md, specs/routine-agnostic.md
> [AMBIGUITY] The Surface lists `tests/**` but gate-integrity refuses a changed gate file not named literally | options: A) add `tests/expected-failures.txt` to each slice Surface B) leave the rows for a later human edit | picked: A | reason: AC12 requires deleting the rows with their tests, and only rows are removed

### Slice 2/4 — Remove issue selection and claiming
- [ ] Remove issue selection and claiming — `select`, `selectors`, `claim`, `workflow`, `routines.py`, `lease.py`, the provider claim methods and `[routines]` configuration are gone; `/go #N` matches cues; weekly simplify reads `simplify` issues through § *Reading work*

> Dispatched: attempt 1 · gate base 4f0144aa25bb02ed4655ac0b5d24e56b24029bf9 · 2026-12-23T20:14Z · returned 2026-12-23T20:22Z

### Slice 3/4 — No routine branches or prompts
- [ ] No routine branches or prompts — `routine_branch.py`, the `routine/` namespace and `routine-prompts/` are gone; lanes carry only `cues` and `ends`; earlier runs are found by PR title; the pre-push scan keys on `UNATTENDED_SCAN=1` alone

### Slice 4/4 — Retire routines.md
- [ ] Retire routines.md — `routines.md` split into `/sweep`, `/go` and `references/unattended.md`; living specs, `AGENTS.md`, the glossary and the `.claude` skills match; suite green
