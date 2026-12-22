---
name: build
description: Execute the task plan in tasks/plans/<feature>.md autonomously, closing each slice on passing tests, building slices in this session and delegating only disjoint parallel slices or work that would crowd its context. Use in the session the build prompt starts.
argument-hint: ""
---

# /build — Autonomous Build Orchestrator

Build every open slice of `tasks/plans/<feature>.md`, from a green baseline to a report `/wrap-up-session` can close.
A slice closes on evidence: every acceptance criterion has a passing test. The build does not pause for the user
between slices, because the build prompt already authorized the whole plan; it stops only where a step below says so.

## Rules without a condition

Every other rule here says when it applies and why. These six always hold: a script enforces each, or breaking it
loses work.

1. A slice header is marked `[x]` only after `slice_outcome.py` exits 0 and the handover is written.
2. A test is not deleted, skipped or weakened to pass; `GATE_TAMPERED` stops the slice.
3. A slice edits only its Surface, and reports a file outside it as a `[SURFACE]` line.
4. Exit 3 from `cached-suite.sh` means no test ran.
5. Tracker writes go through `/task-registry`.
6. `/build` does not push.

## When the evidence stops changing

Judge a failing fix by what its proof showed, never by how often it failed.

**An attempt** is one hypothesis, the change made to test it, and the smallest direct proof that exercises it: the
failing test, the reproduction, or the command that shows the behaviour. Running a suite or waiting for a reviewer, CI
or a background job is a wait, not an attempt.

**Progress is new evidence.** An attempt makes progress when its proof shows something the earlier ones did not: the
hypothesis is disproved, the failure changes or moves later, or another criterion goes green. Progress earns no acceptance: a criterion
is met only when its own direct proof passes.

**A stall is an attempt that adds nothing**: its proof shows the same failure at the same place as the attempt before,
or it restates a hypothesis a `Tried` line already ruled out. A verifier that returns GO from reading the source,
while no new behaviour was shown, is a stall too.

**A failed attempt leaves one line on disk**, under its slice heading in the plan file, so nobody re-derives it:

```
> Tried: <hypothesis> | change <what changed> | proof <command> | showed <what the proof showed> | owner <product|verifier|environment|external>
```

**On the first stall, change the strategy once**, and name what will be different. The options:

- in place: a hypothesis in another component, or a narrower proof;
- a fresh context: `/refresh`, then the next attempt from the durable record;
- a stronger builder: the escalated fix, `ceiling (builder floor)` on Claude Code
  (`<this skill>/../../references/model-routing.md` § *Floors*; other harnesses: `references/harness-dispatch.md`);
- a fresh-context diagnosis: one dispatch at the same `ceiling (builder floor)` with `references/delegated-slice.md` and
  the `diagnose` work type, given the `Tried` lines and the failing proof, returning a root cause and the next
  hypothesis without editing.

A reset that dispatches (the last two) never runs on the model that stalled, and its brief starts with the `stalled:`
line it answers. When the floor resolves to the stalled model (a session that stalled above Builder tier), the reset
is one of the first two. A record of the reset is a `Tried` line whose hypothesis reads `reset: <what changed>`.
**Review never stands in for proof**: a source review at the reset can redirect the work, but a required test or
runtime proof is still required.

When the evidence points at the spec or the design rather than the fix (each fix exposes new coupling or moves the
symptom), ask the user instead of resetting; unattended, that question becomes the
blocker line. A stall after the reset ends the work with this line under the slice heading:

```
> Blocked: <blocker> (owner <product|verifier|environment|external>) | tried: <the Tried lines, by hypothesis> | needs: <the next decision> — <who decides>
```

**Each failure has an owner**, and the owner decides the next move:

- `product`: the code under change fails its criterion. Fix the product.
- `verifier`: the test, fixture or check is wrong or cannot reach the behaviour, including a proof that passes and
  fails on the same tree. Repair the proof without weakening what it asserts; a verifier repair earns no acceptance.
- `environment`: a missing service, credential, runtime or an unsupported host. Report it as a blocker with the
  exact command and evidence.
- `external`: a provider, a third party or a promise someone outside the session owns. Report it as a blocker naming
  that owner.

## Step 0.5 — Isolation

`/build` runs in a git worktree, so another session's checkout in the same clone cannot rewrite its files. Enter one before the baseline — through the harness's own worktree tool (`EnterWorktree` on Claude Code;
this skill instructing it is what authorises that tool) or `<this skill>/scripts/bootstrap-worktree.sh <branch>` —
unless one of these holds, and then say so in one line:

- The checkout is already a linked worktree: `git rev-parse --path-format=absolute --git-dir` and the same command
  with `--git-common-dir` print different paths.
- The session runs in a container provisioned for it alone: on Claude Code, `CLAUDE_CODE_REMOTE` is set.

Do not use a bare `git worktree add`: a fresh worktree has no dependencies and no environment files (`node_modules`,
`.env*`), so a suite that gates on them **skips** those tests and reports green. The script links both. Count the tests, not the exit code.

The spec, the plan file, the plan page (`specs/<feature>.plan.html`) and the review record
(`specs/<feature>.review.md`) travel with the build. When any of them is uncommitted in the main checkout, tracked or
not, run `git stash push --include-untracked -- <those of the four that exist>` before entering and `git stash pop`
in the worktree, leaving the main checkout without them. `/wrap-up-session` § *Worktree integration* merges and
removes the worktree.

## Pre-Flight Checks

1. The plan file `tasks/plans/<feature>.md` has open `[ ]` slices and its spec is in `specs/`; when either is missing,
   **STOP** and run `/plan` first. For UI work, run `<this skill>/references/design-stack-gates.md`
   § *Pre-Flight: UI brief and concept approval* before any source edit. On a `routine/fix/` branch, read
   `<this skill>/references/routine-branches.md`: Phases 1.5, 2 and 4 hand a blocked verification back to `/debug`.
2. Link the feature issue (below) before the baseline.
   Load `tasks/project-context.md` if it exists (architecture, protection list).
3. Record the **base SHA** (`git rev-parse HEAD`) and select the baseline with
   `python3 <this skill>/../wrap-up-session/scripts/batch.py mode baseline`. A worker launched with
   `JPLUGIN_BATCH_ID` gets `skip` and leaves the full suite to the coordinator. A solo session gets `full`: a **green
   baseline** once through `<this skill>/scripts/cached-suite.sh -- <full-suite command>`, the `Full suite: <command>`
   line below the `AGENTS.md` end marker verbatim (else the project's runner). A green run of the same command and tree is reused.
   `/yolo` and `/auto-push` leave the baseline to this step. Fix a red baseline or flag it before any slice starts: a later failure could not be told from one the build caused.
4. Resolve the **affected-test command** every later checkpoint runs: the `Affected tests: <command with {base}>`
   line, `{base}` replaced by the base SHA (here `bash tests/affected.sh --run {base}`), also run through
   `cached-suite.sh -- <affected-test command>`. When a project declares none, run the test files covering the changed paths and name them.
5. Classify each acceptance criterion by the evidence Phase 4 needs; a mixed one takes the highest tier:

   | AC type | Signals | Evidence required |
   |---------|---------|-------------------|
   | `logic` | pure functions, validators, transforms — no I/O | unit test passes |
   | `integration` | API endpoints, DB queries, service calls, background jobs | integration test passes against the real service |
   | `user-facing` | anything a user sees or clicks | E2E walkthrough via `/verify-evidence --scope e2e`: an entry in `tasks/e2e-log.md` for the current commit |

**Wait once.** Launch full, affected, and targeted test commands through `cached-suite.sh -- <command>` and wait for
each one as `<this skill>/../../references/waiting.md` says; a refusal is not a test result: it is a wait, not an attempt
(§ *When the evidence stops changing*). The wrapper waits for the running suite of this clone.

### Pre-Flight: Link the Feature Issue

The build prompt authorizes what the planning session could not: linking the feature issue, once. Run `python3 <this skill>/../slice/scripts/slice.py link --plan tasks/plans/<feature>.md --spec specs/<feature>.md`
and act on the first word of its `link:` line. Only `unlinked <id>` runs one upsert, of the printed `<id>`; `issue`,
`linked`, `legacy` and `none` need nothing, and exit 2 is a malformed link to stop on and report:

```bash
python3 <this skill>/../task-registry/scripts/task-registry.py upsert <id> --spec specs/<feature>.md --title "<feature>" --apply --approve
```

Pass `--approve` only when a person started the build; `/yolo` and an unattended lane run
(`<this skill>/../wrap-up-session/references/routines.md` § *Crossing the plan handover*) omit `--approve`, so the write waits. `local-pending` prints `feature issue pending: <reason>`, a failure
`feature issue not filed: <reason>`, and the build continues on both: the issue records the work, it does not gate it.

A `## Plan:` block with no `### Slice` headings is one implicit slice (`<this skill>/../slice/references/plan-block.md`).

## Phase 1 — Slice Execution (TDD Loop)

The `- [ ]` row under each `### Slice n/N` heading is the **slice header**: the registry's row
for that slice, not a task of its own, marked `[x]` at Slice Close and never dispatched. Route every slice before it starts, one slice or many, through `slice.py ready`, not by
prose. A script `test -f` cannot find (`.agents/` is a dot-directory) stops the build, never a reason to skip its step.

```bash
python3 <this skill>/../slice/scripts/slice.py ready --plan tasks/plans/<feature>.md --spec <spec>
```

It prints each ready slice, its surface and every intersecting pair; a slice carrying `> Blocked:` prints as
`blocked: <n> <name>` and every slice its `Blocked by` chain reaches as `waits: <n> <name> on blocked <m>` — neither
is dispatched. Phase 1 ends when `ready` names no ready slice; blocked and waiting slices stay `[ ]` and incomplete. Phases 1.5–5 run over closed slices only. An intersecting pair with no blocker
between them is a plan defect, serialized in table order and reported.

**Who implements a slice.** This session implements a slice itself by default. A sub-agent costs more than it looks: it re-reads what this session holds. Delegate only
when it buys something — **parallelism**: two or more ready slices are disjoint; or **context**: building here would
crowd out what the rest of the build needs, as in a build run in the session that planned it
(`<this skill>/../wrap-up-session/references/routines.md` § *Crossing the plan handover*). A lone ready slice, and each slice of a serialized pair, runs here in table order. Verification stays central either way.
Without sub-agents, disjoint slices run one at a time and the build says so in one line. The fresh-context reviewer in `/quality-gate` stays a dispatch, for independence.

- Read `<this skill>/references/parallel-dispatch.md` when `slice.py ready` names two or more disjoint slices, or when
  building a slice here would crowd out the context the rest of the build needs.
- Read `<this skill>/references/candidates.md` when a slice heading carries a `> Candidates: <N>` line, which asks for
  N competing builds of that slice.
- Read `<this skill>/references/resume.md` when an open slice header's last `> Dispatched:` line has no `returned`.

Before each slice starts (once per parallel batch), record the **gate base** with
`python3 <this skill>/../quality-gate/scripts/gate-integrity.py --snapshot` (`<this skill>/references/gate-integrity.md`)
and write it under the slice's section as its own blockquote, `> Dispatched: attempt <k> · gate base <tree> · <UTC time>`,
adding `· worktree <path>` for a dispatch with worktree isolation, because it is the only record of an in-flight slice
that survives a crash. `<k>` counts the slice's `Dispatched` lines; a Step 3 repair adds its own. When the attempt returns, append ` · returned <UTC time>`. `references/run-ledger.md` (*Counting `attempts`*) counts these lines.

### Step 1 — Implement the Slice

Before either path, read the whole `> Handover:` blockquote (every `>` line) of each slice this one is blocked by. For
UI work, recheck the design approval receipt and the concept digest (`<this skill>/references/design-stack-gates.md`
§ *Pre-Flight: UI brief and concept approval*) immediately before the first source edit or the dispatch; a mismatch stops the UI slice. Built here or delegated, a slice follows the same rules:
a passing test per criterion, `/tdd` for its `Test first` criteria, edits inside its Surface (a file outside it is
reported as `[SURFACE] +<path> | reason: <one sentence>`), and the blocked exit.

**Ambiguities go to disk as they arrive.** When any slice's work returns, first copy every line of its output that starts with `[AMBIGUITY]` verbatim into the plan file, as a `> [AMBIGUITY] …` line
after the last `>` line (else the rows) under the heading of the slice it served — the `### Slice N/N` heading once every slice has closed. A compaction summarises output away, so later readers read only the file.

**A blocked exit ends the slice.** When the slice's work ends on a line that starts with `[BLOCKED]`, copy it under
the slice heading as `> Blocked: <reason> | tried: <…> | needs: <…>`, the last line of its `> Handover:` blockquote;
then dispatch nothing more for it — no Step 3 attempt, no escalation — leave the header `[ ]` and re-run `ready`.
From a Phase 2–4 repair it stops that repair, never reopening a closed slice.

### Step 2 — Per-Slice Spec Compliance Check (inline, no agent)

Read the slice's diff against its acceptance criteria. The check passes when every criterion is addressed by the change
and names the test that exercises it; a criterion with no test is fixed (or sent back when delegated).

### Step 3 — Fix Failures

Fix a failing criterion with the full failure context — here, or through a Builder-tier `debug` dispatch when the
slice was delegated; § *When the evidence stops changing* bounds it. A dispatch that returns `stalled:` under
`## Not finished` stopped at its first stall: write its `Tried` lines and own the one reset. The affected-test command
runs once, at Slice Close, the only place a header is marked `[x]`.

### Step 4 — Static Self-Review

Before Slice Close, run the static self-review on the slice's diff — one prompt in the same context,
no dispatch, no rubric.

> Review your complete body of work. Identify missed opportunities for simplicity and apply them.
> Reuse code that makes sense to be shared. Remove code that is now dead. Find leftovers from
> previous attempts. Find shortcuts you took.

Apply what the review finds and re-run the affected-test command. Then run the escalation check:

> If the self-review's diff changes more than ~20% of the slice's line count (`git diff --numstat`
> against the gate base), or touches a file outside the slice's Surface, it is a second design, not
> a clean-up. Stop, leave the header `[ ]`, and write
> `> Escalated: self-review exceeded <N>% (<add>+<del>) or touched <path> outside Surface` under
> the slice heading. Do not close the slice. The reviewer (§ Phase 3) receives the escalation.

Read `<this skill>/references/self-review-and-diffstat.md` for the full rule, the threshold and its
rationale.

### Slice Close

Slice Close fires when the slice's work returns with every acceptance criterion of the slice exercised by a passing
test, and each `Test first` criterion run through `/tdd`. The slice boundary is the checkpoint, in this order: run
`slice_outcome.py` and the two checks below; write the handover; on exit 0 only, mark the header `[x]`; log
`✓ slice <n> — <one-line summary>`.

```bash
python3 <this skill>/../slice/scripts/slice.py check --spec <spec> --slice <n> --base <sha>
python3 <this skill>/scripts/slice_outcome.py --agent <true|false|unknown> \
  -- <this skill>/scripts/cached-suite.sh -- <affected-test command>
```

`check` prints `undeclared: <paths>` and `untouched: <globs>` against the slice's surface, for the handover; it
stops nothing (exit 2 is bad input). `slice_outcome.py` runs the affected-test command itself. `--agent` is the implementer's claim (`true` all green, `false` any under `## Not finished`, `unknown` no usable
report). `verification_result` is the script's own
run, so a sub-agent's quoted test output never closes a slice. Only exit 0 (`slice_result=True SUCCEEDED`) closes it:
exit 1 (`VERIFICATION_FAILED`, `AGENT_FAILED`) goes back to Step 3; exit 3 (`Unknown`) leaves the header `[ ]` until
the check can run.

`python3 <this skill>/../quality-gate/scripts/gate-integrity.py --base <gate-base> --spec <spec> --slice <n>` runs
against the slice's gate base, never the session base SHA; a parallel batch passes `--slice` once per slice.
Exit 1 (`GATE_TAMPERED`) stops the slice: the header stays `[ ]`, the handover records `unfinished: GATE_TAMPERED <paths>`.
Exit 3 goes on `> Surface:` as `gate integrity: not checked — <reason>`, never as clean (`references/gate-integrity.md`).

**Diff-stat check.** After the integrity check, run the diff-stat classifier against the slice's gate base:

```bash
git diff --numstat --no-renames <gate-base>...HEAD | python3 <this skill>/scripts/diff_stat.py
```

It prints one line classifying the diff into production and test lines:

```
diff-stat: +120 -15 | prod +40 -10 | test +80 -5
```

Read the output and state whether the ratio matches the request size in one line after it:

```
diff-stat expectation: <matches request | prod-heavy for request size | test-heavy for request size>
```

This is not a gate; it is a signal for the quality gate reviewer. See
`<this skill>/references/self-review-and-diffstat.md` § *Diff-Stat Check*.

Write a `> Handover:` blockquote under the slice heading, after its rows and above any `> [AMBIGUITY]` lines already there — two to five lines, each with its own prefix:

```markdown
> Handover: landed <short-sha>..<short-sha> — what landed
> Do not re-derive: the facts the next slice must not rediscover
> Outcome: the script's last `slice-outcome: agent_result=` line without `slice-outcome: ` (agent_result=… verification_result=… slice_result=… <LABEL>)
> Surface: the `check` report (`undeclared:` / `untouched:`, or none)
> Open: one open question (optional)
```

The first three lines are required, in a one-slice plan too: an interrupted build's next session reads them.

**Unfinished slice**: when criteria end under `## Not finished`, leave the header `[ ]`, write `unfinished: <AC ids>` in the handover, and leave the slice in the next `ready` set; never renumber
or open a remainder slice. A header marked `[x]` with no `> Handover:` is the **forbidden state**.

**Task-boundary checkpoint**: then silently refresh `tasks/checkpoint.md` via the shared flush
(`bash <this skill>/../../hooks/pre-compact.sh </dev/null`), then re-run `slice.py ready`.

**Slice status**: a new block's header carries no task id; its status lives in the one feature issue (pre-flight links
it, `/wrap-up-session` closes it). A status write goes through `/task-registry`, never `gh`.

### Legacy block

A block `slice.py link` classifies as `legacy` is built as the `/build` row of
`<this skill>/../slice/references/plan-block.md` § *Legacy block* says.

## Phase 1.5 — Changed Verification Map

When the ready set is exhausted and one of the closed slices has a `user-facing` criterion, invoke
`/maintain-verification-skill --scope changed` with the session intent, the base-to-HEAD diff and the touched specs,
before Phase 2 so its map edits are tested and reviewed too. With no project-local verification skill, recommend
`/create-verification-skill`; never generate or launch one. `clean` and `changed` continue; `blocked` STOPS the build
and reports the maintainer's evidence, except on a `routine/fix/` branch (Pre-Flight).

## Phase 2 — Affected-Test Validation

When the ready set is exhausted, validate the closed slices. 3D or video deliverables first run
`<this skill>/references/design-stack-gates.md` § *Phase 2: 3D and video gates*.

1. Run the **affected-test command** against the base SHA, once over the whole build. It makes no "tests pass"
   claim: that needs the full suite, `/wrap-up-session` § *Full suite*.
2. Run each declared check — every `Lint: <command>` and `Typecheck: <command>` line below the `AGENTS.md` end marker —
   once, directly rather than through `cached-suite.sh`. Only an error in a file this build changed is a failure; fix
   it directly. A check that fails without naming a file (it cannot start, or its config is broken) is a failure too.
   Report errors in untouched files and go on. With neither line declared, run nothing: never search for a linter or
   guess a command, because a check runs only with a command a human chose.
3. Confirm all tests pass and no declared check fails; fix a failure (§ *When the evidence stops changing* bounds it)
   and re-run.

## Phase 3 — Quality Gate

Run `/quality-gate` on every file this build changed (`git diff --name-only` against the build's base), then re-run the
affected-test command and the declared checks (Phase 2) so its fixes add no regression.

## Phase 4 — Spec Validation (Persistence Loop)

Compare the build with the spec, in at most three rounds, using the evidence Pre-Flight's table names. First classify ACs owned by blocked or waiting slices as `⛔` (incomplete, never verified or looped). For each
remaining `user-facing` AC in the closed slices, invoke `/verify-evidence --scope e2e` unless this round already holds a PASS entry
for the current commit; then mark every remaining AC `✅` (unit or integration test), `✅✅` (e2e walkthrough) or `❌`
(missing). A `❌` adds tasks and loops back to Phase 1 — unless it repeats the previous round's failures or the third
round has ended: then halt and give the user the status, because another round of the same fix will not converge.

## Phase 4.5 — Ambiguity Batch Review

After Phase 4, grep this build's plan file `tasks/plans/<feature>.md` for lines starting with `> [AMBIGUITY]`
(Step 1), never context. With none, skip this phase silently. Otherwise show the user every line as one batch, each
with its pick, its alternatives and its slice, and **do not block** on a reply: proceed to Phase 5.

## Phase 5 — Backlog Update

If `tasks/backlog.md` exists, mark this build's item `[x]` only if every slice closed, and update
`tasks/project-context.md` `[CURRENT-PHASE]` when the phase is complete.

## Phase 6 — Build Report

End your turn with a report. Write it for a reader who did not watch the build: full sentences, no shorthand coined during the
run, every figure from real command output. It contains:

1. What is unfinished or blocked, first, with each reason and need.
2. Each slice's `> Outcome:` line, verbatim (`agent_result=<v> verification_result=<v> slice_result=<v> <LABEL>`).
3. Test totals from the last real run.
4. The evidence for each acceptance criterion.
5. The git state, including that nothing was pushed.
6. The next step, usually `/wrap-up-session`.

Two proofs run first, because scripts and `/wrap-up-session` read them: confirm every `[x]` slice header has its
`> Handover:` and an `> Outcome:` with `slice_result=True` (a miss, or an `[x]` whose `> Outcome:` is not
`slice_result=True`, is the forbidden state, reported as a build failure), then record the run with
`python3 <this skill>/scripts/run_ledger.py record …` (`references/run-ledger.md`); `/wrap-up-session`
§ *The Pull Request* re-runs the same idempotent `record` with `--pr`, from `--base "$(git merge-base <base-branch> HEAD)"`.

## Error Handling

- **Implementation or test failure**: § *When the evidence stops changing*.
- **Spec gap found late**: add tasks and loop back.
- **Build tool missing**: ask the user for the correct command rather than guessing one.
