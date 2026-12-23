---
name: plan
description: Interview user, write a feature spec, slice it into session-sized build steps, and end with a build prompt for a fresh session. Use for any non-trivial feature before coding.
argument-hint: "[feature description]"
disable-model-invocation: false
harness: universal
---

# /plan — Structured Spec + Plan Mode

Enter plan mode to define a spec and task breakdown **before any code is written**.

## Model Routing

Sub-agent delegations follow `<this skill>/../../references/model-routing.md` § *Tiers* (planner tier for planning/architecture, scout tier for exploration).
- **Claude Code** — dispatch `general-purpose` and pass `model` explicitly per tier,
  except for Ceiling-tier reviews, which take no `model` so they inherit the session
  model. The adversarial review carries a **planner floor**: pass the planner alias if
  the session model is below planner tier.
- **Pi** — no per-call model params for routine routing (exceptions: `<this skill>/../../references/model-routing.md` § *Rules*); routing resolves from `subagents.agentOverrides` (requires the `pi-subagents` extension). Use `scout` for codebase exploration.
- **Codex** — use the managed `explorer` role for read-only codebase
  exploration and the managed `planner` role for planning. Resolve the
  `ceiling-planner-floor` role's floor against the parent tier before dispatch; inherit when the
  parent meets the floor. The provider mapping lives in `config/agent-policy.toml`.
- The planning phase requires the strongest reasoning model for design decisions

## Steps

### 0. Pre-Flight — Context Loading

Before interviewing, load available project context:

1. **Check this repository first — before any outward search.** Your own merged
   work is the highest-priority prior art, and the one category `gh search code`
   and package registries structurally cannot find.
   - `git rev-list --count HEAD..@{upstream}` — if non-zero, **STOP and pull**. A
     stale clone makes every subsequent read an incomplete picture, and a spec
     written against it can re-specify a capability that already shipped.
   - `gh pr list --state merged --limit 20` — scan titles for the capability you
     are about to spec. A closed-but-superseded PR often names the merged one.
   - Grep the tree for a skill, module, or script that already covers it. If one
     exists, the plan is an extension of it or a justification for not extending.
   - Grep `tasks/solutions/` frontmatter for ADRs (`problem_type: architecture-decision`)
     in the same module, and read only the matches; a decision that reverses an
     ADR names its path (`tasks/solutions/architecture/<slug>.md`) in its Why.

   Only once this comes back empty do the outward rungs apply (`gh search repos`,
   `gh search code`, package registries).

2. **Check for `tasks/project-context.md`** — if exists, read it for broader project context (architecture, protection list)
3. **Check for `tasks/backlog.md`** — if exists and an argument was provided:
   - Match the argument against backlog item names
   - If match found: use the backlog item description as the starting point for the spec
   - Mark the item as `[~]` (in progress) in `tasks/backlog.md`
   - If no match: list available `[ ]` items and ask user to pick one
4. **If no backlog exists**: proceed normally (interview from scratch)

### 1. Interview Through `/grilling`, Carrying Settled Decisions Forward
Invoke `/grilling` with the feature as the root of the design tree and these
six questions as the seed frontier:
- What is the desired behavior? What problem does it solve?
- What are the inputs and outputs?
- What are the edge cases and failure modes?
- What constraints exist (performance, security, backwards-compatibility)?
- Which existing files/components are likely involved?
- What does "done" look like? How will we verify it works?

Before asking, look for a settled tree: a `specs/<feature-name>.md` that
already carries a § Decisions table, or a `/grilling` run in this
conversation whose frontier is already empty for this feature. `/grill-me`
is the user's optional precursor to `/plan` — a feature may go through it and
never reach this skill. When a settled tree exists, print
`DECISIONS CARRIED: <n> from <spec path | conversation>` and seed the frontier
with only the `open` rows plus whatever the six questions above still leave
unanswered — settled rows are never re-asked. With neither source, interview
from the six questions and fill § Decisions from the answers.

When the approach itself is still open, the first round lays out two or three
approaches, each with its trade-offs, and recommends one; the user's pick
becomes a § Decisions row.

If working from a backlog item, use its description and the PRD context to pre-fill known answers. Only ask about gaps.

Wait for complete answers before proceeding.

### 1.5. Escalate When the Design Bar Is Met

Before writing the spec, check whether a settled answer meets the bar in
`<this skill>/../system-design-planning/SKILL.md` § When to Use. When it
does, print `Escalating to /system-design-planning: <criterion>` and invoke
`/system-design-planning` with the decisions gathered so far — it does not
re-ask them.

### 2. Write the Spec (MUST persist to disk)

For a UI feature, read the project's `DESIGN.md` and carry its direction,
references and visual rules into the spec. If an existing UI has no brief,
stop with `SelectionRequired` before planning; non-UI work skips this step.
A new route/screen or substantial redesign is a major UI concept: write a
reviewable `design/concepts/<feature>.html`, compute its SHA-256 from the saved
bytes, and cite its path and digest in a § Decisions row before `/slice` prints
the build prompt. The row must tell the owner to start the build with a prompt
containing that exact digest; `/build` records the digest-bound receipt. Re-read
the bytes before emitting the prompt so a stale digest cannot be approved.
An owner-started prompt is required for a major UI build; an unattended run
waits. A localized UI change follows the approved brief without a new concept.

This step is not complete until both conditions hold:

1. The file `specs/<feature-name>.md` exists on disk (verify with `ls specs/`)
2. You have printed its **absolute path** in your message output

**Forbidden:**
- Presenting the spec inline as a code block without writing the file
- Claiming the spec is "drafted" without a path to point to
- Asking the user "should I save this?" — always save, then confirm location

**Required output format at end of Step 2:**

```
✓ Spec written: /absolute/path/to/specs/<feature-name>.md
```

If you cannot write the file (permission error, directory missing), STOP and report the error — do not fall back to inline presentation.

A spec is a **living contract**: it states what the code does now, not what it
was once going to do. Write every section in the present tense, and declare the
implementation surface in frontmatter so `/wrap-up-session` can find this spec
again when that surface changes. Acceptance Criteria are ordinary bullets — a
checkbox records an intention, and a spec records a fact.

Spec template:

````markdown
---
implementation_paths:
  - src/feature/**
  - tests/test_feature.py
---

# Spec: [Feature Name]

## Summary
[Optional: two to four sentences — what changes, for whom, the one decision not to miss]

## Behavior
[What the feature does, from the user's perspective]

## Inputs
[What data/events trigger this feature]

## Outputs
[What it produces — return values, side effects, UI changes]

## Edge Cases
- [Edge case 1 and expected behavior]
- [Edge case 2 and expected behavior]

## Interfaces
[Optional: one entry per module whose interface the change creates or reshapes]

### <module or entry point>

- **Path:** `<file the change creates or reshapes>`
- **Hides:** <the decision or state callers never learn>
- **Interface:** <the signature or command, in one line>
- **Alternative considered:** <the other shape, and why it lost>
- **Depth:** <what one call does so the caller need not>

## Risks
[Optional]

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|---|---|---|---|---|---|
| R1 | [what could go wrong] | M | H | [how it is caught or prevented] | [1] |

## Decisions

| ID | Question | Decision | Why | Source | ADR |
|---|---|---|---|---|---|
| D1 | [question] | [decision] | [reason, and what would make it wrong] | user | yes |

`Source` is `user` for an answer the user gave in the interview, `assumed`
for one `/plan` picked without asking (Why says why), and `open` for one
nobody has decided yet: an `open` row lists its options in the Decision cell
as `A) … B) …` and names the recommended one. `ADR` is `yes` when the
decision is hard to reverse, surprising without context, and the result of a
real trade-off — all three; otherwise the cell is empty. A row that
reverses an ADR names its path (`tasks/solutions/architecture/<slug>.md`)
in Why. `/wrap-up-session`
writes the `yes` rows to the ADR store once the build is done.

## Open questions
[Optional]

| ID | Question | Blocks | Needed from |
|---|---|---|---|
| Q1 | [a fact someone outside the session must supply] | [slice numbers, or none] | [who] |

## Acceptance Criteria
- AC1: [Verifiable criterion 1]
- AC2: [Verifiable criterion 2]
- AC3: [Verifiable criterion 3]

## Implementation Paths

```tree
src/feature/
  export.py         ~ [why it changes, when the name does not say]
  split.py          + [what the new file is for]
  legacy_export.py  -
tests/
  test_feature.py   + [what it verifies]
```
````

A vague requirement is rewritten as a measurable acceptance criterion before
it enters § Acceptance Criteria, and the rewrite is shown to the user.

The optional sections are typed on the visual plan: § Summary becomes its
lead, a § Risks row with high impact and no mitigation and a § Open questions
row that `Blocks` a slice become blockers, and an `open` decision or a blocking
question keeps `/slice` from printing a build prompt. Omit a section rather
than fill it with placeholders.

**Write it to be read.** The spec states what the system does, not how the
interview went: remove repetition, empty qualifiers and workflow narration,
and write connected sentences, not slash-packed shorthand: "an export over
50000 rows is split into parts" over "export/split/50k".
§ Build Order is not written here — `/slice` writes it in Step 3.

`implementation_paths` is the matching contract; the `## Implementation Paths`
section is one `tree` fence that maps the files the change touches. Each entry
sits two spaces under its directory, and two spaces after the name comes its
mark: `+` new, `~` changed, `-` deleted, `>` moved (the note names the
destination); an entry with no mark is unchanged context. A note follows the
mark only when the path does not already say why the file changes, and never
restates an acceptance criterion. `/visual-plan` draws the fence as Before and
After columns, and the marks tell the builder which files to create and which
to delete. Paths are repository-relative
POSIX paths or globs — never absolute, never `..`. Only `*` and `?` (neither
crosses `/`) and `**` (which does) are accepted. Declare the complete current
surface, including tests and configuration whose changes can alter or verify the
behavior, not merely the files this session touched.

### 3. Slice

Invoke `/slice specs/<feature-name>.md [--issue #N]`. Its Required output —
§ Build Order, the plan file `tasks/plans/<feature>.md`, the rendered visual plan and
the build prompt — is what this step prints; `<this skill>/../slice/SKILL.md`
§ *Required output* says what each line means. `/plan` does not size slices,
write a plan block, render a page or print a build prompt itself.

### 3.5. Review the Spec

After Step 3's first `/slice`, ask whether this spec needs a review at all —
one costs a Ceiling-tier dispatch, more than a small spec is worth:

```bash
python3 <this skill>/../slice/scripts/slice.py review-trigger --spec specs/<feature-name>.md
```

It reads the spec, its § Build Order and the tree (specs/spec-review-trigger.md)
and prints one line. An unattended route passes `--unattended` here and to
`/slice`; this step passes nothing.

- **`review: required — <criteria>`** (exit 1): the criteria name why. Go on
  below: the review runs only on `required`.
- **`review: skipped — <reason>`** (exit 0): the script wrote
  `> Review: skipped — <reason>` under the spec's title. Re-run Step 3 so the
  page shows it, and go on to Step 4; nothing is dispatched.
- **`review: done — run <n>`** (exit 0): the spec already records a review.
  Nothing is written or dispatched; go on to Step 4.
- Exit 2 names an unreadable spec: fix that line and re-run Step 3.

Invoke `/spec-review specs/<feature-name>.md` on `required`, then re-run Step 3, so the
reviewer reads § Build Order and `/slice` reads the rows the review left.
`/spec-review` dispatches one reviewer that never saw this conversation,
answers every finding in the spec and prints its closing lines. A MUST-FIX it
did not apply, a finding it put to the user, or a review that did not run is an
`open` § Decisions row whose ID begins `RV`, and Step 3's readiness gate then
prints `not ready: <ids>` instead of a build prompt.

- **A refusal ends the step.** When `/spec-review` ends in a refusal, relay it
  as printed and stop there: print no build prompt.
- **Not ready is shown, not hidden.** When the re-run of Step 3 prints
  `not ready: <ids>`, Step 4 shows each open row with its options, and Step 6
  prints that line in place of the build prompt (§ 6, *Not ready*). The user settles an `RV` row
  by naming its option letter, A or B, as the row's Decision cell lists them.
- **A settled `RV` row is a change request.** When the user settles an
  `RV<run>-<n>` row on option A, make the edit that finding asks — read it from
  the record's report, `specs/<feature-name>.review.md` — and re-run Step 3.
  Option B changes nothing in the spec's body.
- **The review runs once per planning session.** A later change request re-runs
  Step 3 only, unless the user types `/spec-review` again — which a user may do
  on any spec, whatever the trigger printed. A change request large
  enough to doubt the review is a reason to run `/spec-review` again: the
  `> Review:` line states the run it recorded, not the text that changed after it.

### 4. Present

Show the user the spec, the plan block `/slice` wrote and the visual plan's
path from Step 3. Ask no question — the fresh session that opens with the
build prompt is the review gate, not a word typed into this one. Change
requests are applied in place: edit the spec, then re-run Step 3, for as long
as the user keeps making them.

When the feature spans more than one component, add one line offering an
architecture diagram of it — `/diagram <feature>`, landing beside the spec —
and render nothing until the user says yes.

**A review export is a change request.** The visual plan's **Export review**
copies a block the user pastes back here:

```text
Review of specs/<feature>.md @ <sha256[:12]>
D4: pick B — <note>
Q2: answer — <text>
AC5: ok
S4: questioned — <note>
```

Compare its hash with `python3 <this skill>/../visual-plan/scripts/plan_render.py --hash specs/<feature>.md`
first. A mismatch is refused, naming both hashes — `review is of <block hash>,
the spec is now <current hash>: re-render the plan and review again` — and
nothing is applied. On a match, apply every line:

- `<ID>: answer — <text>` settles the question: move it into § Decisions as a
  `user` row when it decides something, otherwise delete it from
  § Open questions.
- `<ID>: pick <letter> — <note>` settles the open decision on that option,
  lettered in the order its Decision cell lists them: rewrite the Decision
  cell to the chosen option and change its Source from `open` to `user`; the
  note joins Why.
- `<ID>: questioned — <note>` becomes a spec edit that resolves the note, or
  an `open` decision row when it needs the user's call.
- `<ID>: ok` changes nothing.

Then re-run Step 3, so the Build Order, the plan block, the page and the
prompt match the edited spec.

### 5. Divergence Check

If `tasks/project-context.md` exists, compare the new spec's decisions against it:

- New dependencies or libraries not in the `[ARCHITECTURE]` section
- Data model changes (new entities, changed relationships)
- Contradictions with stated technical architecture
- New non-functional requirements not in `[NON-FUNCTIONAL]`

**If divergence detected**, prompt the user:
> "This spec introduces [specific change, e.g., 'Redis for caching — not in current architecture']. Update the PRD and project context? (y/n)"

If yes:
1. Update only the affected sections in the source PRD (`specs/prd-*.md`)
2. Regenerate `tasks/project-context.md` from the updated PRD
3. Append the change to the PRD's Revision History table

If no: note the divergence in the spec as a conscious decision and proceed.

### 6. Hand Over

**Not ready.** When the last run of Step 3 printed `not ready: <ids>`, the
session's last message is that line, verbatim, after each open row with its
options; no build prompt is printed, including one an earlier `/slice` run
wrote. Once the user settles every row, Step 3 runs again and this step starts
over.

Otherwise the session's last message is:

```
Spec and plan are ready to be built. Start a fresh session with this prompt:
```

followed by the build prompt, verbatim from § Build Order (see
`<this skill>/../slice/references/build-prompt.md` for the template). `/plan`
files nothing and never invokes `/build`; both happen only in the session
that prompt starts.
