---
name: go
description: "Natural-language front door: give a goal in plain words and it picks one lane from the lane catalogue, prints a [ROUTE] line and runs the skills that lane names. Use when starting interactive work and the right slash command is not obvious."
argument-hint: "<goal — free text; may carry #issue, a PR URL or number, pasted error text, or a constraint>"
disable-model-invocation: false
harness: universal
---

# /go — Natural-Language Front Door

## Overview

`/go <goal>` is the one command to remember for interactive work. It matches
the goal to a lane, prints the route, records the lane's steps, and runs the
skills the lane names. It adds no review, build, verification, or confirmation
logic of its own: every gate the human meets belongs to a skill the lane
invokes (`/plan`'s build prompt, which a human crosses by starting a fresh
session, `/debug`'s root-cause prelude, `/system-design-planning`'s
**approved**). Every code-changing lane passes through exactly one of them by
construction. For an ownerless lane the plan handover is honoured as § *Crossing the plan
handover* says.

A **lane** is one markdown file in the task-registry skill's `lanes/` directory
(specs/lane-catalogue.md): its frontmatter carries the cues `/go` matches, an
issue's labels among them, and its numbered steps are what `/go` records.

**From an issue trigger.** A harness that starts a session on an issue event
(Claude Code's GitHub issue trigger, for one) uses `/go #N` as the prompt and
says in it that nobody is watching. That is the whole integration: the harness
decides when and how the run starts, and `/go #N` routes it like any other
goal.

## The Iron Law

Nothing happens before the [ROUTE] line, and /go itself never asks the human a question.

The line makes a misroute visible in the transcript the moment it happens, not
after the work. Questions belong to the chain skills, which already own them.

Matching is how the line is computed, not an action the law forbids: the
registry commands in step 1 each read and change nothing. Everything
else — reading the code, writing the lane block, invoking a skill — waits for
the line. A refusal (exit 2 from either command) is printed in place of the
line: the request was not routed, so there is no route to print.

## The Process

### 1. Match

**Issue reference first.** If the goal carries `#N` or a tracker URL the
registry understands, read the issue:

```bash
python3 <this skill>/../task-registry/scripts/task-registry.py show '#N'
```

| Result | Route |
|---|---|
| exit 0, an open `status:` (`open`, `in_progress`, `blocked`) | Match the issue against the lanes below: its `labels:` against each lane's `cues:` **first**, then its title and body. A label match wins over the text, so a `bug`-labelled issue titled "Add a retry" is `fix`. Name the matching labels in `reason:`; `<ref>` is the issue reference. |
| exit 0, a terminal `status:` (`done`, `cancelled`) | The issue is closed. Unattended: stop non-zero, naming the issue. Attended: say so and route on the goal text alone. |
| exit 1 | Unknown reference, or the tracker did not answer. Unattended: stop non-zero, naming the reference. Attended: say so, route on the goal text alone, and quote the reference in `reason:`. |
| exit 2 | Misconfigured tracker. Refuse the request, attended or not: print the registry's message verbatim and name the configuration file (`task-registry doctor` reports which one resolved). A misconfigured tracker is never routed around. |

A run is unattended when its prompt says nobody is watching or its caller
declares it.

**Then read the lane catalogue** and pick exactly one lane:

```bash
python3 <this skill>/../task-registry/scripts/task-registry.py lanes
```

It prints one block per lane: its `cues:` — the goal phrases and issue labels
that pick it — its chain, and what it ends with. Match the goal (or the issue)
against the `cues:` lines. `lanes` reads no tracker, so a configuration fault
never blocks a question about how the code works; it exits 2 only when a broken shipped lane file makes
the catalogue itself unreadable, and that too is printed verbatim and never
routed around.

**Precedence when two lanes match.** `investigate` is decided first, by what
the human wants back: a goal that asks a question and no change is
`investigate` even when it pastes error text, and a goal that asks for the
error to go away is `fix`. A goal that asks how fast something is, or asks
for a performance audit, is `perf`, not `investigate`: its answer is a
measurement, not a cited read, and the `perf` lane's step 1 picks Audit or
Debug mode. Among the change lanes, `fix` outranks `perf`,
`perf` outranks `simplify`, `simplify` outranks `refactor`, and anything with a
defect cue outranks `improve`.
`plan` is picked only when the goal asks for a spec or a decision and no
implementation. `none` is the fallback when nothing matches or the goal is too
large or unclear to be one lane. `reason:` names the tie it broke.

**Constraints travel.** On a goal that asks for a change, "don't change any
code yet" and "repro first" go into the first chain skill's problem statement,
never into a lane downgrade. A read-only goal that names an open bug issue
still runs `lane=fix`: `/debug`'s prelude is read-only until the human
confirms a candidate, so nothing is lost.

**Resolve the lane before writing anything.** Fetch the chosen lane's playbook:

```bash
python3 <this skill>/../task-registry/scripts/task-registry.py lanes <lane>
```

It exits 2, naming the skill, when a chain step is not installed under
`.agents/skills/` — the one canonical tree. That refusal is printed in place of
the route: a missing step is found before work starts, not at the step.

**Emit the route**, on its own line, before any other action:

```
[ROUTE] lane=<lane> | chain=<skill, skill, ...> | reason: <one sentence>
```

`chain` is the chain the `lanes` output printed — the skill steps' names, in
order.

### 2. Record

Append one block to `tasks/lanes/<branch-slug>.md` (create it if absent; the
branch slug is the current branch lowercased, every run of characters outside
`[a-z0-9]` one `-`, as `specs/per-session-task-files.md` § Inputs defines it):
the heading, one key line, then the
playbook's numbered steps copied verbatim from the `lanes <lane>` output, with
`<ref>` replaced by the goal (or the issue reference, when the goal carried
one):

```markdown
## Lane: investigate — why does the cache entry survive logout
<!-- go lane=investigate chain=how,why date=2026-12-22 -->
1. Restate the question as a falsifiable claim and name the files it turns on
2. `/how why does the cache entry survive logout` — the question asks how it works or where it belongs; its explanation answers it — optional — skip: one file, answered from source
3. `/why why does the cache entry survive logout` — the question asks why it is this way; its cited read answers it — optional — skip: asks for runtime behaviour, not design rationale
4. Read those files; quote the lines that answer it
5. Trace one live run if the code alone is inconclusive — skip: answered from source
6. Reply with the cited answer
7. `/checkpoint` — keep the answer on disk, only if the human asks — optional
```

The key line is exactly `<!-- go lane=<lane> chain=<chain> date=<YYYY-MM-DD> -->`:
the `[ROUTE]` line's lane, its chain with the spaces after the commas removed
(`chain=` stays empty for a chain with no skill), and today's date.
`/wrap-up-session` hands the file to `run_ledger.py record --lane-from`, which
stores the newest lane this branch added in the run record, so the key line is
never edited or reformatted.

Plain numbered lines. Never checkbox rows: the session banner counts every
`[ ]` row in that file as open work, so a checkbox lane row would read as a
task. The block is a record of what `/go` chose,
not a task list. A step the agent decides not to run keeps its line with
` — skip: <reason>` appended; it is never deleted. That append and the
` — handed over: build prompt` append (step 3) are the two edits `/go` makes
to a block after writing it — it never reorders, deletes, or rewrites a
line — and a second `/go` appends a second block and leaves the
first as written; its unfinished steps are the record of where that lane
stopped.

### 3. Run the chain

Follow the steps in order. They invoke the existing skills as the playbook
names them; those skills persist their own state (`[ ]` and `[~]` rows, specs,
debug documents, PRs) and stop at their own gates. An inline step (one that
does not open with a skill) is done in place. A step whose case does not apply
— `babysit`'s `/debug` when no job is red, `improve`'s `/plan` when
`/system-design-planning` wrote the spec — keeps its line with a `skip:`
reason, which is the step ledger's own convention. At the planner step of an
ownerless lane (`improve`, `refactor`, `babysit`) an attended session stops at
the build prompt, per § *Crossing the plan handover*: append
` — handed over: build prompt` to each remaining line after the planner step
instead of running it, and the fresh session started with the prompt runs
them. Resuming interrupted work
needs nothing from `/go`: the session banner already opens on the first
unfinished row the chain skills wrote. When `/go` was given `#N`, it hands
`/wrap-up-session` the PR's linkage: `Closes #N`, or `--draft` and `Refs #N`
on the `plan` lane (`/wrap-up-session` § *Draft and linkage*).

### Crossing the plan handover

`/plan` and `/system-design-planning` end the planning session with a build
prompt and never build. A lane that chains a planner into `/build` crosses that
handover one of three ways:

- **A skill that owns a Step 6 override** — `/auto-push`, `/yolo` — crosses
  on its own terms; none is restated here. `simplify` never crosses: its chain
  has no planner.
- **An unattended lane run with no owning skill** — the ownerless lanes are
  `improve`, `refactor` and `babysit`; unattended is
  `<this skill>/../wrap-up-session/references/unattended.md` § *What
  "unattended" means*. The run prints no build prompt and `/build` runs in
  place, in the same session. The issue `/go` was given (`#N`) is the plan's
  feature issue: `/slice` writes it as the block's `> Issue:` line, so
  `slice.py link` prints `issue <ref>` and the pre-flight files nothing. The
  same override covers `/system-design-planning`'s hand-over. It is one of the
  named exceptions to the fresh-session rule (`AGENTS.md` step 3). The planner's
  review step runs `slice.py review-trigger --spec specs/<feature>.md --unattended`
  and its slice step `/slice specs/<feature>.md --unattended`, so the spec is
  always reviewed before the in-place build (specs/spec-review-trigger.md D3).
- **An interactive lane run with no owning skill** — the handover is honoured:
  the build prompt stays the session's last message, `/go` appends
  ` — handed over: build prompt` to each lane line after the planner step, and
  its reply precedes the prompt. The build session runs those steps.

**No caller crosses a `not ready:` line.** When `/slice` prints
`not ready: <ids>` in place of the build prompt — a `/spec-review` row left
`open`, or a review that did not run — every way above stops there: an
attended run puts the rows to the user, and an unattended one builds nothing
and reports the line. An override never answers a row whose ID begins `RV`;
only the user settles one, on option A or B.

An in-place build runs in a context the planning already fills, which is the
case `/build` § *Who implements a slice* delegates for: its slices usually go to
a sub-agent with a fresh context. The `plan` lane stops at its planner, so none
of this applies to it.

### 4. Reply

Every lane ends with: the lane taken, the steps run and skipped, and the
evidence the playbook's *Reply* section names. On a handed-over lane the
reply precedes the build prompt, which stays the session's last message.

## Lanes

The lanes live in the task-registry skill, not here, because the registry is
what both routers already call and it validates every lane at load: the
filename is the name, every frontmatter key is one the registry knows, and no
step may be a checkbox row. The
chain is derived from the steps — a step that opens with a backticked skill is
a skill step, unless it ends ` — optional` — so there is no second statement of
it to drift. `tests/test-lane-catalogue.sh` pins the shipped catalogue; this
skill's own test, `tests/test-go-lanes.sh`, pins that this file consults the
registry and carries no lane table of its own. Lanes ship as written; no
project configuration changes a chain.

## When NOT to use

- **From a skill with a fixed pipeline.** `/sweep`, `/yolo`, `/auto-push` and
  `/make-it-simpler --weekly` run their own steps; there is no goal to match,
  and `tests/test-go-lanes.sh` pins that none of them names `/go`.
- **When the skill is already obvious.** Typing `/plan` or `/debug` directly is
  unchanged. `/go` is an entry point, not a wrapper the other skills depend on.

## Integration

- **Calls**: `task-registry show` for issue references, `task-registry
  lanes` for the catalogue, and whatever skills the chosen lane's steps name
  (`/debug`, `/plan`, `/build`, `/quality-gate`, `/receive-review`,
  `/wrap-up-session`, `/grilling`, `/system-design-planning`, `/how`, `/why`,
  `/checkpoint`).
- **Called by**: nobody. A person types it, or a harness's issue trigger uses
  `/go #N` as its prompt.
- **Writes**: one lane block per invocation in `tasks/lanes/<branch-slug>.md`,
  one file per branch so two branches never conflict, under every provider. Its
  key line is read by `run_ledger.py record --lane-from`. Reads nothing back from it.
