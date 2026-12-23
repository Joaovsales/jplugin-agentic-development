---
name: system-design-planning
description: "Architecture review and dependency-ordered build plan, ending with a build prompt for a fresh session. Use instead of /plan when a change crosses a component boundary, changes a persisted data model, or changes an external contract."
argument-hint: "[#issue | task-id | feature idea or problem statement]"
disable-model-invocation: false
harness: universal
---

# /system-design-planning — Upstream Architecture Review

## Overview

A wrong line of code costs one line. A wrong line in the plan costs every line
built from it. A wrong line in the architecture — who owns what, what a boundary
promises, what shape the data has — costs every plan that follows. This skill
spends the human's review time there.

Given an issue or an idea, it reads the real codebase, proposes an architecture
in four elements plus a build order, renders it to HTML, and stops. A human
reviews the rendered document and approves it by starting a fresh session with
the build prompt this session prints — that session, not this one, files the
slices and builds them.

Worked example: `specs/upsert-depends-on.md` and its render
`specs/upsert-depends-on.plan.html` — the design for the `--depends-on` flag,
produced by running this skill against its own shortcut.

## The Iron Law

Nothing is filed and nothing is built in the planning session. The reviewer starts the build session with the build prompt.

## When to Use / When Not

Use when any of these holds; otherwise `/plan` (or `/debug` for a bug) is the
right size:

- the change adds, removes, or re-routes a call between two components
- it adds a persisted entity or a status field, or changes a schema
- it introduces or changes an external contract — API, event, CLI, file format

Off-ramp: emit `Skipping system-design-planning: <reason> — use /plan`, stop,
produce no file.

## Model Routing

Runs in the main context at the session model. Recon (Step 2) delegates to the
scout tier — `haiku` on Claude Code, `scout` on Pi. Step 5 dispatches no
reviewer of its own: `/spec-review` dispatches its reviewer and states its tier and
planner floor. See `<this skill>/../../references/model-routing.md`.
On Codex, dispatch the managed `explorer` role for read-only recon. The provider
mapping lives in `config/agent-policy.toml`.

## The Process

### 1. Intake

- `#N` or a registry task ID → read it through
  `python3 <this skill>/../task-registry/scripts/task-registry.py show <ref>`,
  never a tracker CLI. Title, body, criteria and labels are the problem statement.
- Free text → the text is the problem statement.
- A spec already on disk — `/plan` escalating after its own Step 1, or a
  second pass through this skill — → read its § Decisions: `user` rows are
  constraints with source `user` and are not re-asked; `open` rows seed Step
  2.5's frontier. Proceed straight to Step 2.
- `git rev-list --count HEAD..@{upstream}` non-zero → pull before reading anything.
- If `tasks/backlog.md` has a matching item, mark it `[~]` and use its description.

Write the problem statement in at most three sentences: who is affected, what
changes for them, what is out of scope.

### 2. Recon (read-only)

Ground the proposal in what exists. Every fact carries a `file:line`.

- The modules the change touches and every boundary they cross: signature,
  error behaviour, callers.
- Entities and status fields the change reads or writes, with their current
  invariants — enums, constraints, validators.
- Tests that pin current behaviour at those boundaries.
- ADRs (`problem_type: architecture-decision`) and `pattern` documents in
  `tasks/solutions/` for the same module, found by grepping frontmatter; read
  only the matches, and a decision that reverses an ADR names its path
  (`tasks/solutions/architecture/<slug>.md`) in its Why;
  `tasks/project-context.md` `[ARCHITECTURE]` and `[PROTECTION]` when present.

When more than three modules are involved, dispatch one scout per module with an
escape hatch — `<this skill>/../../references/subagent-resilience.md`.

Output: a *current-state* ASCII sketch. A path or symbol you did not read is
written `NEW` or `UNVERIFIED`, never presented as fact.

### 2.5. Interview Through `/grilling`

Mandatory — never skipped, even when the frontier turns out to be empty.

Invoke `/grilling` with the problem statement as the root of the design tree.
The seed frontier is the architecture template's own questions, minus
whatever Step 1 or recon already settled:

- each constraint's value and how a violation would be detected
- who owns each fact a boundary crosses
- each boundary's outcomes and its failure unit
- the illegal states and transitions a status field must forbid

When Step 1 carried a settled tree — a spec with § Decisions, or an earlier
`/grilling` run in this conversation whose frontier is already empty — print
`DECISIONS CARRIED: <n> from <spec path | conversation>` and ask only that
source's `open` rows plus whatever recon raised; settled rows are never
re-asked. Both orders work: `/grilling` before this skill, or this skill
before `/grilling`. Facts come from recon and are looked up, not asked;
decisions go to the reviewer.

When nothing is left to ask, the frontier is empty and this step ends
without a round.

The settled tree is written to the spec's § Decisions as each answer
resolves. A question the reviewer leaves open stays an `inferred` constraint,
not a decided one.

**Fallback.** When `/grilling` fails to load, say so —
`/grilling did not load; asking the seed frontier directly` — and run one
round in its own `❓` / `➡️` format: the whole seed frontier at once,
numbered, with a recommended answer on every question.

### 3. Write the architecture spec (MUST persist)

For UI changes, read the project's `DESIGN.md` and carry its direction,
references and visual rules into the architecture spec. An existing UI
without a brief stops with `SelectionRequired`; backend and CLI work bypass
the design flow. For a new route/screen or substantial redesign, write
`design/concepts/<feature>.html` as the reviewable concept. Compute its
SHA-256 from saved bytes, then cite the concept path and digest in § Decisions
before `/slice` prints the build prompt. A changed concept invalidates the
old digest. Require an owner-started build prompt naming that exact digest;
an unattended build waits for approval. A localized UI change follows the
existing brief and does not require a new concept.

Write `specs/<feature>.md` from `templates/architecture-spec-template.md`. The
section order is fixed — constraints first, because every later section is
checked against them:

| Section | Must contain | Question it answers for the reviewer |
|---|---|---|
| Summary | two to four sentences: what changes, for whom, and the one decision the reviewer must not miss | what am I approving? |
| Constraints | one row per constraint: value, source (`issue` / `user` / `inferred`), how a violation would be detected | which correct designs are wrong here? |
| System design | ownership table (component → the facts it is the source of truth for); interaction sketch with sync/async and the failure unit per arrow | who owns what, and what fails together? |
| Component contracts | per boundary: signature in the project's language, outcomes vs exceptions, idempotency, versioning | can the caller ignore a case it must handle? |
| Data models | entities with invariants; illegal-state list with the construct that forbids each; a transition table for every status field; migration and compatibility | which field combinations are nonsense, and does the type forbid them? |
| Risks | one row per risk: `ID`, likelihood and impact as H/M/L, mitigation, the slice that carries it — or `None identified — <why>` | what could still go wrong, and who catches it? |
| Build order | left empty here — `/slice` fills it in Step 3.5; its Delivers text is where "contract exposed" lives, since its table has no separate column for it | can each slice ship alone, and is the riskiest unknown first? |
| Decisions | the `/plan` table — `ID`, `Question`, `Decision`, `Why`, `Source`, `ADR`; an `open` row lists its options in Decision with the recommended one named, Why says what would make the decision wrong; `Source` is `user`, `assumed` or `open`; `ADR` is `yes` when the decision is hard to reverse, surprising without context and a real trade-off | what is expensive to change later? |
| Open questions | `ID`, the question, the slices it `Blocks` (or `none`), who it is needed from | what must be answered before which slice? |
| Acceptance Criteria, Implementation Paths | the `/plan` living-contract format: present-tense criteria as plain bullets, the paths as one marked `tree` fence, `implementation_paths` frontmatter | which files appear, change or go? |

Rules that make the spec reviewable rather than readable:

- An `inferred` constraint is a question to the reviewer, not a fact.
- Every status field has a transition table, including the in-doubt state when
  an external call can time out.
- Every cross-boundary call states its behaviour on timeout and on duplicate
  delivery.
- The spec carries at least one `flow` diagram under § System design and
  a `sequence` diagram for each changed external contract or cross-component failure path,
  both as fenced `flow` / `sequence` blocks the renderer draws, never as ASCII art.
- An `open` decision or a question that `Blocks` a slice keeps `/slice` from
  printing a build prompt: settle it, or it stays the reviewer's blocker.
- Build order is `/slice`'s job (Step 3.5), not this one's — sizing and
  ordering rules live in `<this skill>/../slice/references/sizing.md`.

Write the spec to be read: `/plan` § *Write it to be read*.

Required output: `✓ Spec written: /absolute/path/specs/<feature>.md`

### 3.5. Slice the Spec

Invoke `/slice specs/<feature>.md --issue #N`. Its Required output —
§ Build Order, the plan file `tasks/plans/<feature>.md`, the rendered page and the
build prompt — is what this step prints; `<this skill>/../slice/SKILL.md`
§ *Required output* says what each line means. This skill does not size
slices, write a plan block, or print a build prompt itself. Step 6 renders the
page again, because Steps 4 and 5 edit the spec after this call.

### 4. Self-review

Run `references/review-card.md` top to bottom against the spec. Each "no"
becomes an edit to the spec or a row in *Decisions* — never a remark in chat.

### 5. Spec review

After Step 3.5's first `/slice`, run the review trigger
(specs/spec-review-trigger.md):

```bash
python3 <this skill>/../slice/scripts/slice.py review-trigger --spec specs/<feature>.md
```

A spec this skill writes carries `## System design`, so the trigger prints
`review: required — <criteria>` (exit 1) with `from /system-design-planning`
among the criteria; an unattended route passes `--unattended` here and to
`/slice`. `review: done — run <n>` (exit 0) means the spec already records a
review: nothing is written or dispatched. `review: skipped — <reason>` (exit 0)
means the spec lost its `## System design` heading; the script wrote the skip
line, and Step 3.5 is re-run so the page shows it. Exit 2 names an unreadable
spec. The review runs only on `required`.

Invoke `/spec-review specs/<feature>.md` on `required`, then re-run Step 3.5, so
the reviewer reads § Build Order and `/slice` reads the rows the review left.
This skill dispatches no reviewer itself: `/spec-review` dispatches one reviewer
that never saw this conversation, answers every finding in the spec, records the
run in `specs/<feature>.review.md` and writes the spec's `> Review:` line. A
MUST-FIX it did not apply, a finding it put to the user, or a review that did not
run is an `open` § Decisions row whose ID begins `RV`, and the readiness gate then
prints `not ready: <ids>` instead of a build prompt. The `Review status:` field of
the `> Origin:` line keeps recording the human review of Step 7.

- **A refusal ends the step.** When `/spec-review` ends in a refusal, relay it as
  printed and stop there: print no build prompt.
- **Not ready is shown, not hidden.** When the re-run of Step 3.5 prints
  `not ready: <ids>`, Step 7 shows each open row with its options and prints that
  line in place of the build prompt (Step 7, *Not ready*). The user settles an `RV` row by naming its
  option letter, A or B.
- **A settled `RV` row is a change request.** When the user settles an
  `RV<run>-<n>` row on option A, make the edit that finding asks — read it from
  the record's report — and re-run Step 3.5. Option B changes nothing in the
  spec's body.
- **The review runs once per planning session.** The Step 7 loop re-runs
  Step 3.5 only, unless the user types `/spec-review` again. A change request
  large enough to doubt the review is a reason to run `/spec-review` again.

### 6. Render (MUST persist)

Render the page from the spec itself — no content model, no copy of the
sections, nothing written to the scratchpad:

```bash
python3 <this skill>/../visual-plan/scripts/plan_render.py specs/<feature>.md -o specs/<feature>.plan.html
```

Diagrams and tables are written as ordinary markdown; what the renderer types
and how it refuses are `/visual-plan` § *Process*. On a refusal, fix the named
line in the spec and render again, because approval attaches to a page that
shows every row the spec holds. The render is committed beside the spec, not
gitignored, so the reviewed document survives in history the way the spec does.

Required output: `✓ Visual written: /absolute/path/specs/<feature>.plan.html`

Then the architecture diagram, part of the deliverable when the tool is
installed: invoke `/diagram` for the spec's § System design, so it lands
beside the spec as `specs/<feature>.architecture.html` (candidate
`specs/<feature>.architecture.json`) and is committed with it. The spec's
fenced `flow` / `sequence` blocks are unchanged — the renderer still draws
them inline. When `/diagram`'s resolver exits non-zero — the tool absent
(its note carries the install command), or `node` missing or older than 18 —
relay its note as one line and go on: the spec and its rendered plan are the
deliverable either way, and the session continues to Step 7. When `finalize`
fails and upstream's repair is exhausted, report the failing gate the same way
and continue.

Required output: `✓ Diagram written: /absolute/path/specs/<feature>.architecture.html`,
`○ Diagram skipped: <the resolver's note, verbatim>`, or
`○ Diagram failed: <the failing gate>`

### 7. Review Loop

Print both paths and this request, then stop:

> Review the rendered document. Reply with findings as
> `[constraints|system-design|contracts|data-models|build-order] <finding> — <evidence>`.

On findings: edit the spec, re-run Steps 3.5, 4 and 6 to the same paths,
reprint the paths and the build prompt. Every finding is answered in the
spec, not in chat. Loop until the reviewer has nothing left to say.

**Not ready.** When the last run of Step 3.5 printed `not ready: <ids>`, print
each open row with its options and then that line, verbatim, and no build
prompt, including one an earlier `/slice` run printed. Once the user settles
every row, re-run Step 3.5 and this step starts over. Otherwise print:

> Spec and plan are ready to be built. Start a fresh session with this prompt:

followed by the build prompt `/slice` printed in Step 3.5, verbatim — see
`<this skill>/../slice/references/build-prompt.md`. The reviewer approves by
starting that session, not by a word typed into this one; this session
files nothing and builds nothing either way.

### 9. Hand off

The build session links the feature issue first, through `/build`'s
pre-flight (one `upsert --derive-id plan`, only when the plan's feature row
has no link) — this planning session filed nothing. `/build` then runs the
plan block `/slice` wrote top to bottom, building each slice itself or
delegating it (`/build` § *Who implements a slice*): the `- [ ]` row under each `### Slice` heading is a slice header,
closed when the slice's criteria pass, never dispatched to a coder directly —
see `<this skill>/../slice/SKILL.md` for the plan block's grammar. `/build`
does not read the filed task body, so the spec and the plan block are
self-sufficient: each slice's Delivers and acceptance criteria come from
§ Build Order. When an implementation
contradicts the spec, `/build` stops and the change comes back here — the
spec is the contract, and `/wrap-up-session` reconciles it when the
implementation surface moves.

## Why the steps hold

- The issue describes a wish. Ownership, failure units and transition tables exist only once written.
- An unwritten constraint is the one the agent violates: one line each, with the check that would catch a violation.
- Slices give `/build` an order and the reviewer a checkpoint; one issue gives neither.
- Approval attaches to the rendered document: render, then ask.
- Data outlives code. The data model is the most expensive element to get wrong and the cheapest to review now.
- The diagram is where the missing arrow — the timeout nobody owns — becomes visible.
- Filing is `/build`'s pre-flight, in the build session; filing here publishes a design nobody has reviewed.
- A module not read during recon is `UNVERIFIED`: a confident wrong path costs the builder hours.

## Red Flags

- A task was filed in the planning session
- A contract row with no error semantics or no idempotency answer
- A status field without a transition table
- A constraint without a detection method
- A slice that depends on a later slice
- A path or symbol not read during recon, presented without `NEW` or `UNVERIFIED`
- A reviewer finding answered in chat but absent from the spec

## Integration

- **Replaces**: `/plan` for changes that meet the *When to Use*
  bar. Not a replacement for `/debug` (bugs) or `/prd` (greenfield projects).
- **Calls**: `task-registry show` (intake, Step 1); `/grilling` (§2.5);
  `/slice` (Step 3.5, which owns sizing, the plan block and filing);
  `<this skill>/../visual-plan/scripts/plan_render.py` (render, Step 6); `/spec-review`
  (Step 5, which dispatches the reviewer).
- **Precedes**: `/build`, which a fresh session starts with the build prompt
  this skill prints; that session, not this one, files the plan block and the
  slice tasks. `/auto-push` and `/yolo` still start from `/plan`; this skill is
  the supervised entry point.
- **Pairs with**: `/software-design-expert-review` after the build, auditing
  what was built against what was designed; `/wrap-up-session`, which keeps
  `specs/<feature>.md` a living contract.

## Key Principles

- **Review where the leverage is.** Human hours go to the four elements and the
  build order, not to the pull request.
- **Ground every claim.** `file:line` for what exists, `NEW` for what does not,
  `inferred` for what you guessed.
- **Make illegal states unrepresentable — in the document too.** A transition
  table, an outcome type and a constraint check can be verified; prose cannot.
- **The HTML is the gate.** Approval attaches to the rendered document, and the
  spec behind it is the contract `/build` and `/wrap-up-session` hold.
