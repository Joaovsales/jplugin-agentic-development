---
routine: consumer
selects: enhancement, documentation
cues: enhancement, documentation, add, change, support, new behaviour
ends: ready PR
---
# Lane: improve

Runs when an issue carries an `enhancement` or `documentation` label, or the
goal asks to add, change, or support new behaviour.

1. Choose the spec route for <ref> by AGENTS.md § *Workflow* step 1: on an interactive run, a small change that step exempts is edited in place, and steps 2 and 3 keep their rows with ` — skip: small change, no spec`; an open design is step 2's approaches round (`/plan` Step 1), `/system-design-planning` instead of step 2 when the change crosses a component boundary, changes a persisted data model, or changes an external contract; otherwise straight to step 2. Either planner crosses the handover as `<this skill>/../wrap-up-session/references/routines.md` § *Crossing the plan handover* says. Skip when the issue already links a merged spec
2. `/plan <ref>` — write or extend the spec and the task breakdown; the handover is crossed as `<this skill>/../wrap-up-session/references/routines.md` § *Crossing the plan handover* says. Kept with ` — skip: spec written by /system-design-planning` when step 1 took that route
3. `/build` — each slice closes on a passing test per acceptance criterion — **non-skippable**, except on step 1's small-change route, which has no plan to build
4. `/quality-gate` — runs inside the build's Phase 3, or on its own on the small-change route; the row records where it ran — **non-skippable**
5. `/wrap-up-session` — checks the quality receipt, tests, commit, push, and the pull request — **non-skippable**

## Reply

The spec route taken, the acceptance criteria verified, and the PR URL.
