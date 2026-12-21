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
  - .agents/skills/visual-plan/scripts/plan_model.py
  - .agents/skills/visual-plan/scripts/plan_page.py
  - specs/spec-review.md
  - tests/test-slice.sh
  - tests/test-spec-review.sh
  - tests/test-doc-conventions.sh
  - tests/test-plan-render.sh
---

# Spec: when `/spec-review` runs, and proof that it ran

> Origin: "prompt" — follow-up to PR #558 (`/spec-review`): the owner found one review costs about 280k reviewer tokens, too much for every spec, and that nothing checks a required review ran · Designed 2026-12-14 on `claude/elephant-goldfish-jplugin-3d12b8` (PR #558) merged into `claude/bold-gould-07fff7`
> Review: run 1 · 4 findings — 4 applied, 0 declined, 0 open · spec-review-trigger.review.md

## Summary

`slice.py` decides whether a spec needs a `/spec-review`, from the spec, its
§ Build Order and the tree. A review is required for a spec from
`/system-design-planning`, an unattended run, a spec with two or more slices,
slices whose Surfaces span more than one component, or a spec that changes a
contract. Otherwise the review is skipped and the spec carries a visible
`> Review: skipped — <reason>` line. When a review is required, `slice.py
readiness` prints `not ready: review missing` until the spec carries a
`> Review: run <n>` line for a review that ran. A `not run` line is no review;
only the owner's explicit waiver lets an attended build go ahead without one.
Every review line carries the 12-character hash of the spec version the review
settled. That version is the text `record` reads, after the author's answers
to the findings, not the text the reviewer read before them.
When the spec changes afterwards, the review stays linked but reads as "of an
earlier version", naming both hashes. An attended run is only told this. An
unattended run refuses, as it does on a missing review. The hash leaves out
what the workflow itself rewrites after a review: the `> Review:` line, the
whole § Build Order and the review's own `RV` rows.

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
- **`review: done — run <n> at <hash>`**, exit 0: the spec carries a line for
  a review that ran, and its hash is the spec's current review hash. Nothing is
  written and nothing is dispatched.
- **`review: done — run <n>, of an earlier version: reviewed <old>, spec now
  <new>`**, exit 0, on an attended run whose review read an earlier version. A
  line recorded before this change carries no hash and reads `reviewed version
  not recorded` in place of `reviewed <old>`. Nothing is dispatched. The user
  decides whether the change is large enough to type `/spec-review` again.
- **`review: waived — run <n> did not run; owner waiver: <words>`**, exit 0, on
  an attended run whose last review did not run and whose owner waived it
  (§ *Waiver*).

On an unattended run, a stale review and a waiver both count as no review. The
output is `review: required — <labels>` with one more label: `run <n> reviewed
an earlier version: reviewed <old>, spec now <new>` or `run <n> did not run
(a waiver does not count unattended)`. It exits 1. A `not run` line without a
waiver is never `done` on any run. While a criterion holds, it prints
`review: required — <labels>, run <n> did not run` and exits 1.

`slice.py readiness --spec <spec> [--unattended]` computes the same
requirement and reads the same status. When a review is required, it adds
`review missing` after the ids it prints today. That happens when the spec
carries no review line, a `skipped` line, a `not run` line without a waiver,
or, with `--unattended`, a waived one. It adds `review stale` instead when
`--unattended` is given and the review read an earlier version or recorded
none. The output is `not ready: D3, review missing`, or
`not ready: RV2, review missing` for a review that did not run, and the exit
is 1. An attended run with a stale review passes readiness. `review-trigger`
and the plan page label it. `/slice` forwards its own `--unattended` argument
to `readiness`.

### The review line and its hash

`spec_review.py record` writes the line in one of two forms:

- `> Review: run <n> · <k> findings — <a> applied, <d> declined, <o> open · spec <hash> · <record file>`
- `> Review: run <n> · not run — <reason> · spec <hash> · <record file>`

It also writes `· spec <hash>` at the end of the record's `> Run:` line. The
record stays the file the line names; a later run writes a new line and a new
record.

`record` computes `<hash>` from the spec as it reads it, after `/spec-review`
Steps 5 and 7 have edited it for the paraphrases and the applied findings.
`begin` stores no hash. The review vouches for the text it settled: the
reviewer's reading plus the author's answers to it. A fix the author applied
therefore never makes the review stale. `<hash>` is the first 12 characters of
`plan_model.spec_sha256`, the scheme the plan page shows. It is applied to the
spec text with three things removed:

- the `> Review:` line of the blockquote under the title;
- the whole `## Build Order` section, from its heading up to the next `## `
  heading, which includes the `Build prompt:` fence;
- every § Decisions row whose id is `RV<n>` or `RV<n>-<m>`.

`/slice` rewrites § Build Order on every re-run, and the user settles a
review's own rows after `record`, so neither ever makes a review stale.
`plan_model.review_sha256(text)` computes this hash, and
`plan_render.py --hash` is unchanged.

### Waiver

`/spec-review`'s `RV<run>` row for a review that did not run keeps the option
"B) build without a review". It is the owner's waiver. Settling the row on B
does not satisfy the gate by itself. The waiver is
`spec_review.py waive <spec> --words "<the owner's words>"`, which refuses
unless all of these hold:

- the spec's line is `not run`;
- its `RV<run>` row is settled on B. `waive` reads the row through
  `plan_model`'s § Decisions parse. The row's status must be settled, and its
  chosen cell must match `^B\b` after leading whitespace is stripped: `B`, or
  `B) build without a review`. The chosen cell is `Decision` in a
  `/plan`-format table and `Recommended` in an architecture-format table. A
  settled row whose chosen cell still lists both options, `A) … , B) …`, is
  refused with `spec-review refused: RV<run> is settled but does not choose B —
  replace its Decision cell with B`;
- `--words` is non-empty.

It then rewrites the line as
`> Review: run <n> · waived — <words> · not run — <reason> · spec <hash> · <record file>`
and appends the same `waived — <words>` to the record's `> Run:` line. The
words are the owner's own, typed in chat. `/spec-review` runs `waive` only on
them, and no unattended route calls it.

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

- `review-trigger`: one stdout line, `review: required — …` (exit 1),
  `review: skipped — …`, `review: done — …` or `review: waived — …` (exit 0).
  On skip, the spec's `> Review:` line is written in place, with the spec's own
  line endings.
- `readiness`: the existing output, with `review missing` or `review stale`
  appended to the ids when the gate refuses for it.
- `spec_review.py record`: the review line and the record, each stamped
  `spec <hash>`. `spec_review.py waive`: the waived line and the record's
  `> Run:` line.
- The plan page: a review status in its header. It shows `not reviewed`,
  `review skipped`, `run <n> did not run`, `run <n> waived by the owner`,
  `reviewed run <n> at <hash>`, or `run <n> reviewed an earlier version
  (<old> → <new>)`, read from the spec alone.
- Exit 2 on either subcommand names an unreadable spec as
  `slice: <spec>:<line>: <reason>` or `slice: <error>`, as `readiness` does today.

## Edge Cases

- **A skipped spec grows.** A change request adds a second slice to a spec that
  carries `> Review: skipped — …`. `readiness` now requires a review: a
  `skipped` line never satisfies a required review, so the stale skip cannot
  pass the gate. The next `review-trigger` prints `required`.
- **A reviewed spec changes.** A spec with `> Review: run 1 · … · spec <old>`
  takes a change request. The review stays linked, and the trigger and the page
  name both hashes. An attended run goes on, and the user types `/spec-review`
  when the change is large enough to doubt the first review. An unattended run
  prints `review stale` and stops.
- **The planner re-runs `/slice` after `record`.** `/slice` rewrites
  § Build Order and writes the build-prompt fence. Neither is hashed, so the
  review stays fresh. The same holds when the user settles an `RV` row.
- **A review that did not run.** `record` writes `> Review: run <n> · not run —
  <reason> · spec <hash>`. Readiness prints `not ready: RV<run>, review
  missing`. Settling `RV<run>` on A and running `/spec-review` again replaces
  the line. Settling it on B and running `waive` lets an attended build go
  ahead; an unattended one still refuses.
- **A not-run line on a spec that needs no review.** The user forced a review
  and it failed. The trigger keeps the line, prints `review: skipped — <reason>
  (run <n> did not run)` and exits 0. The open `RV<run>` row still blocks
  readiness until it is settled.
- **A line recorded before this change.** It has no `spec <hash>`. It counts as
  a review that ran, of an unrecorded version: an attended run reads it as of
  an earlier version, and an unattended run prints `review stale`.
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

### `plan_model` review status

- **Path:** `.agents/skills/visual-plan/scripts/plan_model.py`
- **Hides:** the review line's grammar, which version of the spec is hashed and
  how a stale review is told from a fresh one.
- **Interface:** `review_sha256(text) -> str`, 12 characters, and
  `review_status(text) -> ReviewStatus`. A `ReviewStatus` holds `kind` (`none`,
  `skipped`, `not_run`, `waived`, `reviewed`), `run`, `reviewed_hash` (None
  when unrecorded), `current_hash`, `stale`, `words` and `label`.
- **Alternative considered:** the grammar in `spec_review.py`, beside its
  writer. It lost because the plan page needs the status too, and the visual
  plan skill importing `spec_review` would make the two skills import each
  other. `spec_review.py` and `slice.py` import `plan_model` already, or
  through the same cross-skill idiom.
- **Depth:** one call answers "what review does this spec carry, and is it of
  this version" for the trigger, readiness, `record`, `waive` and the page.
  `spec_review.py` reads the line through it and keeps no reader of its own,
  and `slice.py`'s `REVIEW_RUN_RE` goes away. A waiver keeps the `spec <hash>`
  of the run it waives, so a waiver given for an earlier version is labelled
  as one on the trigger and the page, and still passes an attended run.

### `spec_review.py waive`

- **Path:** `.agents/skills/spec-review/scripts/spec_review.py`
- **Hides:** the waiver's preconditions and the waived line's shape.
- **Interface:** `spec_review.py waive <spec> --words "<owner's words>"`.
- **Alternative considered:** reading a `B` in the `RV<run>` row as the waiver.
  It lost because a settled row does not show on the line, so the page and the
  trigger would have to parse § Decisions to tell a waiver from a gap.
- **Depth:** one command turns a settled `B` into a line that reads as a
  waiver everywhere.

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|---|---|---|---|---|---|
| R1 | An unattended route forgets `--unattended`, so a one-slice unattended spec skips its review | M | M | the four routes' override rows name the flag, and `test-doc-conventions.sh` asserts each one does; the spec-derived criteria still bind without it | 2 |
| R2 | Most specs in this harness span two skills, so almost every spec still gets a review and the token cost barely falls | M | M | D5's row names the measurement that would show it; the thresholds are first guesses | 1 |
| R3 | The shared-script scan misses an import written another way | M | L | D6 names the idiom; a missed import still meets the component criterion when the importer is in the Surface | 1 |
| R4 | Specs planned before this change stop passing readiness when re-sliced | H | L | the gate names the cause, `review missing`, and D12 records the choice | 1 |
| R5 | A workflow write that the hash does not leave out makes every review stale the moment `record` returns | M | H | D16 lists what is left out; a test runs `record`, rewrites § Build Order and the prompt fence as `/slice` does, settles an `RV` row, then requires `review: done — run <n> at <hash>` and a clean `readiness --unattended` | 6 |
| R6 | Unattended loops stop more often, because any change request after a review now refuses there | M | M | D17 is `assumed` so the owner can flip it; the refusal names both hashes | 7 |

## Build Order

Sizing: 10 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 4: four systems (`plan`, `system-design-planning`, `spec-review`, `specs`) because the two planners' steps and the skill that states when they call it must change in one reviewable step; slice 5: five systems because each unattended route gains one flag on one override row; slice 7: four ACs (3, 4, 14, 15) because they are four outputs of one status switch in `slice.py`, and splitting it would leave the switch half-built between slices; slice 10: three systems (`spec-review`, `slice`, `specs`) because the waiver and the line grammar must read the same in the skill that runs it, the skill that gates on it and the living spec.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Trigger command | `slice.py review-trigger` reads the heading, section, slice-count and `--unattended` criteria, writes the skip line through the now-public `with_review_line`, and reports a done review | `.agents/skills/slice/scripts/slice.py`, `.agents/skills/spec-review/scripts/spec_review.py`, `tests/test-slice.sh`, `tests/test-spec-review.sh` | — | 2, 8 | `bash tests/test-slice.sh && bash tests/test-spec-review.sh` | 4 files · 2 systems · 2 ACs |
| 2 | Component and import rules | the trigger counts components by the container rule and finds Surface scripts another skill imports, and names every criterion that holds | `.agents/skills/slice/scripts/slice.py`, `tests/test-slice.sh` | 1 | 1, 6, 7 | `bash tests/test-slice.sh` | 2 files · 1 system · 3 ACs |
| 3 | Readiness gate | `readiness` appends `review missing` for a required review without a run line, and `/slice` forwards `--unattended` | `.agents/skills/slice/scripts/slice.py`, `.agents/skills/slice/SKILL.md`, `tests/test-slice.sh` | 2 | 5 | `bash tests/test-slice.sh` | 3 files · 1 system · 1 AC |
| 4 | Planner wiring | `/plan` Step 3.5 and `/system-design-planning` Step 5 call `review-trigger` and review only on `required`; `/spec-review` and `specs/spec-review.md` D5 say so | `.agents/skills/plan/SKILL.md`, `.agents/skills/system-design-planning/SKILL.md`, `.agents/skills/spec-review/SKILL.md`, `specs/spec-review.md`, `tests/test-doc-conventions.sh` | 3 | 9, 11 | `bash tests/test-doc-conventions.sh` | 5 files · 4 systems · 2 ACs |
| 5 | Unattended routes | `/yolo`, `/auto-push`, `/make-it-simpler` and the lane runs pass `--unattended` | `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `.agents/skills/make-it-simpler/SKILL.md`, `.agents/skills/wrap-up-session/references/routines.md`, `tests/test-doc-conventions.sh` | 4 | 10 | `bash tests/test-doc-conventions.sh` | 5 files · 5 systems · 1 AC |
| 6 | Review hash and status | `plan_model.review_sha256` hashes the spec without the review line, § Build Order and `RV` rows; `plan_model.review_status` parses every line form, `waived` included; `record` stamps `spec <hash>` on the line and the record, and `review_line` reads through `plan_model` | `.agents/skills/visual-plan/scripts/plan_model.py`, `.agents/skills/spec-review/scripts/spec_review.py`, `tests/test-spec-review.sh` | 5 | 12, 13 | `bash tests/test-spec-review.sh && bash tests/test-plan-render.sh` | 3 files · 2 systems · 2 ACs |
| 7 | Not-run and stale in the gate | `review-trigger` and `readiness` read `review_status`: a `not run` line is never done, a stale review is labelled attended and refused unattended (`review stale`); `REVIEW_RUN_RE` goes | `.agents/skills/slice/scripts/slice.py`, `tests/test-slice.sh` | 6 | 3, 4, 14, 15 | `bash tests/test-slice.sh` | 2 files · 1 system · 4 ACs |
| 8 | Owner waiver | `spec_review.py waive` writes the waived line; the trigger prints `review: waived` attended and refuses it unattended | `.agents/skills/spec-review/scripts/spec_review.py`, `.agents/skills/slice/scripts/slice.py`, `tests/test-spec-review.sh`, `tests/test-slice.sh` | 7 | 16 | `bash tests/test-spec-review.sh && bash tests/test-slice.sh` | 4 files · 2 systems · 1 AC |
| 9 | Page review status | the plan page header shows the review status, naming both hashes for a review of an earlier version | `.agents/skills/visual-plan/scripts/plan_page.py`, `tests/test-plan-render.sh` | 6 | 17 | `bash tests/test-plan-render.sh` | 2 files · 1 system · 1 AC |
| 10 | Waiver and grammar in the docs | `/spec-review`, `/slice` and `specs/spec-review.md` state that `not run` never satisfies the gate, that B is the owner's waiver, the `spec <hash>` grammar and `review stale` | `.agents/skills/spec-review/SKILL.md`, `.agents/skills/slice/SKILL.md`, `specs/spec-review.md`, `tests/test-doc-conventions.sh` | 8 | 18 | `bash tests/test-doc-conventions.sh` | 4 files · 3 systems · 1 AC |

Build prompt:

```
Invoke `/build` for `specs/spec-review-trigger.md`.
Plan: `## Plan: spec-review-trigger` in `tasks/plans/spec-review-trigger.md`, 10 slices, ready set 6.
Files: .agents/skills/slice/scripts/slice.py, .agents/skills/slice/SKILL.md, .agents/skills/spec-review/scripts/spec_review.py, .agents/skills/spec-review/SKILL.md, .agents/skills/plan/SKILL.md, .agents/skills/system-design-planning/SKILL.md, .agents/skills/yolo/SKILL.md, .agents/skills/auto-push/SKILL.md, .agents/skills/make-it-simpler/SKILL.md, .agents/skills/wrap-up-session/references/routines.md, .agents/skills/visual-plan/scripts/plan_model.py, .agents/skills/visual-plan/scripts/plan_page.py, specs/spec-review.md, tests/test-slice.sh, tests/test-spec-review.sh, tests/test-doc-conventions.sh, tests/test-plan-render.sh.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: D15 — build on PR #578's branch `claude/spec-review-trigger-80d2fc` (stacked on PR #558) and push there; never merge #558 or #578 and never enable auto-merge; leave `tasks/wrap-up-debt.md` as it is. D8 — a `not run` or `skipped` line never satisfies a required review; only a `waived` line does, and only attended. D9, D16 — every review line carries `spec <hash>`, computed by `record` after the author's answers, the first 12 characters of `plan_model.spec_sha256` over the spec without the title's `> Review:` line, the whole § Build Order and the `RV` rows; `plan_render.py --hash` is unchanged. D17 — a review of an earlier version is labelled attended and refused unattended (`review stale`). D18 — `waive` refuses unless the line is `not run`, `RV<run>` is settled with a chosen cell matching `^B\b`, and `--words` is non-empty. D19 — the line's grammar is read only in `plan_model.py`. D11 — the line is written only through `spec_review.py`'s `with_review_line`. D3 — the unattended signal is the `--unattended` argument, nothing else. D14 — fetch `claude/elephant-goldfish-jplugin-3d12b8` before editing `specs/spec-review.md` and keep its D7 wording.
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
| D8 | What satisfies a required review | a line for a review that ran; on an attended run also a `waived` line (D18). A `not run` line never does, and neither does a `skipped` one | user | owner, 2026-12-17: "Why the heck would a review that didn't run count as done. Obviously not". This reverses the earlier "including `not run`". A skip written when the spec had one slice must not pass the gate after the spec grows. Wrong when owners waive so often that the waiver is a formality, and then the waiver goes |
| D9 | Whether the gate is bound to the spec's text | yes: every review line carries the review hash (D16) of the version it read. A later change keeps the line linked and labels it "of an earlier version", naming both hashes. What that blocks is D17 | user | owner, 2026-12-17: "The approval and review should be tied to one version of the spec, if it changes we need to keep it linked but show it was from an older version". This reverses the earlier "no hash". Review passes still do not converge, which is why an attended run is only labelled. Wrong when the label is ignored and a build fails on a defect a second review would have caught |
| D10 | Whether `readiness` refuses a spec that needs no review and has no `> Review:` line | no; `review-trigger` writes the skip line, and the gate checks only required reviews | user | the owner asked for the gate on required reviews; wrong when skipped specs are found with no skip line, and then a missing line of any kind refuses |
| D11 | Who writes the skip line | `review-trigger`, through `spec_review.py`'s public `with_review_line` | assumed | one writer owns where the `> Review:` line goes; wrong when the import couples the two skills' release cadence enough to matter |
| D12 | Specs planned before this change | the gate applies to them when they are re-sliced; nothing is migrated | assumed | a spec that meets a criterion is the kind the owner wants reviewed; wrong when re-slicing old specs becomes routine, and then a spec with no `> Review:` line and a date before this change is exempt |
| D13 | The visual plan page | revisited for the hash: the page header shows the review status from `plan_model.review_status` (§ *Outputs*), read from the spec alone. It still adds no `review missing` to its Not ready list, because only `slice.py` knows `--unattended` and the requirement; the page shows no build prompt when `/slice` wrote no fence | assumed | the status and hash are now on the line, so showing them costs one call and one header element; wrong when a reader trusts the page's Not ready list as complete |
| D14 | The amended row in `specs/spec-review.md` | its D5 reads "A, narrowed by specs/spec-review-trigger.md: both planners call `slice.py review-trigger`", and its D7 keeps the wording it carries when the build starts | assumed | the living spec must state when the review runs now; the build fetches PR #558's branch before editing it, because its D7 is being reworded there |
| D15 | Where this change lands | B) its own PR, based on PR #558's branch `claude/elephant-goldfish-jplugin-3d12b8`, so #558's diff stays apart; merging this PR into #558's branch first is how the fix lands before #558 merges. Rejected: A) further commits on #558's branch, C) its own PR on master after #558 merges | assumed | settled (inferred — the owner has not picked a letter and may reopen it): the owner said "I don't want to merge before working on the fix" and the planning brief said "a separate spec and PR, kept apart from #558"; B is the only option that fits both, and C contradicts the owner's words. The 2026-12-17 change request (D8, D9, D16 to D19) lands as further commits on that PR, #578, branch `claude/spec-review-trigger-80d2fc` |
| D16 | What the review hash covers | computed by `record` over the spec as it reads it, after the author's answers (`begin` stores none); the first 12 characters of `plan_model.spec_sha256` over the spec without (a) the title blockquote's `> Review:` line, (b) the whole `## Build Order` section, and (c) every § Decisions row whose id is `RV<n>` or `RV<n>-<m>`. `plan_render.py --hash`, the page's full-text hash for review exports, is unchanged | assumed | the mandated `/slice` re-run after `record` rewrites § Build Order and its prompt fence, and the user settles a review's own rows after it. Hashing any of them would make every review stale at once. Wrong when a re-slice changes what is built while every AC and path stays the same, and a second review would have caught it. Then § Build Order's table, minus its prompt fence, is hashed |
| D17 | What a review of an earlier version blocks | an attended run is labelled only: trigger `done … of an earlier version`, page status, readiness passes. An unattended run (`--unattended`) refuses: trigger `required`, readiness `review stale`. A line with no hash counts as stale | assumed | the parent session recommended it and the owner has seen it and not objected. A loop with no one to judge the change must not build past a review of other text. Wrong when unattended loops stop on trivial edits, and then a size threshold on the changed lines decides |
| D18 | A review that did not run, and "B) build without a review" | B stays as the owner's explicit waiver. `spec_review.py waive --words` writes a `waived — <words>` line, which reads as a waiver in the line, the trigger and the page and never as done. An unattended run never accepts it. Rejected: removing B, which would leave a harness that cannot hand over a transcript (specs/spec-review.md R6) with no way to build | assumed | the owner asked that a not-run review never count as done, and a waiver typed by the owner is not a review counted as done. Wrong when the owner says no build without a review, ever, and then B and `waive` are removed and R6 is accepted as a stop |
| D19 | Where the review line's grammar lives | `plan_model.py` (`review_status`, `review_sha256`). `spec_review.py` keeps the writer (D11) and reads through `plan_model`; `slice.py` drops `REVIEW_RUN_RE` | assumed | the page needs the status, and the grammar in `spec_review.py` would make the visual plan and spec-review skills import each other. Wrong when the visual plan skill is meant to stay free of review knowledge, and then the page shows the raw line |

## Acceptance Criteria

- AC1: `slice.py review-trigger --spec <s>` prints `review: required — <labels>` and exits 1 for a spec that meets any criterion of § *The requirement*, naming every criterion that holds with its label.
- AC2: For a spec that meets none and carries no `> Review:` line, `review-trigger` prints `review: skipped — one slice, one component, no contract change, attended run`, exits 0, and the spec's title blockquote ends with `> Review: skipped — one slice, one component, no contract change, attended run`. A second run leaves the file byte-identical.
- AC3: For a spec whose line is a review that ran with `spec <hash>` equal to its current review hash, `review-trigger` prints `review: done — run <n> at <hash>`, exits 0 and writes nothing, whatever the criteria say.
- AC4: `slice.py readiness --spec <s>` on a spec that requires a review and carries no line for a review that ran prints `not ready: review missing` after any open ids, and exits 1. That covers no line, a `skipped` line, and a `not run` line without a waiver, which prints `not ready: RV<n>, review missing`. Once `record` writes a line for a review that ran, it no longer names `review missing`.
- AC5: `--unattended` on either subcommand makes a review required for a spec that otherwise skips; `/slice` forwards its `--unattended` to `readiness`.
- AC6: The component rule counts `.agents/skills/slice/**` and `tests/test-slice.sh` as one component, and `.agents/skills/slice/**` with `.agents/skills/plan/SKILL.md` as two.
- AC7: A Surface path under `.agents/skills/task-registry/scripts/` meets the contract criterion, because `slice.py` imports that directory; a path under a skill no other skill imports does not.
- AC8: A spec with a `## System design` heading, or a non-empty `## Interfaces`, `## Data models` or `## Component contracts` section, meets its criterion.
- AC9: `/plan` Step 3.5 and `/system-design-planning` Step 5 run `review-trigger` and invoke `/spec-review` only on `required`; neither says the review runs for every spec. `tests/test-doc-conventions.sh` asserts both.
- AC10: The override rows of `/yolo`, `/auto-push` and the lane-run section of `routines.md` pass `--unattended` (`/make-it-simpler` has run no planner since master #581); `tests/test-doc-conventions.sh` asserts each one.
- AC11: `specs/spec-review.md` D5 names this spec as narrowing when the review runs.
- AC12: `plan_model.review_sha256` is unchanged by each of these: editing the `> Review:` line, rewriting § Build Order and its prompt fence, and settling an `RV` row. It changes when any other line of the spec changes. A `tests/test-spec-review.sh` case edits the spec as an applied finding would and runs `record`. It then rewrites § Build Order and the fence as `/slice` does and settles an `RV` row. Afterwards `review_status` reports `kind` `reviewed`, `stale` False, and a `reviewed_hash` equal to `review_sha256` of the edited text.
- AC13: `record` ends the review line and the record's `> Run:` line with `spec <hash>` for both a review that ran and one that did not; `review_status` reads `kind`, `run`, `reviewed_hash` and `stale` back from each form, and reads a line with no hash as `reviewed_hash` None, `stale` True.
- AC14: `review-trigger` never prints `review: done` for a `not run` line. With a criterion holding it prints `review: required — <labels>, run <n> did not run` and exits 1. With none holding it keeps the `not run` line byte for byte, writes no skip line, prints `review: skipped — <reason> (run <n> did not run)` and exits 0.
- AC15: After the spec changes, `review-trigger` prints `review: done — run <n>, of an earlier version: reviewed <old>, spec now <new>`, and `readiness` passes. With `--unattended`, `review-trigger` exits 1 naming both hashes, and `readiness` prints `review stale`. A `tests/test-slice.sh` case runs `record`, then the `/slice` rewrite of § Build Order and the fence, then settles an `RV` row. It ends with `review: done — run <n> at <hash>` and a `readiness --unattended` that names no review id.
- AC16: `spec_review.py waive` refuses unless the line is `not run`, `RV<run>` is settled on B and `--words` is non-empty; on success the line reads `> Review: run <n> · waived — <words> · not run — <reason> · spec <hash> · <record file>`. `review-trigger` then prints `review: waived — …` and exits 0, and `readiness` passes once no other id is open; with `--unattended` the trigger exits 1 and `readiness` prints `review missing`.
- AC17: The plan page header shows the review status (§ *Outputs*) for none, skipped, not run, waived, fresh and earlier-version lines, naming both hashes for the last; `tests/test-plan-render.sh` asserts each.
- AC18: `/spec-review`'s SKILL.md and `specs/spec-review.md` say that a `not run` review never satisfies the gate, and that option B of `RV<run>` is the owner's waiver through `waive`, never used by an unattended run. They also give the line grammar with `spec <hash>`. `/slice`'s SKILL.md names `review stale`. `tests/test-doc-conventions.sh` asserts the waiver and the grammar.

## Implementation Paths

- `.agents/skills/slice/scripts/slice.py` — the `review-trigger` subcommand, the requirement shared with `readiness`, `--unattended` on both, and the review-status switch (`not run`, stale, waived) read from `plan_model.review_status`.
- `.agents/skills/slice/SKILL.md` — `/slice` accepts and forwards `--unattended`; Step 5 names `review missing`.
- `.agents/skills/spec-review/scripts/spec_review.py` — `with_review_line` becomes public for `slice.py`; `record` stamps `spec <hash>` on the line and the record; `waive` writes the owner's waiver; `review_line` reads through `plan_model`.
- `.agents/skills/visual-plan/scripts/plan_model.py` — `review_sha256` and `review_status`, the one reader of the review line's grammar (D19).
- `.agents/skills/visual-plan/scripts/plan_page.py` — the review status in the page header (D13).
- `tests/test-plan-render.sh` — the page's review status for each kind of line (AC17).
- `.agents/skills/spec-review/SKILL.md` — states that the planners call it only when `review-trigger` requires it, and that a user may always run it; a `not run` review never satisfies the gate, and option B of `RV<run>` is the owner's waiver through `waive`.
- `.agents/skills/plan/SKILL.md` — Step 3.5 runs `review-trigger` before `/spec-review`.
- `.agents/skills/system-design-planning/SKILL.md` — Step 5 does the same.
- `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `.agents/skills/wrap-up-session/references/routines.md` — pass `--unattended`. Slice 5 also edited `.agents/skills/make-it-simpler/SKILL.md`; master #581 then removed the planner path that row overrode.
- `specs/spec-review.md` — D5 amended (D14).
- `tests/test-slice.sh` — AC1 to AC8 and AC14 to AC16 against fixture specs.
- `tests/test-spec-review.sh` — `with_review_line` still writes the run line in place of a skip line; the review hash, the stamped line and record, and `waive` (AC12, AC13, AC16).
- `tests/test-doc-conventions.sh` — AC9, AC10 and AC18.
