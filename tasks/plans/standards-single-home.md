## Plan: standards-single-home
> Spec: specs/standards-single-home.md
- [ ] standards-single-home <!-- task-id: plan.specs-standards-single-home-md --> ([plan.specs-standards-single-home-md](tasks/details/plan.specs-standards-single-home-md.md))

### Slice 1/4 — Design standards in the lenses
- [x] Design standards in the lenses — the managed block has one Design standards entry, every rule it stated is in a lens file, and `/tdd` and the provider comments cite the lenses

> Dispatched: attempt 1 · gate base 8e7ea84123909a27f9319ee78df7e42236e0e211 · 2026-12-21T20:04:21Z · returned 2026-12-21T20:40:00Z

> Handover: landed b046e54..41c9acf — AGENTS.md Core Principles has one **Design standards** entry naming the two lens files by `<jplugin root>` path; lens-structure gains one-level-per-function, Liskov and Interface Segregation, lens-design gains item 9 (special-case interface); /tdd step 5 and both provider comments cite the lenses
> Do not re-derive: tests/test-standards-single-home.sh holds AC1/AC2 pins (append later ACs before `finish`); test-doc-conventions' split-by-job and D17 pins now point at the structure lens (four ASSERTION_DELETED rewrites); the host's gate-integrity clean-filter fixture fails natively, so run affected tests with TEST_IN_DOCKER=1 TEST_FILE_TIMEOUT=600
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/details/plan.specs-standards-single-home-md.md, tasks/plans/standards-single-home.md (registry bookkeeping)

### Slice 2/4 — Conventions file
- [ ] Conventions file — `project-template/docs/conventions.md` ships empty, the managed block names `docs/conventions.md`, and the reviewer brief reads it

> Dispatched: attempt 1 · gate base d0ca321128b04aa5e35571d2ef09466f98538cb0 · 2026-12-21T20:41:00Z

### Slice 3/4 — Retire the conventions section
- [ ] Retire the conventions section — no skill names the `[CONVENTIONS]` section or describes the project context as holding conventions

### Slice 4/4 — Routing out of build
- [ ] Routing out of build — `/build` has no routing section, `model-routing.md` § *Tiers* holds the cost-policy sentence, and the dispatch sentence and the Pi and Codex pointer sit under *Parallel Dispatch Assessment*
