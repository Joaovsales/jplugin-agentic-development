---
name: debug
description: Systematically investigate, diagnose, and fix bugs using root cause analysis. Use when debugging errors, test failures, runtime issues, or when the user reports a bug. Integrates with the typed learning store (tasks/solutions/).
argument-hint: "[bug description | error message | #N | task-id]"
disable-model-invocation: false
harness: universal
---

# /debug — Bug Investigation & Fix

Investigate and fix bugs by root cause, using the typed learning store, and verify the fix through the project's tests.

## The Iron Law

No fix before the root-cause prelude (Phase 0.5) and a reproduction (Phase 1).

You cannot propose fixes until:
1. The **Root-Cause Prelude** (Phase 0.5) has listed 3 candidates and picked one based on disconfirming evidence, AND
2. Phase 1 (Reproduce & Isolate) has produced a minimal failing reproduction.

A fix aimed at the symptom, or at the first hypothesis without the others weighed, tends to land in the
wrong component and hide the bug instead of removing it.

## Pre-Flight — Load Context

1. **Grep the learning store**:
   - Grep `tasks/solutions/` frontmatter (`problem_type`, `module`, `tags`) for
     documents matching the failing area — bug-track documents are prior
     investigations, knowledge-track documents are patterns and gotchas
   - Check if the current bug matches a known root cause. Its known fix is the first
     candidate unless the issue supplies a *Proposed fix*. Like any candidate, it
     waits for Phase 2's failing regression test.
   - If a matching bug document exists, reference and update it rather than
     starting a duplicate investigation

2. **Identify the bug**:
   - If `$ARGUMENTS` is an **issue reference** — `#N` or a registry task ID — read
     it through `task-registry show <ref>` (never a tracker CLI). The body a
     `/sweep` filed carries a *Reproduction*, a *Proposed fix*, acceptance
     criteria, and evidence; § *Issue intake* below says what each becomes.
   - Otherwise, if `$ARGUMENTS` provided: use as the bug description
   - If no arguments: ask the user to describe the bug, provide error output, or point to the failing test

### Issue intake

What a caller hands in becomes the investigation's inputs. An issue filed by
`/sweep` (see `specs/sweep-routines.md`) was written so a cheaper model can work
it cold, and a `/perf debug` baseline is already a measured reproduction:

| Input | Becomes |
|---|---|
| *Reproduction* (numbered steps; last line `observed: … / expected: …`) | the reproduction step of Phase 1 — run it verbatim before anything else |
| *Proposed fix* | **candidate one** in the Phase 0.5 prelude, ahead of any different fix from the learning store. Investigate both and wait for Phase 2's failing regression test before applying either. |
| *Acceptance Criteria* | the pass condition for Phase 3, and the `- [ ]` criterion rows Phase 2 writes and runs through `/tdd` before the fix |
| *Evidence* (four-axis tag, `file:line`, `discovered:` stamp) | the prior for the prelude's ranking; a `75` names what it turns on and the prelude reads that first |
| *`/perf debug` baseline* (the command, its run count, the baseline file `tasks/perf/<slug>-baseline.json` and the expected number) | the Phase 1 reproduction, run verbatim, and the Phase 2 failing proof |

A `tech-debt` task read this way has no reproduction: its proposed fix and
evidence enter the prelude the same way, and Phase 1 writes the failing test
from the acceptance criteria instead.

### Canonical unattended escalation owner

On a `routine/fix/` branch, this skill owns investigation escalation. When the
reproduction is inconclusive, cannot start for a practical environment reason,
or later verification cannot safely run, invoke this command exactly once:

```bash
python3 <this skill>/../task-registry/scripts/task-registry.py escalate "#N" \
  --reason <inconclusive|execution-blocked|verification-blocked> \
  --reproduction-state <not-reproduced|unverified|reproduced> \
  --run-at <timezone-aware-timestamp> --repro-command '<exact command>' \
  --observed '<observed result and remaining gap>' \
  --evidence <retained-run-artifact> --apply --approve
```

Use `--evidence-unavailable '<reason>'` only when no artifact survives. Pass a
validated blocker v1 file only when the obstacle is independently actionable.
The command records the hold, readback, optional blocker, parent report, and
exclusive run artifact. Preserve its non-zero result and open no PR. A
reproduction that fails as expected and leaves a practical path forward is not
an escalation: record `Reproduction confirmed` and continue to Phase 2.

## Phase 0.5 — Root-Cause Prelude (MANDATORY before any Edit)

Before touching a single file, post this block, pick a branch, name the disconfirming
evidence and proceed: the person can redirect at any time, and the run does not stop
for them (`<this skill>/../../references/asking-the-person.md`). On a `routine/`
branch, record the block in the turn output. This exists because
the commonest debugging failure is committing to the first hypothesis and editing the wrong
component.

### Required output — "Top-3 Candidates"

```
🔎 Root-Cause Prelude — [bug summary]

Reproduction confirmed: [YES — <how> | NO — need <screenshot/logs/steps>]

Top-3 candidate root causes (ranked by prior likelihood):

1. [hypothesis] — <component/file:line>
   Supporting: [observation + evidence level 1-6]
   Disconfirming test: [one cheap check that would rule this OUT]

2. [hypothesis] — <component/file:line>
   Supporting: [observation + evidence level]
   Disconfirming test: [cheap check]

3. [hypothesis] — <component/file:line>
   Supporting: [observation + evidence level]
   Disconfirming test: [cheap check]

Picked: #<N> because [disconfirming evidence for others is stronger than for this].
```

### Rules

- **Do not skip this block** even for "obvious" bugs. Obvious bugs are where wrong-component detours happen.
- **Do not collapse to 1 candidate** until disconfirming checks have been run on the other two. Listing one candidate = speculation.
- **If reproduction is `NO`**: STOP and ask the user for a screenshot, log excerpt, or exact repro steps. Do not proceed to Phase 1. On a `routine/fix/` branch there is no user: invoke § *Canonical unattended escalation owner* and preserve its non-zero result.
- **If the issue supplies a proposed fix**: it is candidate #1. Rank a different learned fix next and fill the remaining slots with hypotheses in other components. A paraphrase adds no candidate. The evidence decides which candidate to pursue.
- **If the user redirects** ("look at X instead", "that's not the bug"): re-run this prelude with their new information. Do not continue with the old hypothesis.

Only after the prelude passes does Phase 1 begin.

---

## Phase 1 — Reproduce & Isolate

Outcome: a minimal reproduction and a root cause you can point at with `file:line`, ranked by the strength of its evidence
(`evidence-hierarchy.md`: a controlled reproduction is strongest; naming, proximity and
intuition are weakest — down-rank a hypothesis that rests only on those). Read the relevant
source before forming hypotheses, and use the learning store's matches as priors. Exact manual
steps may reproduce the bug while you diagnose; they never stand in for the failing regression
test Phase 2 starts from.

Do this in the session by default. Delegate to a Builder-tier agent with the `diagnose` work type and the brief
`<this skill>/../build/references/delegated-slice.md` (`<this skill>/../../references/model-routing.md` § *Tiers*) only when the investigation would crowd the session's
context — a large unfamiliar subsystem, long logs — and then brief it with the bug report,
the store matches, and the outcome above; it returns the root cause, its evidence level, the
affected files and lines, the reproduction and a recommended fix.

**If the bug cannot be reproduced**: ask the user for more context (logs, steps, environment). Do not guess. Unattended on a `routine/fix/` branch, invoke § *Canonical unattended escalation owner*; no PR.

## Phase 2 — Fix

**A failing regression test comes before any edit to source** (`/tdd` § *Prove-It — for bugs*), on both
paths. In the session, run the bug through `/tdd`: write the test that exhibits it, run it, and
read the failure — it must be the reported symptom — before touching the fix; then fix the root
cause, not the symptom, and run the test green. A delegated fix goes to a Builder-tier agent with the
same brief, the `debug` work type, the root cause, the affected files and lines, the reproduction, and the same
order spelled out: the failing test and its red output first, the fix after; its report shows
both runs. Name the test on the bug document's `**Regression test**:` line. For a `/perf`
baseline, a test that fails at the baseline is the failing proof when one can exhibit the
slowness; otherwise the baseline measurement is, and the `**Regression test**:` line names the
baseline command and its file under `tasks/perf/`. When no automated
test can exhibit the bug, stop before editing and ask the user how to prove it; unattended on a
`routine/fix/` branch, invoke § *Canonical unattended escalation owner*.

### Issue intake: the fix block comes first

When the bug came in as an issue that carries a *Proposed fix* and acceptance
criteria, write the fix block before the fix — one plain row per criterion,
under a heading naming the issue:

```
## Fix: #N — <title>

- [ ] <criterion the fix must make true>
- [ ] <criterion the fix must make true>
```

The proposed fix is decomposed as the prelude confirmed it, not as the issue
wrote it: where Phase 1 disproved a step, the row states the criterion the
replacing step satisfies. `/debug` then runs the rows through `/tdd` itself
(Prove-It: each row's test fails first, then the fix makes it pass) and ticks
each row when its test passes; `/build` is not involved. A legacy block's `TDD`
rows run the same way (`<this skill>/../slice/references/plan-block.md` § *Legacy block*).

### When the evidence stops changing

`/build` § *When the evidence stops changing* applies here as written: judge each failed fix by
what its proof showed, change the strategy once at the first stall, and end a further stall
with the `> Blocked:` line. Write each `> Tried:` line into the bug document's investigation
narrative, where its dead ends already belong. Ask the user instead of resetting when the
evidence points at the design — each fix exposes new coupling somewhere else, needs a large
refactor, or creates new symptoms elsewhere: that is a question about the architecture for the
user, not a harder bug.

## Phase 3 — Verify

Run the reproduction test, then the affected tests, through
`<this skill>/../build/scripts/cached-suite.sh -- <command>`, and wait for each once
(`<this skill>/../../references/waiting.md`). The fix is verified when the
reproduction passes and the affected tests stay green. The full suite runs once, at
`/wrap-up-session` § *Full suite*; until it is green, report the fix as verified against the
reproduction and the affected tests, never as a fixed bug (`/verify-evidence` requires the reproduction and the full suite for that claim). A regression goes back to Phase 2 under the
same evidence rule; when it stops there, report what was fixed, what still fails, and the
hypotheses for the rest. On a `routine/fix/` branch, a test or verification that cannot start
for a practical obstacle (a missing service, credential, runtime or fixture) after the
reproduction was confirmed is not a regression: it goes to
§ *Canonical unattended escalation owner* as `verification-blocked` with
`reproduction-state=reproduced`, while a test that runs and fails its assertion stays a regression.

## Phase 4 — Record & Learn

### Write the Bug Document (`tasks/solutions/bugs/<slug>.md`)

Create or update a bug-track document using the
[bug document template](templates/bug-report-template.md): frontmatter carries
`title`, `date`, `problem_type`, `module`, `tags`, `symptoms`, `root_cause`,
`resolution`; status and the regression-test name go in the body. The status is
`verified — YYYY-MM-DD (full suite pending)`, with the `**Regression test**:` line naming the test Phase 2 ran red and then green: `/wrap-up-session` § *Commit and push* makes it `fixed` after its full suite (a
batch's coordinator does it once the batch merges, `<this skill>/../wrap-up-session/references/batch-close.md` § *Marking the batch's bugs fixed*). If a document
for this bug already exists (found in Pre-Flight), update it in place — never
create a sibling. Create `tasks/solutions/bugs/` if absent.

### Capture Lesson

If this bug reveals a reusable pattern beyond the fix itself, write a
knowledge-track document (`problem_type: pattern`, with `applies_when`) per the
/learn conventions, cross-linked from the bug document.

Skip if the bug was trivial (typo, missing import, etc.).

## When the user says the approach is off

"Did you actually check?", "stop guessing", "try something different": each means the work has left the evidence.
Return to Phase 1, re-read the error, and gather fresh evidence before the next fix.

## Phase 5 — Report

```
══════════════════════════════════════
  DEBUG COMPLETE — [Bug Summary]
══════════════════════════════════════

🔍 Root Cause: [1-2 sentence explanation]
🛠️  Fix: [what was changed]
📁 Files Changed:
  [git diff --stat summary]

🧪 Tests:
  - Reproduction test: [PASS]
  - Affected tests: [N passing, 0 failing]
  - Full suite: [not run here — /wrap-up-session § Full suite runs it before push]

📋 Bug Document: [tasks/solutions/bugs/<slug>.md added/updated]
📝 Lesson: [captured / skipped — trivial bug]

Next: /quality-gate, then /wrap-up-session.
══════════════════════════════════════
```

## Error Handling

- **Cannot reproduce**: Ask user for more context. Do not proceed without reproduction. On a `routine/fix/` branch, invoke § *Canonical unattended escalation owner* — never a prompt, never a PR.
- **Fix introduces new failures**: Revert and try an alternative approach, within § *When the evidence stops changing*.
- **Multiple root causes**: Fix one at a time. Each gets its own bug document and verification.

## Key Principles

- **Root cause, not symptoms**: Never patch around the bug. Find and fix the actual cause.
- **Reproduce first**: No fix without a failing test that proves the bug exists.
- **Store-informed**: Always grep the learning store before investigating from scratch.
- **Record everything**: Every bug gets a store document. Every non-trivial fix generates a lesson.
