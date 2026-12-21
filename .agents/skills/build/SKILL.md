---
name: build
description: Execute the task plan in tasks/plans/<feature>.md autonomously, closing each slice on passing tests, building slices in this session and delegating only disjoint parallel slices or work that would crowd its context. Use in the session the build prompt starts.
argument-hint: ""
---

# /build — Autonomous Build Orchestrator

Execute the full plan from `tasks/plans/<feature>.md` autonomously, from `/plan` (design) to `/wrap-up-session` (close).
A slice closes on evidence: every acceptance criterion has a passing test and the declared checks exit 0.

## Model Routing

Sub-agent tiers are `<this skill>/../../references/model-routing.md` § *Tiers*; it is the one
routing table, so none is copied here. Each dispatch is a general agent at a tier, § *Agents*
there names the agent each harness dispatches for one, and a delegated slice runs at Builder
tier with the brief `<this skill>/references/delegated-slice.md`.

Tiers are a cost policy: run each job on the cheapest tier that does it well, and pay for a
stronger one only when the cheaper one has shown it cannot.

## When the evidence stops changing

Judge a failing fix by what its proof showed, never by how often it failed. An attempt that teaches something is
progress however often it fails; an attempt that teaches nothing earns one change of strategy, then a blocker.

**An attempt** is one hypothesis, the change made to test it, and the smallest direct proof that exercises it: the
failing test, the reproduction, or the command that shows the behaviour. Running a suite or waiting for a reviewer, CI
or a background job is a wait, not an attempt, and a wait that times out says nothing about the hypothesis.

**Progress is new evidence.** An attempt makes progress when its proof shows something the earlier ones did not: the
hypothesis is disproved, the failure changes or moves later, or another criterion goes green. A fix that turns one
criterion green and breaks another moved the failure, so it is progress too. Progress earns no acceptance: a criterion
is met only when its own direct proof passes.

**A stall is an attempt that adds nothing**: its proof shows the same failure at the same place as the attempt before,
or it restates a hypothesis a `Tried` line already ruled out. A verifier that returns GO from reading the source,
while no new behaviour was shown, is a stall too: it adds no evidence and no acceptance.

**A failed attempt leaves one line on disk**, under its slice heading in the plan file, so the next attempt, a resumed
session and the eventual blocker read what was ruled out instead of re-deriving it (a passing attempt needs none: the
Handover records it):

```
> Tried: <hypothesis> | change <what changed> | proof <command> | showed <what the proof showed> | owner <product|verifier|environment|external>
```

**On the first stall, change the strategy once**, and name what will be different. The new strategy follows the
evidence:

- in place: a hypothesis in another component, or a narrower proof;
- a fresh context: `/refresh`, then the next attempt from the durable record;
- a stronger builder: the escalated fix, `ceiling (builder floor)` on Claude Code because Builder and Reviewer both
  resolve to `sonnet` there (`<this skill>/../../references/model-routing.md` § *Floors*); the harness mechanics are
  `references/harness-dispatch.md` § *Codex: escalated fix (Model Routing)* and
  § *Pi + OpenRouter routing (Model Routing)*;
- a fresh-context diagnosis: one dispatch at the same `ceiling (builder floor)` with `references/delegated-slice.md` and
  the `diagnose` work type, given the `Tried` lines and the failing proof, returning a root cause and the next
  hypothesis without editing.

A reset that dispatches (the last two) never runs on the model that stalled, and its brief starts with the `stalled:`
line it answers. When the floor resolves to the stalled model (a session that stalled above Builder tier), the reset
is one of the first two. A record of the reset is a `Tried` line whose hypothesis reads `reset: <what changed>`.
**Review never stands in for proof**: a source review at the reset can redirect the work, but a required test or
runtime proof is still required, and a GO from a reviewer that read the code meets no criterion.

When the evidence points at the spec or the design rather than the fix (each fix exposes new coupling, needs a large
refactor, or moves the symptom elsewhere), ask the user instead of resetting; unattended, that question becomes the
blocker line. A stall after the reset ends the work with this line, under the slice heading as § *A blocked exit ends
the slice* places it:

```
> Blocked: <blocker> (owner <product|verifier|environment|external>) | tried: <the Tried lines, by hypothesis> | needs: <the next decision> — <who decides>
```

**Each failure has an owner**, and the owner decides the next move:

- `product`: the code under change fails its criterion. Fix the product.
- `verifier`: the test, fixture or check is wrong or cannot reach the behaviour, including a proof that passes and
  fails on the same tree. Repair the proof without weakening what it asserts; a verifier repair earns no acceptance,
  since it showed no new product behaviour.
- `environment`: a missing service, credential, runtime or an unsupported host. Report it as a blocker with the
  exact command and evidence.
- `external`: a provider, a third party or a promise someone outside the session owns. Report it as a blocker naming
  that owner.

## Step 0.5 — Isolation

Decide **before** the green baseline whether this build runs in a git worktree.
Pairs with `/wrap-up-session` § *Worktree integration*, which merges and removes it.

**Enter a worktree if ANY of these hold:**

- Invoked from `/yolo`, `/auto-push`, or an unattended routine run — nobody
  is watching to notice a stray checkout
- Another agent session is active in this clone
- The plan regenerates committed fixtures or snapshots
- the plan file has more than 6 open tasks (long enough to straddle a merge)

**Otherwise stay in the clone** and say so in one line. A short supervised build
does not earn the setup cost.

**How:** prefer the harness-native `EnterWorktree` tool where available — this
skill instructing it is what authorises that tool. Otherwise:

```bash
<this skill>/scripts/bootstrap-worktree.sh <branch>
```

Do not use a bare `git worktree add`. A fresh worktree has no `node_modules` and no `.env*`, and a suite that gates on
an env file will **skip** those tests and report green. The script symlinks and copies both, and warns when it cannot.
Count the tests, not the exit code.

**What a worktree does and does not buy you.** It prevents *interference* — one agent's `checkout` rewriting files
under another's running session. It does nothing for *merge conflicts*, which come from two branches editing the same
lines and are identical however many directories were involved. It can even make them larger, since agents in separate
trees never see each other's work in progress and drift further before finding out. Merge `main` in frequently.

## Pre-Flight Checks

1. Verify the plan file `tasks/plans/<feature>.md` exists and has pending `[ ]` tasks
   - If empty or missing: **STOP** — run `/plan` first
2. Read the spec from `specs/` that matches the current plan
   - If no spec found: **STOP** — run `/plan` first
   - For UI work, run the UI brief and concept-approval checks in
     `<this skill>/references/design-stack-gates.md` § *Pre-Flight: UI brief and concept approval* before any source edit.
3. **Link the feature issue** when `slice.py link` prints `unlinked <id>` — see
   *Pre-Flight: Link the Feature Issue* below. Do this before the green baseline.
4. Grep `tasks/solutions/` frontmatter (`problem_type`, `module`, `tags`) for learnings relevant to the plan's target area
5. Load `tasks/project-context.md` if it exists (architecture, protection list, conventions)
6. Identify the project's test runner (check `package.json`, `Makefile`, `pyproject.toml`, etc.)
7. Record the **base SHA** (`git rev-parse HEAD`). Select the baseline with
   `python3 <this skill>/../wrap-up-session/scripts/batch.py mode baseline`.
   A worker launched with `JPLUGIN_BATCH_ID` gets `skip`. Continue to affected
   tests and leave the full suite to the coordinator. A solo session gets
   `full` and establishes a **green baseline** once through
   `<this skill>/scripts/cached-suite.sh -- <full-suite command>`.
   Use the `Full suite: <command>` line below the `AGENTS.md` end marker
   verbatim, or the runner step 6 identified. A green run of the same command
   and tree is reused. `/yolo` and `/auto-push` leave the baseline to this step.
   The pre-push check belongs to `/wrap-up-session` § *Full suite*.
   - If the baseline runs and fails: fix or flag to user before proceeding
   - Resolve the **affected-test command** every later checkpoint runs: the
     `Affected tests: <command with {base}>` line below the `AGENTS.md` end
     marker, with `{base}` replaced by the base SHA (in this repository,
     `bash tests/affected.sh --run {base}`). Run it through
     `cached-suite.sh -- <affected-test command>` too, sharing the suite
     slots and reusing a green result on an unchanged tree. When a
     project declares none, run the test files that cover the changed paths
     and name them in the log line.
8. **Classify acceptance criteria** — for each AC in the spec, tag as `logic | integration | user-facing`:
   | AC type | Signals |
   |---------|---------|
   | `logic` | Pure functions, validators, transforms, utilities — no I/O |
   | `integration` | API endpoints, DB queries, service-to-service calls, background jobs |
   | `user-facing` | Auth flows, form submissions, navigation, UI state, anything a user sees or clicks |
   When an AC mixes types, classify by the highest tier (`user-facing` > `integration` > `logic`).

**Wait for the background test task.** Launch full, affected, and targeted test commands through
`cached-suite.sh -- <command>` as a background task (`run_in_background` on Claude Code) and wait for its completion
notification. The wrapper runs one suite at a time per clone: it waits for the running suite and reports when it starts.
`CACHED_SUITE_MAX_WAIT_SECONDS` changes the three-hour wait. While the task runs, do only work that leaves the working
tree alone. Never wait in a foreground `sleep` or agent-side poll loop.

**A refusal is not a test result.** Exit 3 with `cached-suite: a suite is already running` on stderr means nothing ran:
never treat it as a failure to fix: it is a wait, not an attempt (§ *When the evidence stops changing*). Report the
timeout the wrapper printed.

### Pre-Flight: Link the Feature Issue

This session exists because a human started it with the build prompt, which
is the authorization the planning session did not have. Run
`python3 <this skill>/../slice/scripts/slice.py link --plan tasks/plans/<feature>.md --spec specs/<feature>.md`
and act on the first word of its `link:` line (`issue <ref>`, `linked <id> <ref>`,
`unlinked <id>`, `legacy` or `none`; `<ref>` is `owner/repo#N` for a URL or a
qualified ref, `#N` for a bare number; a feature row linked only to a local task reads `unlinked`). A malformed link (two feature links, a feature row with no
task-id, an `> Issue:` ref no provider can close, two plan blocks for one spec) exits 2 with the refusal: stop and report it. Only `unlinked <id>` runs
one upsert, of the `<id>` the line printed, never one re-derived from the spec;
`issue`, `linked`, `legacy` and `none` mean there is nothing to do:

```bash
python3 <this skill>/../task-registry/scripts/task-registry.py upsert <id> --spec specs/<feature>.md --title "<feature>" --apply --approve
```

`--approve` is passed when the build prompt authorized the build; `/yolo` and an unattended lane run
(`<this skill>/../wrap-up-session/references/routines.md` § *Crossing the plan handover*) omit `--approve`, so the
write lands like every other unattended write on a project that requires approval. A result of `local-pending` prints
`feature issue pending: <reason>`; a failure prints `feature issue not filed: <reason>`; the build continues on both.

A `## Plan:` block with no `### Slice` headings is one **implicit slice** whose surface is the spec's
`implementation_paths` frontmatter, so every plan written before this spec still builds.

## Phase 1 — Slice Execution (TDD Loop)

Process every open slice in the plan file without pausing for user confirmation between slices. The `- [ ]` row under each `### Slice n/N` heading (written by `/slice`) is the
**slice header**: the registry's row for that slice, not a task of its own.
Mark it `[x]` at Slice Close and never dispatch a coder against it. For an
older plan block see *Legacy block* at the end of this phase.

**Route every slice before it starts** — one slice or many: run
`slice.py ready` (below) first. `.agents/` is a dot-directory that a bare `ls`
hides: a script `test -f` cannot find stops the build, never a reason to skip
the step it serves.

### Parallel Dispatch Assessment

Get the ready set instead of guessing independence from prose:

```bash
python3 <this skill>/../slice/scripts/slice.py ready --plan tasks/plans/<feature>.md --spec <spec>
```

This prints each ready slice with its surface and every intersecting pair; a slice carrying `> Blocked:` prints as
`blocked: <n> <name>` and every slice its `Blocked by` chain reaches as `waits: <n> <name> on blocked <m>` — neither
is dispatched. Phase 1 ends when `ready` names no ready slice; blocked and waiting slices stay `[ ]` and incomplete.
Phases 1.5–5 run over closed slices only; with none, skip their completed-work checks and proceed to Phase 6's blocked
report. Disjoint ready slices dispatch in parallel; an intersecting pair with no blocker between them is a plan defect
— serialized in table order and reported, never guessed. Re-run `ready` after every slice closes to pick up the next
batch.

**If 2+ ready slices are disjoint**:
1. Dispatch one sub-agent per slice, passing
   `isolation: "worktree"` on each `Agent` call **when the slice writes files**.
   Independence assessed at plan time is a prediction; worktree isolation makes
   it structurally true, so a mis-grouping surfaces as a merge conflict you can
   see rather than two agents silently overwriting each other.
2. Before dispatching, give every sub-agent an explicit "stop and write partial
   work" escape hatch, and arm a stall monitor. A hung agent
   returns nothing, so null-check fallbacks never fire and the batch never finishes.
   See `<this skill>/../../references/subagent-resilience.md`.
3. Take each result as it lands. When one fails in a way that makes the others' work moot (the
   spec or a shared assumption is wrong, the base is broken, `GATE_TAMPERED`), stop the rest of
   the batch (`TaskStop` on Claude Code) before any cleanup. Leave their headers `[ ]` and give
   each `> Blocked: moot — slice <n> <reason> | tried: attempt <k>, stopped | needs: <the fix>`,
   so `ready` does not dispatch them again on the same wrong premise. A failure local to its own
   slice lets the others finish (resilience Rule 2). Check for file conflicts once every agent
   has returned or stopped.
4. Run the affected-test command **centrally, once** — never instruct the sub-agents to
   run it themselves. Fanning verification out to every agent multiplies context
   for no added signal and is a known way to lose a whole fleet to autocompact
   thrashing. Isolate the *edits*, centralise the *verification*.

**Who implements a slice.** This session implements a slice itself by default. A sub-agent costs more than it looks: it
starts on an empty context, re-reads the spec and code this session already holds, and its tokens add to the session's
bill, so for one slice at a time it buys nothing. Delegate only when it buys something — **parallelism**: two or more
ready slices are disjoint, one sub-agent per slice (above); or **context**: doing the slice here would crowd out what the
rest of the build needs, as in a build run in the session that planned it (`<this skill>/../wrap-up-session/references/routines.md`
§ *Crossing the plan handover*). A lone ready slice, and each slice of a serialized pair (an intersecting pair with no
blocker between them), runs one at a time in table order through Steps 1–3 below, in the main tree. Verification stays
central either way. Where the harness has no sub-agents, disjoint slices run one at a time inline and the build says so in
one line. A slice whose heading carries `> Candidates: <N>` runs N Builders through `candidates.py` — `open`, one Step 1
dispatch per worktree, then `rank`, which applies the winner; `discard` if the build stops between them:
`<this skill>/references/candidates.md`. The fresh-context reviewer in `/quality-gate` stays a dispatch: it buys
independence from the author's context, not capability.

Before each slice starts (once per parallel batch), record the **gate base**:
`python3 <this skill>/../quality-gate/scripts/gate-integrity.py --snapshot` (`<this skill>/references/gate-integrity.md`).
Then write it to disk: at the end of each started slice's section, built here or delegated,
append `> Dispatched: attempt <k> · gate base <tree> · <UTC time>`, adding `· worktree <path>`
for a dispatch with worktree isolation. `<k>` counts that slice's `Dispatched` lines, this one
included. Each line is its own blockquote, a blank line apart from the rows and any `> Handover:`,
and never part of the Handover that later slices and the PR body copy. When that attempt's work
returns, whatever its outcome, append ` · returned <UTC time>` to its line. Earlier lines stay.
A Step 3 repair dispatch adds its own line, with the slice's gate base. It is the only record of
an in-flight slice that survives a crash, and `references/run-ledger.md` (*Counting `attempts`*) counts it.

**Resuming a crashed slice.** An open header (`[ ]`) whose last `> Dispatched:` line has no
`returned` was in flight when a session ended. Before starting it again, gather what landed:
`git diff --quiet <gate base> <new snapshot> -- . ':(exclude)tasks/'`, where the new snapshot is
a fresh `gate-integrity.py --snapshot` (`tasks/` holds this very line, so it always differs), plus
`git status --short` and the worktree its line names. No source change and no leftover worktree
mean nothing landed: read the slice's `> Tried:` lines, then start attempt `<k+1>` with a strategy none of them
names (resilience Rule 3); `Dispatched` lines record dispatches, not attempts. Anything
else means work landed: read it, run Slice Close's checks on it and finish from there instead of
redoing it. Before a push, PR or comment, re-read GitHub for one this run already made, and
before an issue upsert or claim, `/task-registry show <task-id>` (resilience Rule 6).

### Step 1 — Implement the Slice

Before either path, read the whole `> Handover:` blockquote (every `>` line) of each slice this one is blocked by,
and for UI work recheck the design approval receipt and the concept digest
(`<this skill>/references/design-stack-gates.md` § *Pre-Flight: UI brief and concept approval*) immediately before
the first source edit or the dispatch; a mismatch stops the UI slice. Built here or delegated, a slice follows the same
rules the delegation prompt below lists: a passing test per criterion, `/tdd` for its `Test first` criteria, edits inside its Surface, the blocked exit. When the slice is delegated, dispatch a Builder-tier agent whose prompt names `<this skill>/references/delegated-slice.md` as the brief to read first and the work type: `backend` (API, database,
auth, business logic, or cross-cutting), `frontend` (UI components, styling, client state) or `debug`.

**Delegation prompt must include** (a delegated slice only):
- The slice's Delivers (§ Build Order) and the acceptance criteria its row
  lists, copied from the spec
- The relevant spec section from `specs/`
- Paths to related source files
- The slice's `Test first` cell from § Build Order (`—` or absent: none marked) and the instruction: "Every acceptance criterion needs a test that passes when you return; you choose whether the test or the code comes first. Run the criteria the slice's `Test first` cell lists through `/tdd`: failing test first, then minimal implementation, then refactor"
- The slice's Surface from § Build Order, with the rule: edit only inside
  it; a file you must touch outside it is reported as
  `[SURFACE] +<path> | reason: <one sentence>` and the work continues
- The `> Handover:` blockquote (every `>` line) of each slice this one is blocked by, verbatim
- For frontend implementation: the context in
  `<this skill>/references/design-stack-gates.md` § *Delegation context*
- The escape hatch from `<this skill>/../../references/subagent-resilience.md` Rule
  1, and the instruction to list unfinished acceptance criteria under
  `## Not finished`
- The blocked exit, `<this skill>/references/harness-dispatch.md` § *Blocked exit*:
  `[BLOCKED] <reason> | tried: <…> | needs: <…>` — BLOCKED is an acceptable result; a deleted or weakened test is not

**Role-based context injection from `tasks/project-context.md`** (if it exists):

| Work type | Sections to include |
|-------|---------------------|
| `backend` | `[ARCHITECTURE]` + `[PROTECTION]` + relevant functional requirements |
| `frontend` | `[ARCHITECTURE]` + `[PROTECTION]` + `[CONVENTIONS]` + relevant requirements |
| `debug` | Failing test + relevant code only |

Do not pass the full project-context to every agent — extract only relevant sections. For bulk artifacts (logs, long command output), follow `AGENTS.md` § *Large-Artifact Handoff* — truncate-with-pointer, never inline.

**Ambiguities go to disk as they arrive.** When a slice's work returns — this session's own, or any dispatch (a delegated slice, a Phase 2–4 repair) — first copy every line of its output that starts with `[AMBIGUITY]` verbatim into the plan file, as a
`> [AMBIGUITY] …` line after the last `>` line (else the rows) under this plan block's heading for the slice it
served — the `### Slice N/N` heading once every slice has closed. A compaction (auto, manual, or idle while a
background suite runs) summarises agent output away, so every later reader — Phase 3's deferral list, Phase 4.5 — reads only the file.

**A blocked exit ends the slice.** When the slice's work (this session's or a dispatch's) ends on a line that starts with `[BLOCKED]`, copy it under the
slice heading as `> Blocked: <reason> | tried: <…> | needs: <…>`, the last line of its `> Handover:` blockquote; then
dispatch nothing more for it — no Step 3 attempt, no escalation — leave the header `[ ]` and re-run
`ready`. From a Phase 2–4 repair it stops that repair and never reopens a closed slice.

### Step 2 — Per-Slice Spec Compliance Check (inline, no agent)

Before Slice Close, read the slice's diff against its acceptance criteria in the spec. The check passes when every
criterion is addressed by the change and names the test that exercises it; each gap, a criterion with no test included,
is fixed (or sent back to the implementing agent when the slice was delegated) and the check repeated. Slice Close's
affected-test run shows those tests pass; the `/quality-gate` tests lens checks independently.

### Step 3 — Fix Failures

If a criterion fails, fix it with the full failure context — here, or through a Builder-tier dispatch with the `debug`
work type when the slice was delegated — until the slice's criteria are green; § *When the evidence stops changing* bounds it.
A dispatch that returns `stalled:` under `## Not finished` stopped at its first stall: write its `Tried` lines and
own the one reset.
The affected-test command runs once, at Slice Close. A slice blocked by a previous failure is noted and skipped for the
next unblocked one. Then go to Slice Close, the only place a header is marked `[x]`.

### Slice Close

Slice Close fires when the slice's work returns with every acceptance criterion of the slice exercised by a passing
test, and each `Test first` criterion run through `/tdd`:

```bash
python3 <this skill>/../slice/scripts/slice.py check --spec <spec> --slice <n> --base <sha>
```

This matches `git diff --name-only <base>..HEAD` against the slice's declared surface and prints `undeclared: <paths>`
and `untouched: <globs>`, exiting 0 only when both are empty. Informational — nothing stops on a non-empty report;
fold the result into the handover below and the Phase 4.5 batch; exit 2 is bad input.

**Declared checks.** Next run each `Lint: <command>` and `Typecheck: <command>` line below the `AGENTS.md` end marker,
directly rather than through `cached-suite.sh`: they take seconds and hold no suite slot. A check that exits non-zero
sends the slice back to Step 3 with the tool's own output as the failure, and `slice_outcome.py` does not run until
every check exits 0; fix a lint or type error directly, with no regression test first. A parallel batch runs them once,
centrally, with its affected tests. A project that declares neither line gets no static check: never search for a linter
or guess a command, because a check runs only with a command a human chose. `slice_result=True` therefore means the
checks passed too, and the handover gains no line for them. Then record the slice's three outcomes — the script runs the
affected-test command itself, once, centrally:

```bash
python3 <this skill>/scripts/slice_outcome.py --agent <true|false|unknown> \
  -- <this skill>/scripts/cached-suite.sh -- <affected-test command>
```

`--agent` is the implementer's claim — the dispatch's report, or this session's own when it built the slice: `true` = every criterion reported green, `false` = any under
`## Not finished`, `unknown` = no usable report. `verification_result` is the exit status of the
script's own run; a sub-agent's quoted test output never closes a slice. Only exit 0
(`slice_result=True SUCCEEDED`) closes it: exit 1 (`VERIFICATION_FAILED`, `AGENT_FAILED`) goes back
to Step 3; exit 3 (`Unknown`) leaves the header `[ ]` until the check can run.

Then `python3 <this skill>/../quality-gate/scripts/gate-integrity.py --base <gate-base> --spec <spec> --slice <n>` runs
against the slice's gate base, never the session base SHA; a parallel batch passes `--slice` once per slice.
Exit 1 (`GATE_TAMPERED`) stops the slice: the header stays `[ ]`, the handover records `unfinished: GATE_TAMPERED <paths>`.
Exit 3 goes on `> Surface:` as `gate integrity: not checked — <reason>`, never as clean (`references/gate-integrity.md`).

Write a `> Handover:` blockquote under the slice heading, after its rows and above any `> [AMBIGUITY]` lines already there
(they stay its last lines, outside the five) — two to five blockquote lines, each with its own prefix:

```markdown
> Handover: landed <short-sha>..<short-sha> — what landed
> Do not re-derive: the facts the next slice must not rediscover
> Outcome: the script's last `slice-outcome: agent_result=` line without `slice-outcome: ` (agent_result=… verification_result=… slice_result=… <LABEL>)
> Surface: the `check` report (`undeclared:` / `untouched:`, or none)
> Open: one open question (optional)
```

The first three lines are required; the blockquote is the unit every reader consumes — the delegation prompt and
`/wrap-up-session` § Handovers carry the whole blockquote, never the `> Handover:` line alone. Write it for a one-slice
plan too: it is what an interrupted build's next session reads.

**Unfinished slice**: when the slice's work ends with criteria under `## Not finished` or a delegated slice's escape
hatch fired, leave the header `[ ]`, write `unfinished: <AC ids>` in the handover, and leave the slice in the next
`ready` set. Never renumber and never open a remainder slice. A header marked `[x]` with no `> Handover:` is the
**forbidden state** — Phase 6 checks every `[x]` header for its handover and reports a miss as a build failure.

The slice boundary is the checkpoint, in this order: run the declared checks, then `slice_outcome.py` (the affected-test
command against the base SHA, once, centrally); write the handover; on exit 0 only, mark the header `[x]`; log `✓ slice
<n> — <one-line summary>`. **Task-boundary checkpoint**: silently refresh `tasks/checkpoint.md` via the shared flush
(`bash <this skill>/../../hooks/pre-compact.sh </dev/null`) — no prompt, no commit — so a context compaction or
`/refresh` loses at most one slice of work. Then call `slice.py ready` again and start the next batch immediately, with
no user prompt.

**Slice status**: a new block's header carries no task id; its status lives in the one feature issue (pre-flight links
it, `/wrap-up-session` closes it). Never call `gh` or a tracker API directly; any status write goes through
`/task-registry`, gated like every other external write — dry-run unless `--apply` and the project's approval setting
allow it.

### Legacy block

A block `slice.py link` classifies as `legacy` is defined in `<this skill>/../slice/references/plan-block.md` §
*Legacy block*. Its `TDD:` rows run through `/tdd` and, when unfinished, go under `## Not finished`; each row is
marked `[x]` as it passes; Slice Close fires when its last `TDD:` row passes, and an unfinished slice writes
`unfinished: <rows>`; the forbidden state also covers a header `[x]` with a `[ ]` child row, and Phase 6 counts nested
rows.

## Phase 1.5 — Changed Verification Map

When the ready set is exhausted, classify the completed work in closed slices. If ANY acceptance
criterion is `user-facing`:

1. Invoke `/maintain-verification-skill --scope changed` with the session intent,
   base-to-HEAD diff, touched specs, and completed task entries. This idempotently
   reconciles the project-local feature map on the active branch.
2. If no project-local verification skill exists, skip maintenance, recommend
   `/create-verification-skill`, and never generate or launch it automatically.
3. Handle the maintainer outcome: `clean` and `changed` continue; `blocked` STOPS
   the build and reports the maintainer's evidence. On a `routine/fix/` branch,
   return the exact blocked evidence to `/debug`'s § *Canonical unattended
   escalation owner*; that owner invokes the registry once.

Internal-only changes skip changed-scope maintenance silently. This phase runs
before Phase 2 and the quality gate so any map edits receive both checks.

## Phase 2 — Affected-Test Validation

UI tasks with 3D or video deliverables run the design-stack gates in
`<this skill>/references/design-stack-gates.md` § *Phase 2: 3D and video gates*
before the steps below.

When the ready set is exhausted, validate the work in closed slices:

1. Run the **affected-test command** against the base SHA — every test file the
   build touched, in one run. The pre-push check is `/wrap-up-session` § *Full suite*.
   This run is not a "tests pass" claim under `/verify-evidence`, which wants
   the full suite; that claim is made after Step 6's run, never from here.
2. Confirm all tests pass and no errors
3. If anything fails: fix it (§ *When the evidence stops changing* decides when to stop), then re-run

A failing assertion is a regression and stays in this repair loop. If the test cannot start because of a practical
obstacle (missing service, credential, runtime, or fixture) after reproduction was confirmed on a `routine/fix/`
branch, return the exact command and evidence to `/debug`'s canonical owner as `verification-blocked` with
`reproduction-state=reproduced`; do not treat the environment as broken product code.

## Phase 3 — Quality Gate

Run `/quality-gate` on every file this build changed (`git diff --name-only` against the build's base), then re-run the
affected-test command and the declared checks (§ *Slice Close*) so its fixes add no regression.

## Phase 4 — Spec Validation (Persistence Loop)

Compare what was built against the original spec, in at most three rounds.

### Evidence Required by AC Type

| AC type | Evidence required |
|---------|-------------------|
| `logic` | Unit test passes (covers the function in isolation) |
| `integration` | Integration test passes (real API/DB/service interaction) |
| `user-facing` | E2E walkthrough via `/verify-evidence --scope e2e` — entry in `tasks/e2e-log.md` for current commit short-sha |

Each round re-reads the spec. First classify ACs owned by blocked or waiting slices as `⛔` (incomplete — reported,
never verified or looped). For each remaining `user-facing` AC in the closed slices, invoke `/verify-evidence --scope e2e`
unless this round already holds a PASS entry for the current commit; then mark every remaining AC `✅` (unit or
integration test), `✅✅` (e2e walkthrough) or `❌` (missing). With no `❌`, go to Phase 5. A `❌` adds tasks and loops
back to Phase 1 — unless it is the same set of failures as the previous round, or the third round has ended: then halt
and give the user the status, because another round of the same fix will not converge.

On a `routine/fix/` branch, a verification tool or environment that cannot run
is a practical obstacle: return its command, evidence, and the already-confirmed
reproduction verdict to `/debug`'s canonical owner as `verification-blocked`.
An AC that ran and failed remains in the normal loop above.

## Phase 4.5 — Ambiguity Batch Review

Per `AGENTS.md` § *Ambiguity Protocol*, sub-agents emit a single line
when they hit a question whose answer changes the implementation:

```
[AMBIGUITY] <description> | options: A) ... B) ... | picked: <letter> | reason: ...
```

After Phase 4 passes:

1. **Grep this build's plan file `tasks/plans/<feature>.md`** for lines starting with `> [AMBIGUITY]` (Step 1), never context.
2. If zero hits: skip this phase silently.
3. If one or more hits: surface them to the user as a single batch in this format:

   ```
   ⚠ Ambiguities resolved during build (please confirm):

   1. <description>
      Picked: <letter> (<reason>)
      Alternatives: <other options>
      Slice: <n/N — the heading the line sits under>
   2. ...
   ```

4. **Do not block** on user response — proceed to Phase 5. The batch is informational;
   the user can request changes in a follow-up turn if a pick was wrong.

## Phase 5 — Backlog Update

If `tasks/backlog.md` exists:
1. Identify which backlog item this build corresponds to
2. Mark the item as `[x]` in `tasks/backlog.md` only if every slice closed; otherwise retain its incomplete status
3. Update `tasks/project-context.md` `[CURRENT-PHASE]` if the phase is now complete

## Phase 6 — Build Report

End your turn with this report populated from **real command output**. Write it for a reader who did not watch the
build and may read it hours later: full sentences, no shorthand coined during the run, and what is unfinished or
blocked stated first, before what passed.

### Required persistence proofs (run these, paste their output)

1. `git status --short`
2. `git log --oneline <base>..HEAD`
3. `ls specs/ | grep <feature>`
4. `grep -cE '^\s*(- )?\[x\]' tasks/plans/<feature>.md` vs `grep -cE '^\s*(- )?\[ \]' tasks/plans/<feature>.md` —
   then confirm every `[x]` slice header has its `> Handover:` and an `> Outcome:` with `slice_result=True`
5. `python3 <this skill>/scripts/run_ledger.py record …` — the run's record, per `references/run-ledger.md`.
   One idempotent `record`: `/wrap-up-session` § *The Pull Request* re-runs it with `--pr`, from `--base "$(git merge-base <base-branch> HEAD)"` (§ *The base* there).

```
══════════════════════════════════════
  BUILD COMPLETE — [Feature Name]
══════════════════════════════════════

Tasks: [X] completed, [Y] added during build
Tests: [N] total, [N] passing, [0] failing
Spec Validation: [all criteria met / N gaps remain]
Quality Gate: [N improvements applied]
Ambiguities: [N, from Phase 4.5]
Blocked slices: [none | <n> <name> — <reason> | needs: <…>; waiting: <m> …]
Slices (one `> Outcome:` per slice, verbatim):
  [n] <name> — agent_result=<v> verification_result=<v> slice_result=<v> <LABEL>

Files on disk (persistence proof):
  Spec: /absolute/path/to/specs/<feature-name>.md
  Plan: /absolute/path/to/tasks/plans/<feature>.md
  Source changes: [git diff --stat summary]

Git state:
  Branch: <branch>
  Commits this build: [N]
  Uncommitted changes: [Y/N]
  Pushed: [NOT YET — /build does not push. /wrap-up-session handles push.]

Acceptance Criteria:
  ✅✅ [user-facing criterion — e2e log entry @ <short-sha>]
  ✅   [logic/integration criterion — test: <test-name>]

Next: /wrap-up-session
══════════════════════════════════════
```

### Forbidden completion patterns

- Claiming "build complete" without the persistence proof block
- Stating a file was "created" or "updated" without showing its absolute path
- Omitting the `Pushed:` line
- A slice header marked `[x]` with no `> Handover:` — the **forbidden state** Slice Close defines; report it as a build failure,
  never as a cosmetic mismatch; so is an `[x]` whose `> Outcome:` is not `slice_result=True`

## Error Handling

### Sub-Agent Failure (hangs, silent stops, compaction conflicts)

A sub-agent that **hangs** returns nothing, so no null-check fallback fires and a parallel phase stalls (`<this skill>/../../references/subagent-resilience.md`
§ *The failure that matters: a hang is not an error*, § *Conflicts with compaction and compression layers*). Before any dispatch, apply its § *Dispatch checklist*.

- **Implementation or test failure**: § *When the evidence stops changing*.
- **Spec gap found late**: Add tasks dynamically and loop back. Do not silently skip criteria.
- **Build tool missing**: Ask user for the correct command rather than guessing.

## Claude Code Enhancements

Disjoint slices dispatch in parallel: multiple Agent tool calls in one message, each with its tier's model (`<this skill>/../../references/model-routing.md` § *Tiers*).

Every dispatch is `subagent_type: general-purpose` with the tier's `model`. **Ceiling-tier dispatches take no `model`
at all**: the reviews inherit the session model — passing an override caps the highest-stakes review below the model
the user chose. The adversarial review is the one exception: it carries a **planner floor**, so pass the planner alias
when the session model is below planner tier and omit `model` otherwise. See `<this skill>/../../references/model-routing.md`.

### Pi and Codex Dispatch

See `<this skill>/references/harness-dispatch.md` § *Pi Dispatch* and § *Codex Dispatch*.
