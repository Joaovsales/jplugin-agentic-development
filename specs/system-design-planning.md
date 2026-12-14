---
implementation_paths:
  - .agents/skills/system-design-planning/SKILL.md
  - .agents/skills/system-design-planning/references/review-card.md
  - .agents/skills/system-design-planning/templates/architecture-spec-template.md
  - CLAUDE.md
  - README.md
  - tests/test-doc-conventions.sh
  - tests/test-skill-invocation-chain.sh
  - tests/test-plan-render.sh
  - .agents/skills/build/SKILL.md
---

# Spec: `/system-design-planning` — upstream architecture review

> Origin: user request, 2026-09-11, after Dex Horthy's "Harness Engineering is
> Not Enough" — invest human review in system design, component contracts,
> data models and constraints before an agent builds.

## Behavior

`/system-design-planning` is a supervised entry point that replaces the
`/brainstorm` → `/plan` pair for architecture-shaped changes. It takes an issue
reference or a free-text idea, reads the real codebase, and writes one
architecture spec in a fixed section order: constraints, system design,
component contracts, data models, an optional interfaces section, build order,
decisions, acceptance criteria, implementation paths. It renders that spec to a self-contained HTML document and
stops at a human review loop: change requests are applied to the spec in place
and the document is re-rendered. When the reviewer has nothing left, the skill
invokes `/slice`, which writes § Build Order into the spec and a `## Plan:` block
to `tasks/todo.md`: one feature link, then one `### Slice` heading per slice
with a header row that carries a name and what it delivers, and the skill ends
with the build prompt for a fresh session. Nothing is filed and nothing is built
in the planning session; the build session started with that prompt links the
one feature issue in `/build`'s pre-flight and then consumes the block,
building each slice in the session and dispatching a `builder` only for disjoint
parallel slices or a slice that would crowd the session's context. The slice header row is closed when the
slice's criteria pass and is never built on its own.

The skill never edits source, never files before approval, and never talks to a
tracker except through `task-registry.py`.

## Inputs

| Input | Form | Read through |
|-------|------|--------------|
| Issue reference | `#N` or a registry task ID | `task-registry.py show <ref>` |
| Idea or problem statement | free text argument | as given |
| Backlog item | matching `tasks/backlog.md` row | marked `[~]`, description used |
| Codebase | modules, boundaries, entities, tests the change touches | read-only recon; every fact carries `file:line` |
| Prior decisions | `tasks/solutions/` architecture-decision and pattern docs; `tasks/project-context.md` | grep by frontmatter |

## Outputs

| Output | Path | Consumer |
|--------|------|----------|
| Architecture spec, living-contract format | `specs/<feature>.md` | `/build` pre-flight, `/wrap-up-session` reconciliation, `/verify-evidence` |
| Rendered review document | `specs/<feature>.plan.html` | the human reviewer; the approval attaches to this file |
| One feature issue | tracker via `task-registry.py upsert --derive-id plan --spec specs/<feature>.md`, run by `/build`'s pre-flight | `/wrap-up-session` closes it |
| Plan block | appended to `tasks/todo.md`: one feature link, one `### Slice n/total` heading per slice with a header row beneath | `/build` Phase 1 |

## Edge Cases

- **Change is below the bar** (one module, no new boundary, no data-model
  change): the skill prints `Skipping system-design-planning: <reason> — use
  /plan` and produces no file.
- **Reviewer replies with findings**: the spec is edited, the self-review and
  render re-run to the same paths, and the paths are reprinted. No filing.
- **Reviewer approves in chat before the render is printed**: not approval; the
  skill renders and asks again.
- **Before rendering**: Step 5 runs `slice.py review-trigger`, and invokes
  `/spec-review` only when it prints `review: required`
  (`specs/spec-review-trigger.md`). The review dispatches one reviewer in a
  fresh context and answers every finding in the spec; a finding it leaves
  open, or a review that did not run, is an `open` `RV` row in *Decisions*,
  and the readiness gate prints `not ready:` in place of the build prompt
  (`specs/spec-review.md`). This skill dispatches no reviewer itself.
- **Tracker unreachable or approval required**: `upsert` records locally and
  reports publication pending; the plan block is still written; nothing is
  retried silently.
- **`upsert` has no dependency flag**: slice order is carried in each summary's
  `After:` line and in the plan block order, marked `TODO(shortcut)` in the
  skill with the upgrade path (`--depends-on`, which the index already parses as
  `blocked-by`).
- **Recon did not read a path or symbol**: it is written `NEW` or `UNVERIFIED`
  in the spec and the rendered document, never presented as fact.
- **Renderer limits**: `generate-presentation.py` escapes raw HTML and does not
  render markdown tables, so the content model carries tables and diagrams as
  fenced text blocks.

## Acceptance Criteria

- Both skill trees carry `system-design-planning/SKILL.md` with frontmatter
  `name: system-design-planning`, an `argument-hint`, and
  `disable-model-invocation: false`; the trees are byte-identical.
- The skill body names the four elements and the build order as section
  headings of the spec it writes, in the order constraints, system design,
  component contracts, data models, build order.
- The skill reads issue references only through `task-registry.py show` and
  files nothing itself: `/build`'s pre-flight links the one feature issue with
  `task-registry.py upsert --derive-id plan` in the session the build prompt
  starts.
- The skill renders the spec markdown alone through `.agents/skills/visual-plan/scripts/plan_render.py`
  to `specs/<feature>.plan.html` and prints that path before asking for review
  (specs/readable-visual-plans.md; the content model is retired).
- The skill states that nothing is filed and nothing is built in the planning
  session, that the review loop attaches to the rendered document, and that
  the build prompt a human starts the build session with is the authorization
  `/build`'s pre-flight passes to the write gate as `--approve`.
- Through `/slice`, slice header rows under `### Slice` headings reach
  `tasks/todo.md` with `> Spec:` alone on its line, and the skill ends with
  `Spec and plan are ready to be built. Start a fresh session with this
  prompt:` followed by the build prompt; `/build` names the slice header row it
  must not build.
- The skill carries an off-ramp line `Skipping system-design-planning:` for
  changes below the bar.
- `templates/architecture-spec-template.md`, comments stripped, renders through
  `plan_render.py` without error (tests/test-plan-render.sh § template).
- The `README.md` skills table, rendered from `SKILL.md` frontmatter, lists
  `/system-design-planning`.
- `tests/test-doc-conventions.sh` pins the tokens above in both trees,
  `tests/test-skill-invocation-chain.sh` pins the handoffs to `task-registry`,
  `plan_render.py` and the Step 9 hand-off to `/build`, and
  `tests/test-plan-render.sh` renders the spec template live.

## Implementation Paths

- `.agents/skills/system-design-planning/SKILL.md` — the process, iron law, gate, filing and handoff
- `.agents/skills/system-design-planning/references/review-card.md` — the 25-question dependency-ordered review card used in self-review and offered to the human reviewer
- `.agents/skills/system-design-planning/templates/architecture-spec-template.md` — the spec skeleton in the fixed section order, living-contract frontmatter
- `README.md` — skill registration (generated skills table)
- `tests/test-doc-conventions.sh`, `tests/test-skill-invocation-chain.sh` — static pins for the contract above
- `tests/test-plan-render.sh` — live render of the spec template through `plan_render.py`
