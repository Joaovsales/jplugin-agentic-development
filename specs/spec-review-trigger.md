---
implementation_paths:
  - .agents/skills/slice/scripts/slice.py
  - .agents/skills/slice/SKILL.md
  - .agents/skills/spec-review/scripts/spec_review.py
  - .agents/skills/spec-review/SKILL.md
  - .agents/skills/plan/SKILL.md
  - .agents/skills/system-design-planning/SKILL.md
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/auto-push/SKILL.md
  - .agents/skills/make-it-simpler/SKILL.md
  - .agents/skills/wrap-up-session/references/routines.md
  - specs/spec-review.md
  - tests/test-slice.sh
  - tests/test-spec-review.sh
  - tests/test-doc-conventions.sh
---

# Spec: when `/spec-review` runs, and proof that it ran

> Origin: "prompt" — follow-up to PR #558 (`/spec-review`): the owner found one review costs about 280k reviewer tokens, too much for every spec, and that nothing checks a required review ran · Designed 2026-12-14 on `claude/elephant-goldfish-jplugin-3d12b8` (PR #558) merged into `claude/bold-gould-07fff7`

## Summary

`slice.py` decides whether a spec needs a `/spec-review`, from the spec, its
§ Build Order and the tree. A review is required for a spec from
`/system-design-planning`, an unattended run, a spec with two or more slices,
slices whose Surfaces span more than one component, or a spec that changes a
contract. Otherwise the review is skipped and the spec carries a visible
`> Review: skipped — <reason>` line. When a review is required, `slice.py
readiness` prints `not ready: review missing` until the spec carries a
`> Review: run <n>` line. The decision not to miss: the gate checks that a
review ran, never that it ran on the current text. There is no hash of the
spec, because review passes over a spec do not converge and a hash would force
a new review on every change request.

## Behavior

`/plan` Step 3.5 and `/system-design-planning` Step 5 no longer run
`/spec-review` on every spec. Each runs, after the first `/slice`:

```bash
python3 <slice skill>/scripts/slice.py review-trigger --spec specs/<feature>.md [--unattended]
```

- **`review: required — <criteria>`**, exit 1: the planner invokes
  `/spec-review specs/<feature>.md` and then re-runs `/slice`, as Step 3.5 and
  Step 5 do today.
- **`review: skipped — <reason>`**, exit 0: `slice.py` has written
  `> Review: skipped — <reason>` as the last line of the blockquote under the
  spec's title. The planner re-runs `/slice` so the page shows the line, and
  goes on to its next step.
- **`review: done — run <n>`**, exit 0: the spec already carries a
  `> Review: run <n> · …` line. Nothing is written and nothing is dispatched.

`slice.py readiness --spec <spec> [--unattended]` computes the same
requirement. When a review is required and the spec carries no
`> Review: run <n>` line, it adds `review missing` after the ids it prints
today, `not ready: D3, review missing` or `not ready: review missing`, and
exits 1. `/slice` forwards its own `--unattended` argument to `readiness`.

The unattended routes — `/yolo`, `/auto-push` and the lane runs of
`routines.md` — pass `--unattended` to `review-trigger` and to `/slice`
(`/make-it-simpler` runs no planner since master #581). A user forces a review at any time by typing `/spec-review`: its
`record` writes a `> Review: run <n>` line over a skipped one.

### The requirement

A review is required when any of these holds; each one that holds is named in
the `required —` list:

| Criterion | Read from | Label |
|---|---|---|
| the spec came from `/system-design-planning` | a `## System design` heading in the spec | `from /system-design-planning` |
| the run is unattended | the `--unattended` argument | `unattended run` |
| the spec has two or more slices | the rows of § Build Order | `<n> slices` |
| the slices' Surfaces span more than one component | every Surface cell, or `implementation_paths` when there is no § Build Order (§ *Components*) | `surfaces span <k> components: <a>, <b>` |
| the spec changes a contract | a non-empty `## Data models`, `## Component contracts` or `## Interfaces` section, or a Surface path that another skill's script imports (§ *Shared scripts*) | `contract change: § <section>` or `contract change: <path> imported by <skill>` |

With none, the reason is `one slice, one component, no contract change,
attended run`.

### Components

A path's component is its first directory segment, except under a container —
`.agents/skills/`, `.claude/skills/`, `skills/`, `packages/`, `apps/`,
`services/` or `src/` — where it is the next directory segment. A file directly
inside a container belongs to the container. Paths under `tests/`, `test/`,
`specs/`, `tasks/` and `docs/`, and files at the repository root, belong to no
component: they follow the code they test or describe. A glob counts by its
literal prefix: `.agents/skills/slice/**` is `slice`, and a glob whose prefix
stops before the component segment, such as `.agents/skills/*/SKILL.md`, counts
as one component per skill directory it matches in the tree.

### Shared scripts

A Surface path under `.agents/skills/<x>/scripts/` is a shared script when a
Python file under another skill's `scripts/` directory names `<x>` in the
cross-skill import idiom this harness uses,
`os.path.join(<dir>, "..", "..", "<x>", "scripts")`. The scan reads the tree as
checked out, and a skill that imports only itself is not counted.

## Inputs

- The spec path (`--spec`), required on both subcommands.
- `--unattended`, optional on both subcommands and on `/slice`.
- The tree, for the shared-script scan and for globs without a literal
  component segment.

## Outputs

- `review-trigger`: one stdout line, `review: required — …`,
  `review: skipped — …` or `review: done — run <n>`; exit 1, 0, 0. On skip, the
  spec's `> Review:` line is written in place, with the spec's own line endings.
- `readiness`: the existing output, with `review missing` appended to the ids
  when the gate refuses for it.
- Exit 2 on either subcommand names an unreadable spec as
  `slice: <spec>:<line>: <reason>` or `slice: <error>`, as `readiness` does today.

## Edge Cases

- **A skipped spec grows.** A change request adds a second slice to a spec that
  carries `> Review: skipped — …`. `readiness` now requires a review: a
  `skipped` line never satisfies a required review, so the stale skip cannot
  pass the gate. The next `review-trigger` prints `required`.
- **A reviewed spec changes.** A spec with `> Review: run 1 · …` takes change
  requests. Neither subcommand asks for a second review; the user types
  `/spec-review` when a change is large enough to doubt the first one, as
  Step 3.5 says today.
- **A review that did not run.** `record` writes `> Review: run <n> · not run —
  <reason>`. That line satisfies `review missing`, and the `RV<run>` row it
  required stays `open`, so `readiness` still prints `not ready: RV<run>`.
- **No § Build Order.** The spec is one slice; components are read from
  `implementation_paths`.
- **No title blockquote.** The skip line is inserted under the title, as
  `record` inserts its run line.
- **A malformed § Build Order or frontmatter.** Exit 2 with the same message
  `slice.py validate` prints; nothing is written.
- **A spec planned before this change.** It carries no `> Review:` line. A
  re-slice of a spec that meets a criterion prints `not ready: review missing`
  until the review runs or the user decides otherwise (D12).
- **`review-trigger` is run twice on a skipped spec.** The second run replaces
  the skip line with the same bytes when the reason is unchanged.

## Interfaces

### `slice.py review-trigger` and `readiness`

- **Path:** `.agents/skills/slice/scripts/slice.py`
- **Hides:** the five criteria, the component rule, the shared-script scan and
  which `> Review:` lines satisfy the gate.
- **Interface:** `slice.py review-trigger --spec <spec> [--unattended]`;
  `slice.py readiness --spec <spec> [--unattended]`.
- **Alternative considered:** a `spec_review.py should-run` subcommand. It lost
  because readiness already lives in `slice.py`, and every planner and
  unattended route reaches that gate through `/slice`.
- **Depth:** one call decides, explains and, on a skip, records the skip; a
  planner never evaluates a threshold itself.

### `spec_review.py` review-line writer

- **Path:** `.agents/skills/spec-review/scripts/spec_review.py`
- **Hides:** where the `> Review:` line goes in a spec, and how an earlier one
  is replaced.
- **Interface:** `with_review_line(text, line) -> str`, the current
  `_with_review_line` made public; `slice.py` imports it through the
  cross-skill idiom.
- **Alternative considered:** a second writer in `slice.py`. It lost because
  two writers of one line drift apart.
- **Depth:** one function owns the line's position for both the run line and
  the skip line.

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|---|---|---|---|---|---|
| R1 | An unattended route forgets `--unattended`, so a one-slice unattended spec skips its review | M | M | the four routes' override rows name the flag, and `test-doc-conventions.sh` asserts each one does; the spec-derived criteria still bind without it | 2 |
| R2 | Most specs in this harness span two skills, so almost every spec still gets a review and the token cost barely falls | M | M | D5's row names the measurement that would show it; the thresholds are first guesses | 1 |
| R3 | The shared-script scan misses an import written another way | M | L | D6 names the idiom; a missed import still meets the component criterion when the importer is in the Surface | 1 |
| R4 | Specs planned before this change stop passing readiness when re-sliced | H | L | the gate names the cause, `review missing`, and D12 records the choice | 1 |

## Build Order

Sizing: 5 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 4: four systems (`plan`, `system-design-planning`, `spec-review`, `specs`) because the two planners' steps and the skill that states when they call it must change in one reviewable step; slice 5: five systems because each unattended route gains one flag on one override row.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Trigger command | `slice.py review-trigger` reads the heading, section, slice-count and `--unattended` criteria, writes the skip line through the now-public `with_review_line`, and reports a done review | `.agents/skills/slice/scripts/slice.py`, `.agents/skills/spec-review/scripts/spec_review.py`, `tests/test-slice.sh`, `tests/test-spec-review.sh` | — | 2, 3, 8 | `bash tests/test-slice.sh && bash tests/test-spec-review.sh` | 4 files · 2 systems · 3 ACs |
| 2 | Component and import rules | the trigger counts components by the container rule and finds Surface scripts another skill imports, and names every criterion that holds | `.agents/skills/slice/scripts/slice.py`, `tests/test-slice.sh` | 1 | 1, 6, 7 | `bash tests/test-slice.sh` | 2 files · 1 system · 3 ACs |
| 3 | Readiness gate | `readiness` appends `review missing` for a required review without a run line, and `/slice` forwards `--unattended` | `.agents/skills/slice/scripts/slice.py`, `.agents/skills/slice/SKILL.md`, `tests/test-slice.sh` | 2 | 4, 5 | `bash tests/test-slice.sh` | 3 files · 1 system · 2 ACs |
| 4 | Planner wiring | `/plan` Step 3.5 and `/system-design-planning` Step 5 call `review-trigger` and review only on `required`; `/spec-review` and `specs/spec-review.md` D5 say so | `.agents/skills/plan/SKILL.md`, `.agents/skills/system-design-planning/SKILL.md`, `.agents/skills/spec-review/SKILL.md`, `specs/spec-review.md`, `tests/test-doc-conventions.sh` | 3 | 9, 11 | `bash tests/test-doc-conventions.sh` | 5 files · 4 systems · 2 ACs |
| 5 | Unattended routes | `/yolo`, `/auto-push`, `/make-it-simpler` and the lane runs pass `--unattended` | `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `.agents/skills/make-it-simpler/SKILL.md`, `.agents/skills/wrap-up-session/references/routines.md`, `tests/test-doc-conventions.sh` | 4 | 10 | `bash tests/test-doc-conventions.sh` | 5 files · 5 systems · 1 AC |

Build prompt:

```
Invoke `/build` for `specs/spec-review-trigger.md`.
Plan: `## Plan: spec-review-trigger` in `tasks/plans/spec-review-trigger.md`, 5 slices, ready set 1.
Files: .agents/skills/slice/scripts/slice.py, .agents/skills/slice/SKILL.md, .agents/skills/spec-review/scripts/spec_review.py, .agents/skills/spec-review/SKILL.md, .agents/skills/plan/SKILL.md, .agents/skills/system-design-planning/SKILL.md, .agents/skills/yolo/SKILL.md, .agents/skills/auto-push/SKILL.md, .agents/skills/make-it-simpler/SKILL.md, .agents/skills/wrap-up-session/references/routines.md, specs/spec-review.md, tests/test-slice.sh, tests/test-spec-review.sh, tests/test-doc-conventions.sh.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: D15 — build on a branch cut from `claude/elephant-goldfish-jplugin-3d12b8` (PR #558) and open the PR against that branch, never master; never merge #558 or enable auto-merge. D9 — no hash of the spec: any `> Review: run <n>` line satisfies the gate. D8 — a `> Review: skipped` line never satisfies a required review. D11 — the skip line is written only through `spec_review.py`'s public `with_review_line`. D3 — the unattended signal is the `--unattended` argument, nothing else. D14 — fetch `claude/elephant-goldfish-jplugin-3d12b8` before editing `specs/spec-review.md` and keep its D7 wording.
```

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| D1 | Where the trigger is computed | `slice.py`, beside the readiness gate, so every planner and unattended route inherits it through `/slice` | user | agreed with the owner while reviewing PR #558 |
| D2 | How a spec from `/system-design-planning` is recognised | a `## System design` heading, which its template requires and `/plan`'s template lacks | assumed | the only data in the spec that tells the two planners apart; wrong when a `/plan` spec adds that heading or the architecture template renames it, and then an `> Origin:` field written by the planner is the signal instead |
| D3 | How an unattended run is known | an explicit `--unattended` argument on `review-trigger`, `readiness` and `/slice`, passed by `/yolo`, `/auto-push` and the lane runs of `routines.md` (`/make-it-simpler` runs no planner since master #581) | assumed | `slice.py` holds no other trace of who is running it; wrong when a route is found running without the flag, and then the routes set an environment variable the harness exports instead |
| D4 | The slice threshold | two or more slices requires a review | user | first guess; wrong when two-slice specs come back from review with no MUST-FIX most of the time, or one-slice specs carry defects the build then finds |
| D5 | The component threshold | more than one component, by the rule in § *Components* | user | first guess; wrong when nearly every spec in this harness spans two skills, so the trigger rarely skips, and then the threshold is three components or a contract-only test |
| D6 | What counts as a contract change | a non-empty `## Data models`, `## Component contracts` or `## Interfaces` section, or a Surface script another skill imports through `os.path.join(<dir>, "..", "..", "<x>", "scripts")` | user | first guess; wrong when a shared script is imported another way, a shell `source` for one, or when a downstream project has no `.agents/skills/` and the scan finds nothing; then the scan reads a declared list instead |
| D7 | How the criteria combine | any one criterion requires a review | user | the owner's list is a disjunction; wrong when one criterion alone, most likely the component count, fires on specs the review then finds clean |
| D8 | What satisfies a required review | a `> Review: run <n>` line, including `not run`, whose `open` `RV<run>` row blocks on its own; a `> Review: skipped` line never does | assumed | a skip written when the spec had one slice must not pass the gate after the spec grows; wrong when users settle on writing skip lines by hand to get past it |
| D9 | Whether the gate is bound to the spec's text | no: any run line satisfies it, however the spec changed afterwards | user | review passes over a spec do not converge, so a hash would force a new review on every change request; wrong when a reviewed spec is rewritten enough that a build fails on a defect a second review would have caught |
| D10 | Whether `readiness` refuses a spec that needs no review and has no `> Review:` line | no; `review-trigger` writes the skip line, and the gate checks only required reviews | user | the owner asked for the gate on required reviews; wrong when skipped specs are found with no skip line, and then a missing line of any kind refuses |
| D11 | Who writes the skip line | `review-trigger`, through `spec_review.py`'s public `with_review_line` | assumed | one writer owns where the `> Review:` line goes; wrong when the import couples the two skills' release cadence enough to matter |
| D12 | Specs planned before this change | the gate applies to them when they are re-sliced; nothing is migrated | assumed | a spec that meets a criterion is the kind the owner wants reviewed; wrong when re-slicing old specs becomes routine, and then a spec with no `> Review:` line and a date before this change is exempt |
| D13 | The visual plan page | `plan_model.py` is unchanged; `review missing` appears in `slice.py`'s output, and the page shows no build prompt because `/slice` writes no prompt fence when the gate refuses | assumed | the page does not know `--unattended`, so it cannot compute the requirement; wrong when a reader trusts the page's Not ready list as complete |
| D14 | The amended row in `specs/spec-review.md` | its D5 reads "A, narrowed by specs/spec-review-trigger.md: both planners call `slice.py review-trigger`", and its D7 keeps the wording it carries when the build starts | assumed | the living spec must state when the review runs now; the build fetches PR #558's branch before editing it, because its D7 is being reworded there |
| D15 | Where this change lands | B) its own PR, based on PR #558's branch `claude/elephant-goldfish-jplugin-3d12b8`, so #558's diff stays apart; merging this PR into #558's branch first is how the fix lands before #558 merges. Rejected: A) further commits on #558's branch, C) its own PR on master after #558 merges | assumed | settled (inferred — the owner has not picked a letter and may reopen it): the owner said "I don't want to merge before working on the fix" and the planning brief said "a separate spec and PR, kept apart from #558"; B is the only option that fits both, and C contradicts the owner's words |

## Acceptance Criteria

- AC1: `slice.py review-trigger --spec <s>` prints `review: required — <labels>` and exits 1 for a spec that meets any criterion of § *The requirement*, naming every criterion that holds with its label.
- AC2: For a spec that meets none and carries no `> Review:` line, `review-trigger` prints `review: skipped — one slice, one component, no contract change, attended run`, exits 0, and the spec's title blockquote ends with `> Review: skipped — one slice, one component, no contract change, attended run`. A second run leaves the file byte-identical.
- AC3: For a spec that carries `> Review: run <n> · …`, `review-trigger` prints `review: done — run <n>`, exits 0 and writes nothing, whatever the criteria say.
- AC4: `slice.py readiness --spec <s>` on a spec that requires a review and carries no `> Review: run` line — none, or a `skipped` one — prints `not ready: review missing` (after any open ids) and exits 1; once `record` writes a run line it no longer names `review missing`.
- AC5: `--unattended` on either subcommand makes a review required for a spec that otherwise skips; `/slice` forwards its `--unattended` to `readiness`.
- AC6: The component rule counts `.agents/skills/slice/**` and `tests/test-slice.sh` as one component, and `.agents/skills/slice/**` with `.agents/skills/plan/SKILL.md` as two.
- AC7: A Surface path under `.agents/skills/task-registry/scripts/` meets the contract criterion, because `slice.py` imports that directory; a path under a skill no other skill imports does not.
- AC8: A spec with a `## System design` heading, or a non-empty `## Interfaces`, `## Data models` or `## Component contracts` section, meets its criterion.
- AC9: `/plan` Step 3.5 and `/system-design-planning` Step 5 run `review-trigger` and invoke `/spec-review` only on `required`; neither says the review runs for every spec. `tests/test-doc-conventions.sh` asserts both.
- AC10: The override rows of `/yolo`, `/auto-push` and the lane-run section of `routines.md` pass `--unattended` (`/make-it-simpler` has run no planner since master #581); `tests/test-doc-conventions.sh` asserts each one.
- AC11: `specs/spec-review.md` D5 names this spec as narrowing when the review runs.

## Implementation Paths

- `.agents/skills/slice/scripts/slice.py` — the `review-trigger` subcommand, the requirement shared with `readiness`, and `--unattended` on both.
- `.agents/skills/slice/SKILL.md` — `/slice` accepts and forwards `--unattended`; Step 5 names `review missing`.
- `.agents/skills/spec-review/scripts/spec_review.py` — `with_review_line` becomes public for `slice.py`.
- `.agents/skills/spec-review/SKILL.md` — states that the planners call it only when `review-trigger` requires it, and that a user may always run it.
- `.agents/skills/plan/SKILL.md` — Step 3.5 runs `review-trigger` before `/spec-review`.
- `.agents/skills/system-design-planning/SKILL.md` — Step 5 does the same.
- `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `.agents/skills/wrap-up-session/references/routines.md` — pass `--unattended`. Slice 5 also edited `.agents/skills/make-it-simpler/SKILL.md`; master #581 then removed the planner path that row overrode.
- `specs/spec-review.md` — D5 amended (D14).
- `tests/test-slice.sh` — AC1 to AC8 against fixture specs.
- `tests/test-spec-review.sh` — `with_review_line` still writes the run line in place of a skip line.
- `tests/test-doc-conventions.sh` — AC9 and AC10.
