---
name: slice
description: Break a spec's acceptance criteria and implementation paths into session-sized slices — a Build Order table, a plan file in tasks/plans/, the rendered visual plan page and a build prompt — and the one dry-run that mints the feature row's id. Use after a spec carries § Decisions and § Acceptance Criteria, or to refresh the Build Order and plan block after the spec changes.
argument-hint: "<spec path> [--issue #N] [--unattended]"
disable-model-invocation: false
harness: universal
---

# /slice — Spec to Session-Sized Slices

## Overview

`/plan` and `/system-design-planning` both end with a spec that carries
acceptance criteria and `implementation_paths`. Neither planner owns sizing,
ordering, filing or the handover message — `/slice` does, once, and both
call it the way every planner calls `/task-registry`. `/slice <spec>`
**proposes**: it writes § Build Order and the plan block, renders the visual
plan page, prints the build prompt, and stops. It files nothing; `/build`'s
pre-flight makes the one feature upsert, in the session the build prompt
started.

## Inputs

The spec's § Acceptance Criteria, its `implementation_paths` frontmatter and
§ Decisions, and the current tree.

## Propose: `/slice <spec> [--issue #N] [--unattended]`

### 1. Validate before writing anything

```bash
python3 <this skill>/scripts/slice.py validate --spec <spec> --index tasks/plans/<feature>.md
```

`--index` names the plan file Step 4 writes; validate reads it only when it exists.

Refuses, naming the slices or the path, on: two slices whose surfaces
intersect with no blocker between them (directly or transitively), a cycle,
or a surface path outside `implementation_paths`. Once a `## Plan:` block already exists for the spec (a re-run),
it also refuses two feature links in one block (a `> Issue:` line and a
feature row, or two of either) and an open `[ ] TDD:
tests/… § …` row whose test file no pattern in its slice's Surface matches,
naming the slice and the path — the agent a slice dispatches edits only its
Surface, so the test it must write has to be inside it. `/slice` writes nothing on
a refusal — fix the spec's table or paths and re-run.

### 2. Size the slices

One ceiling, counted the same way every time —
`<this skill>/references/sizing.md`. Every acceptance criterion
appears in exactly one slice; the union of surfaces covers every path the
plan edits.

### 3. Write § Build Order, replacing the section in place when it exists

```markdown
## Build Order

Sizing: <N> slices. Ceiling: per `slice/references/sizing.md`. Over: <none | slice n: reason>.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | <name> | <one sentence> | `path/**`, `tests/test-x.sh` | — | 1, 2 | 2 | `bash tests/test-x.sh` | 3 files · 1 system · 2 ACs |
| 2 | <name> | … | … | 1 | 3 | — | … | … |
```

A slice over the ceiling is allowed only when the `Sizing:` line names it and
says why; it is never silent.

`Test first` lists the slice's acceptance criteria whose test is written and
seen to fail before the code, or `—`. Every criterion needs a passing test when
the slice closes either way; the mark only fixes the order, and `/build` runs a
marked criterion through `/tdd`. Mark a criterion only where a failing test
first buys something: a bug's expected behaviour, logic with many edge cases,
or a contract another slice builds against. Leave the rest to the builder.

### 4. Write the plan block into `tasks/plans/<feature>.md`

One file per feature, holding exactly one block: a new path per feature cannot
conflict with another branch's plan, as appending to one shared index file did.
`<feature>` is the spec's file name without `.md`; a plan with no spec takes its
title slug plus `-<sha>`, the 7-character `HEAD` sha. The file stays after its
last row is `[x]`.

The block links its feature once. With `--issue`, or a spec `> Origin:` that
names an issue, write the `> Issue:` line. Otherwise mint one id with a single
**dry-run** upsert, never applied here, and write the feature row it names:

```bash
python3 <this skill>/../task-registry/scripts/task-registry.py upsert \
  --derive-id plan --spec <spec> --title '<feature>'
```

Slice header rows take no id. Grammar and the fenced example below must stay
byte-for-byte identical to `<this skill>/references/plan-block.md`.

```markdown
## Plan: <feature>
> Spec: specs/<feature>.md
- [ ] <feature> <!-- task-id: plan.<spec-id> -->

### Slice 1/<N> — <name>
- [ ] <name> — <delivers>
```

Read the grammar before writing the block. The grammar is
`<this skill>/references/plan-block.md`.

### 5. Gate readiness and write the build prompt

First the readiness gate — a build started while a decision is open just
guesses it. `/slice` forwards its own `--unattended` argument, which the
unattended routes pass:

```bash
python3 <this skill>/scripts/slice.py readiness --spec specs/<feature>.md [--unattended]
```

Silent and exit 0 when every § Decisions row is settled and no open question
blocks a slice. Otherwise it prints `not ready: <ids>` — the open decisions,
then the questions whose `Blocks` names a slice, then `review missing` or
`review stale` — and exits 1: `/slice` writes no prompt fence, still runs Step
6, then prints that line in place of the prompt and exits non-zero. `review
missing` means the spec requires a `/spec-review` (`slice.py review-trigger`
names why, specs/spec-review-trigger.md) and its `> Review:` line is no review
that ran: no line, a `skipped` line or a `not run` line. The owner's `waived`
line satisfies it on an attended run only. `review stale` refuses, on an
unattended run only, a review whose `spec <hash>` is not the spec's current
review hash or that records none; an attended run passes it.
A question whose `Blocks` is `none` never gates. Exit 2 names a malformed
section as `<spec>:<line>: <reason>`. The visual plan page reads the spec the
same way and shows the same decision and question ids as **Not ready** with
copy disabled. It never shows `review missing` or `review stale`, which it cannot compute without
`--unattended`: when that is the only refusal the page carries no build prompt
and no **Not ready** ids, and the `not ready: review missing` line `/slice`
prints is the record — run `/spec-review`, then `/slice` again.

The closing fenced block of § Build Order. Template must stay byte-for-byte
identical to `<this skill>/references/build-prompt.md`.

Build prompt:

```
Invoke `/build` for `specs/<feature>.md`.
Plan: `## Plan: <feature>` in `tasks/plans/<feature>.md`, <N> slices, ready set <1, 2>.
Files: <implementation_paths, comma-separated>.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A parallel-dispatched slice edits only its Surface in § Build Order; any slice reports a file outside it as a `[SURFACE]` line.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: <one line per § Decisions row the builder must keep; omit the field when none>
```

Everything in it is read off the spec and the plan block; nothing is asked.
The instruction lines are fixed text; `Constraints:` is the one free slot.

### 6. Render the visual plan and stop

The page is rendered here, not by the caller, so a standalone re-run after a
change request lands the Build Order and the page that shows it together.
Before rendering, apply `/visual-plan` § *Skip when trivial*; when it skips,
print its `Skipping visual-plan: <reason>` line instead of running the command:

```bash
python3 <this skill>/../visual-plan/scripts/plan_render.py specs/<feature>.md -o specs/<feature>.plan.html
```

Required output: `✓ Visual written: /absolute/path/specs/<feature>.plan.html`

It runs after the readiness gate, so the page carries the prompt fence Step 5
wrote, or shows the decision and question ids as **Not ready** when the gate
refused on them (never `review missing`, Step 5). A refusal
prints `<spec>:<line>: <reason>` and writes no page: fix that line in the spec
and re-run `/slice`. Every re-run re-renders, so the page and its spec hash
never trail the spec a change request edited. The page is committed beside
the spec, not gitignored — approval attaches to it.

### Required output

```
✓ Build Order written: <abs spec path>
✓ Plan written: <abs plan path>
✓ Visual written: <abs page path>
Spec and plan are ready to be built. Start a fresh session with this prompt:
<build prompt, verbatim>
```

or, when the readiness gate refuses:

```
✓ Build Order written: <abs spec path>
✓ Plan written: <abs plan path>
✓ Visual written: <abs page path>
not ready: <ids>
```

When the skip gate skips, the `✓ Visual written:` line is
`Skipping visual-plan: <reason>` instead.

`/slice` never files anything itself; the caller relays the prompt as the
last thing its session says.

## Edge Cases

- **Spec changed after the prompt was printed.** Re-run `/slice <spec>`:
  the Build Order, the plan block and the prompt are all replaced in place
  and the page is re-rendered.
- **Hand-edited plan with an unordered overlap.** `slice.py ready` reports
  the pair; `/build` serializes it in table order instead of guessing.

- **How callers read a block's link.** `slice.py link --plan tasks/plans/<feature>.md --spec <spec>`
  prints `link: <state>` and `done: <yes|no>`; `<state>` is `legacy`, `issue <ref>`,
  `linked <id> <ref>` (the `<ref>` is what a PR writes after `Closes`: `owner/repo#N`
  for a URL or a qualified ref, `#N` for a bare number), `unlinked <id>` (a feature
  row whose tracker closes nothing from a PR, a local task, reads `unlinked` too: the
  upsert is idempotent and no keyword is written) or `none`
  (no feature link). A malformed link (two feature links, a feature row with no
  task-id, an `> Issue:` ref no provider can turn into a closing reference, two
  plan blocks naming one spec) or an unparsable row inside the block exits 2 with the problem, as `ready`
  does; `validate` reports it with exit 1. A malformed row in another spec's block
  refuses nothing here.
  `link --plans tasks/plans/` reads every plan file instead of one. Without
  `--spec` it prints one `<spec> link: <state> done: <yes|no>` line per
  plan block that names a spec, or, when any block is malformed, every refusal on
  stderr, no line on stdout and exit 2.

## Integration

- **Called by**: `/plan` Step 3 and `/system-design-planning` Step 3.5.
- **Calls**: `/task-registry` (one dry-run `upsert` to mint the feature id)
  and `/visual-plan`'s renderer, `plan_render.py`, under its skip gate.
- **Precedes**: `/build`, which reads the plan block's slice rows and the
  Build Order's Surface column, one slice at a time.

## Key Principles

- Callers pass a spec path and know nothing about sizing or ordering.
- `/slice` files nothing: the one feature upsert belongs to `/build`'s
  pre-flight, in a session a human started with the build prompt.
- One ceiling, stated once, in `references/sizing.md`.
- The plan block's `- [ ]` row is the registry's row; the surface lives
  once, in the spec's § Build Order table.
- No caller renders in this step's place: the page lands with the Build Order
  it shows on every run, including a standalone re-run. `/system-design-planning`
  Step 6 re-renders only because its Steps 4 and 5 edit the spec afterwards.
