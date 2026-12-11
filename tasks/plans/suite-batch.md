## Plan: Run the full suite once for a worker batch
> Spec: specs/suite-batch.md
- [x] Run the full suite once for a worker batch <!-- task-id: plan.specs-suite-batch-md --> ([#523](https://github.com/Joaovsales/jplugin-agentic-development/issues/523))

### Slice 1/1 — Batch suite policy
- [x] Batch suite policy — Worker suite selection and tested coordinator close
  [x] TDD: tests/test-suite-batch.sh § batch — solo and worker modes, green, red and stale integration, and check-only probes (AC 1–3)
  [x] TDD: tests/test-suite-batch.sh § workflows — worker draft, coordinator closure and red-run diagnosis instructions (AC 4)

> Handover: Worker suite policy, draft publication, and coordinator verification with red-run diagnosis landed in this slice.
> Surface: build and wrap-up guidance, the coordinator command, PR adapter, specs, test fixtures and plugin manifest.
