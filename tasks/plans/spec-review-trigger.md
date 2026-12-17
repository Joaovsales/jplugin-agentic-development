## Plan: spec-review-trigger
> Spec: specs/spec-review-trigger.md
- [ ] spec-review-trigger <!-- task-id: plan.specs-spec-review-trigger-md --> ([#573](https://github.com/Joaovsales/jplugin-agentic-development/issues/573))

### Slice 1/10 — Trigger command
- [x] Trigger command — `slice.py review-trigger` reads the heading, section, slice-count and `--unattended` criteria, writes the skip line through the now-public `with_review_line`, and reports a done review

> Handover: landed 4e515496..80e771c1 — `slice.py review-trigger --spec <s> [--unattended]` prints `review: required|skipped|done — …` (exit 1/0/0, 2 unreadable); `review_criteria(spec, unattended)` and `review_run(spec)` hold the requirement; the skip line goes through `spec_review.with_review_line`, imported lazily via the cross-skill idiom with `sys.dont_write_bytecode` set first
> Do not re-derive: a `> Review: skipped` line is no run (D8) — `review_run` matches only `> Review: run <n>`; done wins over required; CRLF specs keep CRLF because the file is read and written with `newline=""`; on Windows a Python `print` emits `\r\n`, so test probes strip `\r`
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none (gate integrity: clean). Outcome from a fresh Linux clone under WSL; the Windows run of the same command exited 1 on 26 failures, every one also in the base 7bac4656 baseline (`comm -23` empty)

> Dispatched: attempt 1 · gate base d68d7550 · 2026-12-14T14:46Z · returned 2026-12-14T15:29Z

### Slice 2/10 — Component and import rules
- [x] Component and import rules — the trigger counts components by the container rule and finds Surface scripts another skill imports, and names every criterion that holds

> Handover: landed 305449bb — `path_components(pattern, tree)` applies § Components (containers `.agents/skills`, `.claude/skills`, `skills`, `packages`, `apps`, `services`, `src`; `tests`/`test`/`specs`/`tasks`/`docs` and root files belong to none; a glob segment expands against the tree); `_cross_skill_importers(tree)` scans `.agents/skills/*/scripts/**/*.py` once for the `"..", "..", "<x>", "scripts"` idiom
> Do not re-derive: the tree is the working directory, as `check` reads it, so fixture tests `cd` into a fixture tree; labels come in table order — planner, unattended, slices, components, § sections, shared paths
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none (gate integrity: clean). Linux clone under WSL, as slice 1

> Dispatched: attempt 1 · gate base 77f22d28 · 2026-12-14T15:29Z · returned 2026-12-14T15:29Z

### Slice 3/10 — Readiness gate
- [x] Readiness gate — `readiness` appends `review missing` for a required review without a run line, and `/slice` forwards `--unattended`

> Handover: landed a88d6f1b — `readiness --spec <s> [--unattended]` appends `review missing` after the open ids when `review_criteria` holds and `review_run` is None; `/slice` Step 5 runs `slice.py readiness --spec specs/<feature>.md [--unattended]` and documents `review missing`; the visual plan page is unchanged (D13)
> Do not re-derive: readiness now reads the frontmatter or § Build Order too, so a spec with neither exits 2; the readiness fixtures in tests/test-slice.sh carry a `> Review: run 1` line by default so their decision checks stay about decisions
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tests/test-plan-render.sh — its `full.md` readiness expectation now ends `, review missing` (3 slices, `## System design`); gate integrity: ASSERTION_DELETED tests/test-plan-render.sh:341, the replaced expectation

> Dispatched: attempt 1 · gate base cbb561d5 · 2026-12-14T15:29Z · returned 2026-12-14T15:48Z

> [SURFACE] +tests/test-plan-render.sh | reason: its full.md fixture requires a review, so `slice.py readiness` now names `review missing` after the page's ids (D13)

### Slice 4/10 — Planner wiring
- [x] Planner wiring — `/plan` Step 3.5 and `/system-design-planning` Step 5 call `review-trigger` and review only on `required`; `/spec-review` and `specs/spec-review.md` D5 say so

> Handover: landed fa5d1707 (after merging #558's head ef14e635 as abec87ff) — both planners run `slice.py review-trigger` after their first `/slice` and `Invoke /spec-review … on required`; `/spec-review` § Overview states when it runs and that a user may run it on any spec; `specs/spec-review.md` D5 reads "A, narrowed by specs/spec-review-trigger.md: both planners call `slice.py review-trigger`", D7 untouched
> Do not re-derive: tests/test-doc-conventions.sh pins `Invoke \`/spec-review specs/` (capital I) and forbids "for every spec" in both step bodies; `/system-design-planning` specs always carry `## System design`, so its trigger always prints required
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: ASSERTION_DELETED tests/test-doc-conventions.sh:1183, the "for every spec" pin AC9 inverts

> Dispatched: attempt 1 · gate base a0437d4e · 2026-12-14T15:49Z · returned 2026-12-14T16:17Z

### Slice 5/10 — Unattended routes
- [x] Unattended routes — `/yolo`, `/auto-push`, `/make-it-simpler` and the lane runs pass `--unattended`

> Handover: landed eca5d94a — `/yolo` Phase A Step 3/3.5 rows, `/auto-push` Phase A, `/make-it-simpler` § Overrides (unattended runs only) and routines.md's ownerless lane bullet each name `/slice specs/<feature>.md --unattended` and `slice.py review-trigger --spec specs/<feature>.md --unattended`; tests/test-doc-conventions.sh asserts both strings in each of the four bodies
> Do not re-derive: the quality-gate review later (132e8ddb) made `/yolo` say that `done` dispatches nothing; an interactive `/make-it-simpler` run passes no flag
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none (gate integrity: clean). First Linux attempt failed only on tests/test-routine-selectors.sh's 300 s per-file timeout under load; re-run with TEST_FILE_TIMEOUT=1500, all 16 files green

> Dispatched: attempt 1 · gate base 8586a8a3 · 2026-12-14T16:17Z · returned 2026-12-14T16:22Z

### Slice 6/10 — Review hash and status
- [ ] Review hash and status — `plan_model.review_sha256` hashes the spec without the review line, § Build Order and `RV` rows; `plan_model.review_status` parses every line form, `waived` included; `record` stamps `spec <hash>` on the line and the record, and `review_line` reads through `plan_model`

### Slice 7/10 — Not-run and stale in the gate
- [ ] Not-run and stale in the gate — `review-trigger` and `readiness` read `review_status`: a `not run` line is never done, a stale review is labelled attended and refused unattended (`review stale`); `REVIEW_RUN_RE` goes

### Slice 8/10 — Owner waiver
- [ ] Owner waiver — `spec_review.py waive` writes the waived line; the trigger prints `review: waived` attended and refuses it unattended

### Slice 9/10 — Page review status
- [ ] Page review status — the plan page header shows the review status, naming both hashes for a review of an earlier version

### Slice 10/10 — Waiver and grammar in the docs
- [ ] Waiver and grammar in the docs — `/spec-review`, `/slice` and `specs/spec-review.md` state that `not run` never satisfies the gate, that B is the owner's waiver, the `spec <hash>` grammar and `review stale`
