---
name: build
description: Execute the task plan from tasks/todo.md autonomously using TDD, building slices in this session and delegating only disjoint parallel slices or work that would crowd its context. Use in the session the build prompt starts.
argument-hint: ""
---

# /build — Autonomous Build Orchestrator

Execute the full plan from `tasks/todo.md` autonomously using TDD.
Bridges the gap between `/plan` (design) and `/wrap-up-session` (close).

## Model Routing

Sub-agent model assignment for build orchestration. The Tier column is canonical;
concrete provider model IDs live in `PI_SETUP.md` § Sub-Agent Routing for Pi and
`config/agent-policy.toml` for Codex — do not copy them back here.

| Role | Agent | Tier | Claude Code |
|------|-------|------|-------------|
| Planning / architecture / circuit breaker | `planner` | Planner | `opus` |
| Second opinion (advisory) | `oracle` (extension builtin) | Planner | `opus` |
| Coding agents | `backend-developer`, `frontend-developer` | Builder | `sonnet` |
| Debugger (attempts 1-2) | `code-debugger` | Builder | `sonnet` |
| Debugger (attempts 3-4, escalation) | `code-debugger` | Reviewer | `ceiling (builder floor)` |
| Highest-stakes review (correctness, security, design, adversarial) | `code-reviewer`, `security-reviewer`, `software-design-expert-review`, `critic` | Ceiling | *inherit* (`critic`: planner floor) |
| Search / recon | `scout` (extension builtin) | Scout | `haiku` |
| Context / docs | `context-builder` (builtin), `context-document-optimizer` | Scout | `haiku` |

**Escalation ladder for test regressions.**
1. 2 attempts at builder tier
2. 2 attempts at reviewer tier — on Claude Code that resolves to `ceiling (builder floor)`, because Reviewer and Builder both map to `sonnet` there, so a plain reviewer-tier retry would re-run the model that just failed twice. The floor makes this rung strictly stronger than step 1 on every session. See `.agents/references/model-routing.md` § *Floors*.
3. Circuit breaker — `planner` at planner tier analyzes all 4 attempts; then halt and escalate to user

Steps 1 and 2 must never resolve to the same model. If they do, the ladder has no middle rung and the first genuine escalation is the circuit breaker — four failed attempts later than intended.

On Codex, dispatch the managed `debug-escalation` role for attempts 3–4; the rule is
`.agents/skills/build/references/harness-dispatch.md` § *Codex: debugger escalation (Model Routing)*.

> **For Pi + OpenRouter users:** attempts 3–4 dispatch `code-debugger` with a per-run `model`; the rule is
> `.agents/skills/build/references/harness-dispatch.md` § *Pi + OpenRouter routing (Model Routing)*.

## Step 0.5 — Isolation

Decide **before** the green baseline whether this build runs in a git worktree.
Pairs with `/wrap-up-session` § *Worktree integration*, which merges and removes it.

**Enter a worktree if ANY of these hold:**

- Invoked from `/yolo`, `/auto-push`, or an unattended routine run — nobody
  is watching to notice a stray checkout
- Another agent session is active in this clone
- The plan regenerates committed fixtures or snapshots
- `tasks/todo.md` has more than 6 open tasks (long enough to straddle a merge)

**Otherwise stay in the clone** and say so in one line. A short supervised build
does not earn the setup cost.

**How:** prefer the harness-native `EnterWorktree` tool where available — this
skill instructing it is what authorises that tool. Otherwise:

```bash
.agents/skills/build/scripts/bootstrap-worktree.sh <branch>
```

Do not use a bare `git worktree add`. A fresh worktree has no `node_modules` and
no `.env*`, and a suite that gates on an env file will **skip** those tests and
report green. The script symlinks and copies both, and warns when it cannot.
Count the tests, not the exit code.

**What a worktree does and does not buy you.** It prevents *interference* — one
agent's `checkout` rewriting files under another's running session. It does
nothing for *merge conflicts*, which come from two branches editing the same
lines and are identical however many directories were involved. It can even make
them larger, since agents in separate trees never see each other's work in
progress and drift further before finding out. Merge `main` in frequently.

## Pre-Flight Checks

1. Verify `tasks/todo.md` exists and has pending `[ ]` tasks
   - If empty or missing: **STOP** — run `/plan` first
2. Read the spec from `specs/` that matches the current plan
   - If no spec found: **STOP** — run `/plan` first
   - For UI work, run the UI brief and concept-approval checks in
     `.agents/skills/build/references/design-stack-gates.md` § *Pre-Flight: UI brief and concept approval* before any source edit.
3. **Link the feature issue** when `slice.py link` prints `unlinked <id>` — see
   *Pre-Flight: Link the Feature Issue* below. Do this before the green baseline.
4. Grep `tasks/solutions/` frontmatter (`problem_type`, `module`, `tags`) for learnings relevant to the plan's target area
5. Load `tasks/project-context.md` if it exists (architecture, protection list, conventions)
6. Identify the project's test runner (check `package.json`, `Makefile`, `pyproject.toml`, etc.)
7. Record the **base SHA** (`git rev-parse HEAD`). Select the baseline with
   `python3 .agents/skills/wrap-up-session/scripts/batch.py mode baseline`.
   A worker launched with `JPLUGIN_BATCH_ID` gets `skip`. Continue to affected
   tests and leave the full suite to the coordinator. A solo session gets
   `full` and establishes a **green baseline** once through
   `.agents/skills/build/scripts/cached-suite.sh -- <full-suite command>`.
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

**Wait for the background test task.** Launch full, affected, and targeted
test commands through `cached-suite.sh -- <command>` as a background task
(`run_in_background` on Claude Code) and wait for its completion notification.
The wrapper waits for a suite slot and reports when it starts; extra slots on
Linux require measured memory headroom for the command. The wrapper defaults
to two slots on Linux and one elsewhere. Set `CACHED_SUITE_SLOTS` consistently
across the clone, `CACHED_SUITE_MARGIN_KIB` to change the 2 GiB safety margin,
or `CACHED_SUITE_MAX_WAIT_SECONDS` to change the three-hour wait. While the task runs,
do only work that leaves the working tree alone. Never wait in a foreground
`sleep` or agent-side poll loop.

**A refusal is not a test result.** Exit 3 with `cached-suite: a suite is
already running` on stderr means nothing ran: never hand it to `code-debugger`
and never count it as a fix attempt. Report the timeout or the manual recovery
the wrapper printed.

### Pre-Flight: Link the Feature Issue

This session exists because a human started it with the build prompt, which
is the authorization the planning session did not have. Run
`python3 .agents/skills/slice/scripts/slice.py link --index tasks/todo.md --spec specs/<feature>.md`
and act on the first word of its `link:` line (`issue <ref>`, `linked <id> <ref>`,
`unlinked <id>`, `legacy` or `none`; `<ref>` is `owner/repo#N` for a URL or a
qualified ref, `#N` for a bare number; a feature row linked only to a local task reads `unlinked`). A malformed link (two feature links, a feature row with no
task-id, an `> Issue:` ref no provider can close, two plan blocks for one spec) exits 2 with the refusal: stop and report it. Only `unlinked <id>` runs
one upsert, of the `<id>` the line printed, never one re-derived from the spec;
`issue`, `linked`, `legacy` and `none` mean there is nothing to do:

```bash
python3 .agents/skills/task-registry/scripts/task-registry.py upsert <id> --spec specs/<feature>.md --title "<feature>" --apply --approve
```

`--approve` is passed when the build prompt authorized the build; `/yolo` and
an unattended lane run
(`.agents/skills/wrap-up-session/references/routines.md` § *Crossing the plan
handover*) omit `--approve`, so the write lands like every other unattended
write on a project that requires approval. A result of `local-pending` prints
`feature issue pending: <reason>`; a failure prints
`feature issue not filed: <reason>`; the build continues on both.

A `## Plan:` block with no `### Slice` headings is one **implicit slice**
whose surface is the spec's `implementation_paths` frontmatter, so every
plan written before this spec still builds.

## Phase 1 — Slice Execution (TDD Loop)

Process every open slice in `tasks/todo.md` without pausing for user confirmation between slices. The `- [ ]` row under each `### Slice n/N` heading (written by `/slice`) is the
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
python3 .agents/skills/slice/scripts/slice.py ready --index tasks/todo.md --spec <spec>
```

This prints each ready slice with its surface and every intersecting pair; a
slice carrying `> Blocked:` prints as `blocked: <n> <name>` and every slice its
`Blocked by` chain reaches as `waits: <n> <name> on blocked <m>` — neither is
dispatched. Phase 1 ends when `ready` names no ready slice; blocked and waiting slices stay `[ ]` and incomplete.
Phases 1.5–5 run over closed slices only; with none, skip their completed-work checks and proceed to Phase 6's blocked report.
Disjoint ready slices dispatch in parallel; an intersecting pair with no
blocker between them is a plan defect — serialized in table order and
reported, never guessed. Re-run `ready` after every slice closes to pick up
the next batch.

**If 2+ ready slices are disjoint**:
1. Dispatch one sub-agent per slice, passing
   `isolation: "worktree"` on each `Agent` call **when the slice writes files**.
   Independence assessed at plan time is a prediction; worktree isolation makes
   it structurally true, so a mis-grouping surfaces as a merge conflict you can
   see rather than two agents silently overwriting each other.
2. Before dispatching, give every sub-agent a tool-call budget with an explicit
   "stop and write partial work" escape hatch, and arm a stall monitor. A hung agent
   returns nothing, so null-check fallbacks never fire and this barrier never releases.
   See `.agents/references/subagent-resilience.md`.
3. Wait for all to return; check for file conflicts.
4. Run the affected-test command **centrally, once** — never instruct the sub-agents to
   run it themselves. Fanning verification out to every agent multiplies context
   for no added signal and is a known way to lose a whole fleet to autocompact
   thrashing. Isolate the *edits*, centralise the *verification*.

**Who implements a slice.** This session implements a slice itself by default. A sub-agent costs more than it looks: it
starts on an empty context, re-reads the spec and code this session already holds, and its tokens add to the session's
bill, so for one slice at a time it buys nothing. Delegate only when it buys something — **parallelism**: two or more
ready slices are disjoint, one sub-agent per slice (above); or **context**: doing the slice here would crowd out what the
rest of the build needs, as in a build run in the session that planned it (`.agents/skills/wrap-up-session/references/routines.md`
§ *Crossing the plan handover*). A lone ready slice, and each slice of a serialized pair (an intersecting pair with no
blocker between them), runs one at a time in table order through Steps 1–3 below, in the main tree. Verification stays
central either way. Where the harness has no sub-agents, disjoint slices run one at a time inline and the build says so in
one line. A slice whose heading carries `> Candidates: <N>` runs N Builders through `candidates.py` — `open`, one Step 1
dispatch per worktree, then `rank`, which applies the winner; `discard` if the build stops between them:
`.agents/skills/build/references/candidates.md`. The fresh-context reviewer in `/quality-gate` stays a dispatch: it buys
independence from the author's context, not capability.

Before each slice starts (once per parallel batch), record the **gate base**:
`python3 .agents/skills/quality-gate/scripts/gate-integrity.py --snapshot` (`.agents/skills/build/references/gate-integrity.md`).

### Step 1 — Implement the Slice

Built here or delegated, a slice follows the same rules the delegation prompt below lists: `/tdd` per criterion, edits
inside its Surface, the blocked exit. When the slice is delegated, choose the agent by the slice's work type:

| Work Type | Agent |
|-----------|-------|
| API, database, auth, business logic | `backend-developer` |
| UI components, styling, client state | `frontend-developer` |
| Cross-cutting or unclear | `backend-developer` |

**Delegation prompt must include** (a delegated slice only):
- The slice's Delivers (§ Build Order) and the acceptance criteria its row
  lists, copied from the spec
- The relevant spec section from `specs/`
- Paths to related source files
- Instruction: "Run each acceptance criterion of the slice through `/tdd`: failing test first, then minimal implementation, then refactor"
- The slice's Surface from § Build Order, with the rule: edit only inside
  it; a file you must touch outside it is reported as
  `[SURFACE] +<path> | reason: <one sentence>` and the work continues
- The `> Handover:` blockquote (every `>` line) of each slice this one is blocked by, verbatim
- For frontend implementation and `frontend-design-validator`: the context in
  `.agents/skills/build/references/design-stack-gates.md` § *Delegation context*
- The tool-call budget and escape hatch from `.agents/references/subagent-resilience.md` Rule
  1, and the instruction to list unfinished acceptance criteria under
  `## Not finished`
- The blocked exit, `.agents/skills/build/references/harness-dispatch.md` § *Blocked exit*:
  `[BLOCKED] <reason> | tried: <…> | needs: <…>` — BLOCKED is an acceptable result; a deleted or weakened test is not

**Role-based context injection from `tasks/project-context.md`** (if it exists):

| Agent | Sections to include |
|-------|---------------------|
| `backend-developer` | `[ARCHITECTURE]` + `[PROTECTION]` + relevant functional requirements |
| `frontend-developer` | `[ARCHITECTURE]` + `[PROTECTION]` + `[CONVENTIONS]` + relevant requirements |
| `code-debugger` | Failing test + relevant code only |

Do not pass the full project-context to every agent — extract only relevant sections. For bulk artifacts (logs, long command output), follow `AGENTS.md` § *Large-Artifact Handoff* — truncate-with-pointer, never inline.

**Ambiguities go to disk as they arrive.** When a slice's work returns — this session's own, or any dispatch (coder,
`code-debugger`, a Phase 2–4 repair) — first copy every line of its output that starts with `[AMBIGUITY]` verbatim into `tasks/todo.md`, as a
`> [AMBIGUITY] …` line after the last `>` line (else the rows) under this plan block's heading for the slice it
served — the `### Slice N/N` heading once every slice has closed. A compaction (auto, manual, or idle while a
background suite runs) summarises agent output away, so every later reader — Phase 3's deferral list, Phase 4.5 — reads only the file.

**A blocked exit ends the slice.** When the slice's work (this session's or a dispatch's) ends on a line that starts with `[BLOCKED]`, copy it under the
slice heading as `> Blocked: <reason> | tried: <…> | needs: <…>`, the last line of its `> Handover:` blockquote; then
dispatch nothing more for it — no Step 3 attempt, no rung of the escalation ladder — leave the header `[ ]` and re-run
`ready`. From a Phase 2–4 repair it stops that repair and never reopens a closed slice.

### Step 2 — Per-Slice Spec Compliance Check (inline, no agent)

After implementation, run this check inline in the main context:

1. Re-read the slice's acceptance criteria from `specs/`
2. Run `git diff --cached` (or `git diff HEAD`) to see the actual changes
3. Report:
   - **PASS** if the change addresses the acceptance criteria
   - **MISMATCHES** — list each specific gap between spec and implementation

If mismatches found: fix them (or send them to the implementing agent when the slice was delegated), then re-check.

### Step 3 — Fix Failures

If the dispatch reports a failing criterion, fix it with the `code-debugger`
agent and the full failure context; repeat until the slice's criteria are green.
The affected-test command runs once, at Slice Close. A slice blocked by a
previous failure is noted and skipped for the next unblocked one. Then go to
Slice Close, the only place a header is marked `[x]`.

### Slice Close

Slice Close fires when the slice's work returns with every acceptance criterion of
the slice green through `/tdd`:

```bash
python3 .agents/skills/slice/scripts/slice.py check --spec <spec> --slice <n> --base <sha>
```

This matches `git diff --name-only <base>..HEAD` against the slice's
declared surface and prints `undeclared: <paths>` and `untouched: <globs>`,
exiting 0 only when both are empty. Informational — nothing stops on a
non-empty report; fold the result into the handover below and the Phase 4.5
batch; exit 2 is bad input. Then record the slice's three outcomes — the script
runs the affected-test command itself, once, centrally:

```bash
python3 .agents/skills/build/scripts/slice_outcome.py --agent <true|false|unknown> \
  -- .agents/skills/build/scripts/cached-suite.sh -- <affected-test command>
```

`--agent` is the implementer's claim — the dispatch's report, or this session's own when it built the slice: `true` = every criterion reported green, `false` = any under
`## Not finished`, `unknown` = no usable report. `verification_result` is the exit status of the
script's own run; a sub-agent's quoted test output never closes a slice. Only exit 0
(`slice_result=True SUCCEEDED`) closes it: exit 1 (`VERIFICATION_FAILED`, `AGENT_FAILED`) goes back
to Step 3; exit 3 (`Unknown`) leaves the header `[ ]` until the check can run.

Then `python3 .agents/skills/quality-gate/scripts/gate-integrity.py --base <gate-base> --spec <spec> --slice <n>` runs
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

The first three lines are required; the blockquote is the unit every reader
consumes — the delegation prompt and `/wrap-up-session` § Handovers carry
the whole blockquote, never the `> Handover:` line alone. Write it for a
one-slice plan too: it is what an interrupted build's next session reads.

**Unfinished slice**: when the slice's work ends with criteria under `## Not finished`
or a delegated slice's escape hatch fired, leave the header `[ ]`, write
`unfinished: <AC ids>` in the handover, and leave the slice in the next
`ready` set. Never renumber and never open a remainder slice. A header
marked `[x]` with no `> Handover:` is the **forbidden state** — Phase 6 checks
every `[x]` header for its handover and reports a miss as a build failure.

The slice boundary is the checkpoint, in this order: run `slice_outcome.py`
(the affected-test command against the base SHA, once, centrally); write the
handover; on exit 0 only, mark the header `[x]`; log `✓ slice <n> — <one-line summary>`.
**Task-boundary checkpoint**: silently refresh `tasks/checkpoint.md` via the
shared flush (`bash .agents/hooks/pre-compact.sh </dev/null`) — no prompt, no
commit — so a context compaction or `/refresh` loses at most one slice of
work. Then call
`slice.py ready` again and start the next batch immediately, with no user prompt.

**Slice status**: a new block's header carries no task id; its status lives in
the one feature issue (pre-flight links it, `/wrap-up-session` closes it).
Never call `gh` or a tracker API directly; any status write goes through
`/task-registry`, gated like every other external write — dry-run unless
`--apply` and the project's approval setting allow it.

### Legacy block

A block `slice.py link` classifies as `legacy` is defined in
`.agents/skills/slice/references/plan-block.md` § *Legacy block*. Its `TDD:`
rows run through `/tdd` and, when unfinished, go under `## Not finished`; each
row is marked `[x]` as it passes; Slice Close fires when
its last `TDD:` row passes, and an unfinished slice writes `unfinished: <rows>`;
the forbidden state also covers a header `[x]` with a `[ ]` child row, and
Phase 6 counts nested rows.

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
`.agents/skills/build/references/design-stack-gates.md` § *Phase 2: 3D and video gates*
before the steps below.

When the ready set is exhausted, validate the work in closed slices:

1. Run the **affected-test command** against the base SHA — every test file the
   build touched, in one run. The pre-push check is `/wrap-up-session` § *Full suite*.
   This run is not a "tests pass" claim under `/verify-evidence`, which wants
   the full suite; that claim is made after Step 6's run, never from here.
2. Run linter / type checker if configured
3. Confirm all tests pass and no errors
4. If anything fails: fix with `code-debugger`, then re-run

A failing assertion is a regression and stays in this repair loop. If the test
cannot start because of a practical obstacle (missing service, credential,
runtime, or fixture) after reproduction was confirmed on a `routine/fix/`
branch, return the exact command and evidence to `/debug`'s canonical owner as
`verification-blocked` with `reproduction-state=reproduced`; do not treat the
environment as broken product code.

## Phase 3 — Quality Gate

Invoke `/quality-gate` on all files changed during this build:

1. Identify changed files via `git diff --name-only` (against baseline before build started)
2. Run `/quality-gate` on those files
3. Re-run the affected-test command after quality gate completes to confirm no regressions

## Phase 4 — Spec Validation (Persistence Loop)

Compare what was built against the original spec. Loops up to 3 rounds.

```
max_rounds: 3
previous_failures: []
```

### Evidence Required by AC Type

| AC type | Evidence required |
|---------|-------------------|
| `logic` | Unit test passes (covers the function in isolation) |
| `integration` | Integration test passes (real API/DB/service interaction) |
| `user-facing` | E2E walkthrough via `/verify-evidence --scope e2e` — entry in `tasks/e2e-log.md` for current commit short-sha |

**For each round**:

1. Re-read `specs/[feature-name].md`
2. First classify ACs owned by blocked or waiting slices as `⛔` (incomplete — reported, never verified or looped).
3. For each remaining `user-facing` AC in the closed slices, invoke `/verify-evidence --scope e2e` (skip if already run this round with PASS entry for current commit). Mark remaining ACs `✅` (unit/integration test), `✅✅` (e2e walkthrough), or `❌` (missing).
4. **If all criteria are `✅`, `✅✅` or `⛔`**: proceed to Phase 5
5. **If any criterion is `❌`**:
   - Compare against `previous_failures`
   - **Same failures as last round** → HALT with circular-fix message, escalate to user
   - **Different failures** → record in `previous_failures`, add tasks, loop to Phase 1
6. **After round 3 with remaining `❌`**: HALT with full status report, escalate to user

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

1. **Grep this build's `## Plan:` block in `tasks/todo.md`** for lines starting with `> [AMBIGUITY]` (Step 1), never context.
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

End your turn with this report populated from **real command output**:

### Required persistence proofs (run these, paste their output)

1. `git status --short`
2. `git log --oneline <base>..HEAD`
3. `ls specs/ | grep <feature>`
4. `grep -cE '^\s*(- )?\[x\]' tasks/todo.md` vs `grep -cE '^\s*(- )?\[ \]' tasks/todo.md` —
   then confirm every `[x]` slice header has its `> Handover:` and an `> Outcome:` with `slice_result=True`
5. `python3 .agents/skills/build/scripts/run_ledger.py record …` — the run's record, per `references/run-ledger.md`.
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
  Plan: /absolute/path/to/tasks/todo.md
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

A sub-agent that **hangs** returns nothing, so no null-check fallback fires and a parallel phase stalls (`.agents/references/subagent-resilience.md`
§ *The failure that matters: a hang is not an error*, § *Conflicts with compaction and compression layers*). Before any dispatch, apply its § *Dispatch checklist*.

- **Implementation failure**: Retry once with additional context. If still failing, surface to user and pause.
- **Test regression**: Fix with `code-debugger`. Max 3 fix attempts per regression (see circuit breaker).
- **Spec gap found late**: Add tasks dynamically and loop back. Do not silently skip criteria.
- **Build tool missing**: Ask user for the correct command rather than guessing.

### Architectural Circuit Breaker (Graduated Escalation)

When `code-debugger` fails on the same regression, escalate through two tiers before halting:

**Tier 1 — Worker (2 attempts):** Standard debugging at builder tier.
**Tier 2 — Escalation (2 attempts):** Upgrade to reviewer tier for deeper analysis. On Claude Code that resolves to `ceiling (builder floor)` — inherit the session model, but never at or below builder tier — so the retry genuinely escalates instead of re-running the model that just failed twice. Confirm it resolved to something stronger than Tier 1; if it did not, go straight to Tier 3 rather than burning two identical attempts.

**Tier 3 — Circuit breaker (planner tier):**

1. **STOP** fixing symptoms — the design may be the problem.
2. Spawn a `planner` with: the failing test output (all 4 attempts), the files changed across all attempts, the original spec and task description.
   Prompt: "Four fix attempts failed across two model tiers. Analyze whether the implementation approach or spec is flawed. Return (a) a revised approach to try, or (b) 'ARCHITECTURE PROBLEM' with a diagnosis."
3. Revised approach → apply once, re-run tests. `ARCHITECTURE PROBLEM` or another failure → halt and escalate to the user with the full diagnosis. Do NOT attempt further fixes without explicit user direction.

```
⛔ HALTED — Architectural circuit breaker triggered
Regression: [test name]
2 worker + 2 escalated attempts failed; planner analysis: [diagnosis]
User input required before proceeding.
```

> **Backstop first:** before invoking Tier 3, run `/refresh` to snapshot working state to `tasks/checkpoint.md`, so escalation — and any context reset — resumes from a clean, durable record rather than a context that is already saturated with failed attempts.

## Key Principles

- **Autonomous**: No user prompts between tasks. Run to completion or until blocked.
- **Observable**: Log every task completion so progress is visible.
- **Safe**: The affected-test command after every task; the full suite only at the cached baseline and pre-push. Never let regressions accumulate.
- **Spec-faithful**: The spec is the contract. Build is not done until every AC has evidence.

## Claude Code Enhancements

Disjoint slices dispatch in parallel: multiple Agent tool calls in one message, each with the Model Routing table's model.

**Ceiling-tier agents take no `model` at all.** `code-reviewer`, `security-reviewer`, `software-design-expert-review`,
and `critic` inherit the session model — passing an override caps the highest-stakes review below the model the user
chose. `critic` is the one exception: it carries a **planner floor**, so pass the planner alias when the session model
is below planner tier and omit `model` otherwise. See `.agents/references/model-routing.md`.

### Pi and Codex Dispatch

See `.agents/skills/build/references/harness-dispatch.md` § *Pi Dispatch* and § *Codex Dispatch*.
