## Plan: spec-review
> Spec: specs/spec-review.md
- [ ] spec-review <!-- task-id: plan.specs-spec-review-md --> ([#555](https://github.com/Joaovsales/jplugin-agentic-development/issues/555))

### Slice 1/7 — Lens set argument
- [x] Lens set argument — `review_evidence.py` checks the output contract for any lens set and reports each finding's number, four axes and lens; `/quality-gate` behaves as before.

> Dispatched: attempt 1 · gate base 826d5052cfadf594acdfc2669527c65749a29b45 · 2026-12-11T15:10Z · returned 2026-12-11T15:46Z

> Handover: landed 0848c88..03acdbb — `review_evidence.py` takes the lens set as an argument: `verify_review(review, nonce, unresolved, lenses=LENSES)` and the new `review_findings(text, lenses)`, which returns `{number, severity, confidence, autofix_class, owner, lens}` per finding
> Do not re-derive: the lens-line and lens-tag patterns are built per lens set by `_lens_patterns` (cached); `_review_contract` now returns `(counts, [(number, lens, first line)])`; a finding tagged with a lens outside the set is refused as untagged; `receipt.py` is untouched and calls `verify_review` with the five-lens default; on this Windows host `tests/test-quality-receipt.sh` fails 75 cases identically on the unmodified base (`output: no such file` fixture paths), so its green verdict comes from a fresh WSL Linux clone of the commit
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: only sibling slices' files (slices 2 and 3 commit on the same base); untouched: none; gate integrity: clean

### Slice 2/7 — Record script
- [x] Record script — `spec_review.py` numbers a run, mints its nonce pair, checks a review and writes the record and the `> Review:` line, and the skill file shows the record's layout.

> Dispatched: attempt 1 · gate base 826d5052cfadf594acdfc2669527c65749a29b45 · 2026-12-11T15:12Z · returned 2026-12-11T15:46Z

> Handover: landed 03acdbb..2889c4c — `.agents/skills/spec-review/scripts/spec_review.py` (`begin`, `findings`, `record`), a first `SKILL.md` (frontmatter, § The script, § Review record), the README row and `tests/test-spec-review.sh` (both § Decisions shapes, one fixture per illegal state)
> Do not re-derive: state lives at `<git common dir>/spec-reviews/<branch>-<sha256(normcase(abspath spec))[:16]>.json`; `record` refuses unless the skill wrote the `RV<run>-<n>`/`RV<run>` rows after `begin` (a row written before `begin` raises the run number); refusal messages all start `spec-review refused:`; the summary pluralises `finding`; a `|` in a declined basis is escaped `\|`; the spec's line endings are preserved
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: only sibling slices' files; untouched: none; gate integrity: clean

### Slice 3/7 — Record exclusion
- [x] Record exclusion — Spec reconciliation never collects a review record as a spec.

> Dispatched: attempt 1 · gate base 826d5052cfadf594acdfc2669527c65749a29b45 · 2026-12-11T15:20Z · returned 2026-12-11T15:45Z

> Handover: landed 0848c88..63b0c06 — `spec-reconcile.py` `_spec_files` skips `*.review.md`; the discovery fixture carries `specs/alpha.review.md` whose report quotes a Files Likely Involved section
> Do not re-derive: the exclusion is by file-name suffix in `_spec_files`, the one collector every discovery path reads
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: only sibling slices' files; untouched: none; gate integrity: clean

### Slice 4/7 — Lenses and review skill
- [x] Lenses and review skill — The four lens files exist and `/spec-review` dispatches `critic` once, answers every finding and records the run.

> Dispatched: attempt 1 · gate base 826d5052cfadf594acdfc2669527c65749a29b45 · 2026-12-11T19:10Z · returned 2026-12-11T19:40Z

> Handover: landed 2889c4c..dcd98c3 — four lens files under `.agents/skills/spec-review/references/` (adapted from upstream's comprehension, zoom_out and implementation_readiness agents and its two document standards; design is local, built on `review-card.md`) and the full `SKILL.md`: § Order (eight numbered steps), § Closing lines, § The reviewer prompt, § The output contract, § The outcome file, § Answering a finding, § A review that did not run, § Gate rows, § The script, § Review record
> Do not re-derive: the overview already calls the reviewer a **goldfish** (AC14's use); `tests/test-spec-review.sh` pins the skill's wording by flattened prose (`assert_contains "$SK"`), so a reflow is safe but a reword is not; `skills/spec-review/SKILL.md` is now in `DISPATCH_SITE_FILES` (`tests/test-review-context.sh`) and `spec-review` in test-model-tiers § 8 and § 10; slice 2's commit named `quality-gate/scripts/review_evidence.py` without its `.agents/skills/` prefix, which `tests/test-skill-references.sh` refuses — fixed here
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: clean

### Slice 5/7 — Planner wiring
- [x] Planner wiring — `/plan` Step 3.5 and `/system-design-planning` Step 5 invoke the skill and re-run `/slice`, and the build session's live run on a copy of this spec is logged.

> Handover: landed 86a9b1d..2a6566f — `/plan` § 3.5 Review the Spec and `/system-design-planning` § 5 Spec review invoke `/spec-review` on every spec and re-run `/slice` (Step 3 / Step 3.5); a refusal ends the step, a `not ready:` line replaces the build prompt and the user names option A or B, a settled `RV` row is a change request read from the record's report, one review per planning session; the design skill dispatches no reviewer itself and keeps its Review status line for the human review; `tests/test-doc-conventions.sh` § /spec-review wiring (AC9, AC10); `skills/system-design-planning/SKILL.md` left `DISPATCH_SITE_FILES`; AC11 walkthrough in `tasks/e2e-log.md`
> Do not re-derive: AC11 ran on `<scratchpad>/ac11/specs/spec-review.md` (run 1, 8 findings — 4 applied, 3 declined, 1 open, `not ready: RV1-1`, paraphrase matches); `/slice` was not re-run on the copy because it would write a second plan block into this `tasks/todo.md`; findings 3 (not ready shown in Steps 4/6 and 7) and 4 (a spec outside `specs/` adds its record's path to the boundary) were applied to the real skills too; the open finding 1 (D7 and § Summary say a finding put to the user blocks, D7's row says only MUST-FIX) and the declined 5 and 6 go to the owner in the PR body
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: `.agents/skills/spec-review/SKILL.md` and `tests/test-spec-review.sh` (finding 4's boundary sentence and its pin), `tasks/e2e-log.md` (AC11 requires the walkthrough there) — `[SURFACE] +tasks/e2e-log.md`; untouched: none; gate integrity: clean

### Slice 6/7 — Unattended callers
- [x] Unattended callers — No caller crosses a `not ready:` line, and the three callers that build in place say so.

> Handover: landed 2a6566f..d1de174 — `routines.md` § Crossing the plan handover gains **No caller crosses a `not ready:` line.** (attended runs put the rows to the user, unattended ones build nothing and report the line, no override answers an `RV` row); `/yolo` Step 1 never answers an `RV` row and a new Step 3.5 row halts the loop with `## HALT — not ready: <ids>`; `/auto-push` asks no `y` while `/slice` prints `not ready:`; `/make-it-simpler`'s Step 6 override builds nothing on it; pins in `tests/test-doc-conventions.sh` § spec-review: unattended callers (AC12)
> Do not re-derive: the ownerless lane runs (`improve`, `refactor`, `babysit`) carry no override of their own, so the routines.md sentence is their whole rule; each skill points at `.agents/skills/wrap-up-session/references/routines.md` § *Crossing the plan handover* by its full path
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: none; untouched: none; gate integrity: clean

### Slice 7/7 — Attribution
- [x] Attribution — The upstream revision, the adapted files and the Apache-2.0 notice are recorded, and the glossary defines the two new terms.

> Dispatched: attempt 1 · gate base 826d5052cfadf594acdfc2669527c65749a29b45 · 2026-12-11T19:55Z · returned 2026-12-11T20:20Z

> Handover: landed dcd98c3..86a9b1d — `THIRD_PARTY_NOTICES.md` § Elephant-Goldfish Model (six source links at 70406c4, "modified", the Apache-2.0 notice), the `elephant-goldfish-model` source in `.github/upstreams.json` (five adapted paths plus `LICENSE`), `SKILL.md` § Provenance (**Upstream's:** / **Local:**), and the **goldfish** and **review record** entries in `tasks/concepts.md` § Project vocabulary
> Do not re-derive: upstream has no NOTICE file, so the notice carries the Apache-2.0 licence statement; the upstream `main` tip has moved past the baseline (68238d8 on 2026-12-11), which `tests/test-upstream-drift.sh` reports as drift only in its network mode; the glossary order check in `tests/test-spec-review.sh` is `sort -f` under the `LC_ALL=C` that `tests/lib.sh` exports (a per-file `LC_ALL` trips the suite-wide invariant in `tests/test-lib.sh`; fixed in 201c81f); a skill path must be repository-qualified (`.agents/skills/...`) or `tests/test-skill-references.sh` refuses it
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none; gate integrity: clean
