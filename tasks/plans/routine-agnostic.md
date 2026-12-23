## Plan: routine-agnostic
> Spec: specs/routine-agnostic.md
- [ ] routine-agnostic <!-- task-id: plan.specs-routine-agnostic-md --> ([plan.specs-routine-agnostic-md](tasks/details/plan.specs-routine-agnostic-md.md))

### Slice 1/4 — Remove escalation
- [ ] Remove escalation — `escalate`, `escalation.py`, the hold path in `upsert` and `/debug`'s escalation owner are gone

> Dispatched: attempt 1 · gate base da3e45b53a78fbf116f125508c9b8f76d8bc3ff8 · 2026-12-23T19:49Z · returned 2026-12-23T20:12Z

### Slice 2/4 — Remove issue selection and claiming
- [ ] Remove issue selection and claiming — `select`, `selectors`, `claim`, `workflow`, `routines.py`, `lease.py`, the provider claim methods and `[routines]` configuration are gone; `/go #N` matches cues; weekly simplify reads `simplify` issues through § *Reading work*

### Slice 3/4 — No routine branches or prompts
- [ ] No routine branches or prompts — `routine_branch.py`, the `routine/` namespace and `routine-prompts/` are gone; lanes carry only `cues` and `ends`; earlier runs are found by PR title; the pre-push scan keys on `UNATTENDED_SCAN=1` alone

### Slice 4/4 — Retire routines.md
- [ ] Retire routines.md — `routines.md` split into `/sweep`, `/go` and `references/unattended.md`; living specs, `AGENTS.md`, the glossary and the `.claude` skills match; suite green
