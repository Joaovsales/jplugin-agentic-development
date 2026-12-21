## Plan: resolve-each-wait-once
> Spec: specs/resolve-each-wait-once.md
> Issue: #587

### Slice 1/1 — one-wait-rule
- [x] one-wait-rule — `waiting.md` states the rule once and every waiting skill cites it

> Handover: landed on claude/project-thread-aeocr3 — `.agents/references/waiting.md` is the one wait rule (host notification, else host blocking wait, never an own poll loop; refusal is not a result; a worker never ends its turn on a running job); /build, /debug, /verify-evidence, /wrap-up-session, closure-actions.md and AGENTS.md step 4 cite it; /verify-evidence lost its fixed poll schedule
> Do not re-derive: an earlier version of this plan built `job.py` and a `[WAITING] job <id>` transfer protocol; both were removed at Joao's request (spec D2) because the hosts already provide the wait
> Outcome: verified by tests/test-doc-conventions.sh and the full suite
> Surface: none
