## Plan: routine-agnostic
> Spec: specs/routine-agnostic.md
- [ ] routine-agnostic <!-- task-id: plan.specs-routine-agnostic-md -->

### Slice 1/4 — Remove escalation
- [ ] Remove escalation — `escalate`, `escalation.py` and `/debug`'s unattended escalation owner are gone; an unattended `/debug` that cannot reproduce ends with no PR and a final message

### Slice 2/4 — Remove issue selection and claiming
- [ ] Remove issue selection and claiming — `select`, `selectors`, `claim`, `workflow`, `routines.py`, `lease.py`, the provider claim methods and `[routines]` configuration are gone; `/go #N` matches cues; weekly simplify reads `simplify` issues through § *Reading work*

### Slice 3/4 — Lanes and branches without routines
- [ ] Lanes and branches without routines — lanes carry only `cues` and `ends`, the producer lanes carry cues, `routine_branch.py` knows only the run-stamp form

### Slice 4/4 — Retire routines.md and add the run prompts
- [ ] Retire routines.md and add the run prompts — `routines.md` split into `/sweep`, `/go` and `references/unattended.md`; `issue.md` added, `janitor` named as the weekly verification audit; living specs, `AGENTS.md` and the glossary match; suite green
