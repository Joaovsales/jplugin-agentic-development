## Plan: Queue test runs across worktrees
> Spec: specs/suite-admission-queue.md
- [x] Queue test runs across worktrees <!-- task-id: plan.specs-suite-admission-queue-md --> ([#521](https://github.com/Joaovsales/jplugin-agentic-development/issues/521))

### Slice 1/1 — Admission queue
- [x] Admission queue — Clone-wide slots, bounded waiting, evidence and caller guidance
  [x] TDD: tests/test-cached-suite.sh § admission — queued handoff, memory gate, timeout, claim safety, and green evidence (AC 1–4)
  [x] TDD: tests/test-doc-conventions.sh § cached suite — skills wait on their own test task and recognize exit 3 (AC 5)
> Handover: Queueing, memory admission, claim recovery, and background test guidance landed in this slice.
> Surface: wrapper, workflow, specs, test fixtures and plugin manifest.
