## Plan: standards-single-home
> Spec: specs/standards-single-home.md
- [x] standards-single-home <!-- task-id: plan.specs-standards-single-home-md --> ([plan.specs-standards-single-home-md](tasks/details/plan.specs-standards-single-home-md.md))

### Slice 1/4 — Design standards in the lenses
- [x] Design standards in the lenses — the managed block has one Design standards entry, every rule it stated is in a lens file, and `/tdd` and the provider comments cite the lenses

> Dispatched: attempt 1 · gate base 8e7ea84123909a27f9319ee78df7e42236e0e211 · 2026-12-21T20:04:21Z · returned 2026-12-21T20:40:00Z

> Handover: landed b046e54..41c9acf — AGENTS.md Core Principles has one **Design standards** entry naming the two lens files by `<jplugin root>` path; lens-structure gains one-level-per-function, Liskov and Interface Segregation, lens-design gains item 9 (special-case interface); /tdd step 5 and both provider comments cite the lenses
> Do not re-derive: tests/test-standards-single-home.sh holds AC1/AC2 pins (append later ACs before `finish`); test-doc-conventions' split-by-job and D17 pins now point at the structure lens (four ASSERTION_DELETED rewrites); the host's gate-integrity clean-filter fixture fails natively, so run affected tests with TEST_IN_DOCKER=1 TEST_FILE_TIMEOUT=600
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/details/plan.specs-standards-single-home-md.md, tasks/plans/standards-single-home.md (registry bookkeeping)

### Slice 2/4 — Conventions file
- [x] Conventions file — `project-template/docs/conventions.md` ships empty, the managed block names `docs/conventions.md`, and the reviewer brief reads it

> Dispatched: attempt 1 · gate base d0ca321128b04aa5e35571d2ef09466f98538cb0 · 2026-12-21T20:41:00Z · returned 2026-12-21T20:55:00Z

> Handover: landed 41c9acf..d86ce7f — project-template/docs/conventions.md (title, three sentences, entry format in an HTML comment, no entry, no heading); AGENTS.md § Changing Code names docs/conventions.md once; reviewer.md § What you check gains **Project conventions**; README's scaffold list shows the file and says re-run install.sh then git scaffold
> Do not re-derive: AC3/AC4 pins are in tests/test-standards-single-home.sh; AGENTS.md is 15,753 bytes after slices 1-2
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/standards-single-home.md; untouched: tests/test-doc-conventions.sh

### Slice 3/4 — Retire the conventions section
- [x] Retire the conventions section — no skill names the `[CONVENTIONS]` section or describes the project context as holding conventions

> Dispatched: attempt 1 · gate base 386a49c829a5c8e4abaeb5ff5a84cdb84417f2b8 · 2026-12-21T20:50:00Z · returned 2026-12-21T21:05:00Z

> Handover: landed d86ce7f..a0aad81 — /prd's project-context template loses `## [CONVENTIONS]`; /build pre-flight step 5 and the frontend context row, /plan step 2 and /wrap-up-session's spec reconciliation no longer name conventions
> Do not re-derive: AC5 sweep in tests/test-standards-single-home.sh greps .agents for `[CONVENTIONS]`; no test pinned the old section
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/standards-single-home.md; untouched: tests/test-doc-conventions.sh

### Slice 4/4 — Routing out of build
- [x] Routing out of build — `/build` has no routing section, `model-routing.md` § *Tiers* holds the cost-policy sentence, and the dispatch sentence and the Pi and Codex pointer sit under *Parallel Dispatch Assessment*

> Dispatched: attempt 1 · gate base 761b9f3b2d831b17e3ec5e9584c4ed4ce1f28675 · 2026-12-21T21:00:00Z · returned 2026-12-22T16:50:00Z

> Handover: landed a0aad81..9181aff — /build loses § Model Routing and § Claude Code Enhancements; the cost-policy sentence sits under model-routing.md § Tiers; the one-message dispatch sentence and the Pi/Codex pointer sit under § Parallel Dispatch Assessment; § When the evidence stops changing is byte-identical to the base
> Do not re-derive: test-model-tiers now pins the ceiling rule in model-routing.md and drops /build from the planner-floor dispatch loop (it dispatches no adversarial review); master (#600, #604) merged cleanly after this slice, /build is 573 lines and AGENTS.md 15,771 bytes
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/standards-single-home.md; untouched: tests/test-doc-conventions.sh
