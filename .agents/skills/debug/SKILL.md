---
name: debug
description: Systematically investigate, diagnose, and fix bugs using root cause analysis. Use when debugging errors, test failures, runtime issues, or when the user reports a bug. Integrates with the typed learning store (tasks/solutions/).
argument-hint: "[bug description | error message | #N | task-id]"
disable-model-invocation: false
harness: universal
---

# /debug — Bug Investigation & Fix

Fix a bug at its root cause. No fix lands
before a reproduction and a root cause chosen over the alternatives, because a
fix aimed at the symptom or the first hypothesis tends to land in the wrong
component and hide the bug.

## Pre-Flight — Load Context

1. **Grep the learning store**: `tasks/solutions/` frontmatter (`problem_type`,
   `module`, `tags`) for the failing area. Its known fix is the first candidate unless the issue supplies a *Proposed fix*. Like
   any candidate, it waits for Phase 2's failing regression test. An existing bug
   document is updated, not duplicated.
2. **Identify the bug**: an issue reference (`#N` or a task ID) is read through
   `task-registry show <ref>` (§ *Issue intake*); otherwise `$ARGUMENTS` is the
   description, and with none, ask for it.

### Issue intake

What a caller hands in becomes the investigation's inputs (`/sweep` issues:
`specs/sweep-routines.md`):

| Input | Becomes |
|---|---|
| *Reproduction* (numbered steps; last line `observed: … / expected: …`) | the reproduction step of Phase 1 — run it verbatim before anything else |
| *Proposed fix* | **candidate one** in the Phase 0.5 prelude, ahead of any different fix from the learning store. Investigate both and wait for Phase 2's failing regression test before applying either. |
| *Acceptance Criteria* | the pass condition for Phase 3, and the `- [ ]` criterion rows Phase 2 writes and runs through `/tdd` before the fix |
| *Evidence* (four-axis tag, `file:line`, `discovered:` stamp) | the prior for the prelude's ranking; a `75` names what it turns on and the prelude reads that first |
| *`/perf debug` baseline* (the command, its run count, the baseline file `tasks/perf/<slug>-baseline.json` and the expected number) | the Phase 1 reproduction and the Phase 2 failing proof |

A `tech-debt` task has no reproduction: Phase 1 writes the failing test from its
acceptance criteria.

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
Preserve its non-zero result and open no PR. A
reproduction that fails as expected and leaves a practical path forward is not
an escalation: record `Reproduction confirmed` and continue to Phase 2.

## Phase 0.5 — Root-Cause Prelude (MANDATORY before any Edit)

Before the first edit, state the reproduction, the cause you picked with its
`file:line` and evidence level, and at least one alternative with the check
that ruled it out. List as many candidates as the evidence supports, not a fixed
number: one candidate with nothing ruled out is speculation, even for an
obvious bug. An issue's *Proposed fix* is candidate one; a paraphrase adds none.

Then pick a branch, name the disconfirming evidence and proceed: the person can
redirect at any time, and the run does not stop for them
(`<this skill>/../../references/asking-the-person.md`). On a `routine/` branch,
record the prelude in the turn output. A redirect ("that's not the bug", "stop
guessing") means the work left the evidence: re-read the error and
re-run the prelude with the new information.

With no reproduction, ask for logs or exact steps before Phase 1. On a
`routine/fix/` branch there is no user: invoke § *Canonical unattended escalation owner* and preserve its non-zero result.

## Phase 1 — Reproduce & Isolate

Outcome: a minimal reproduction and a root cause you can point at with `file:line`, ranked by the strength of its evidence
(`evidence-hierarchy.md`: a controlled reproduction is strongest; naming, proximity and
intuition are weakest). Read the source before forming hypotheses. Exact manual
steps may reproduce the bug while you diagnose; they never stand in for the failing regression
test Phase 2 starts from.

Do this in the session by default. Delegate to a Builder-tier agent with the `diagnose` work type and the brief
`<this skill>/../build/references/delegated-slice.md` (`<this skill>/../../references/model-routing.md` § *Tiers*) only when the investigation would crowd the session's
context (a large unfamiliar subsystem, long logs), briefed with the bug report, the store
matches and the outcome above.

When the bug cannot be reproduced, ask for more context. Unattended on a `routine/fix/` branch, invoke § *Canonical unattended escalation owner*; no PR.

## Phase 2 — Fix

**A failing regression test comes before any edit to source** (`/tdd` § *Prove-It — for bugs*), on both
paths. In the session, run the bug through `/tdd`: write the test that exhibits it, run it, and
read the failure (it must be the reported symptom), then fix the root cause and run the test green. A delegated fix (Builder tier, `debug` work type, the same
brief plus the root cause and reproduction) spells out the same order: the failing test and its red output first, the fix after; its report shows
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
```

The rows follow the cause the prelude confirmed, not the issue's wording. `/debug` then runs the rows through `/tdd` itself (Prove-It: each
row's test fails first, then the fix makes it pass) and ticks each row when its
test passes. A legacy block's `TDD` rows run the same way
(`<this skill>/../slice/references/plan-block.md` § *Legacy block*).

### When the evidence stops changing

`/build` § *When the evidence stops changing* applies here as written. Write each `> Tried:` line into the bug document's investigation
narrative, where its dead ends already belong. Ask the user instead of resetting when the
evidence points at the design (each fix exposes new coupling or symptoms elsewhere): that is
the user's architecture question, not a harder bug.

## Phase 3 — Verify

Run the reproduction test, then the affected tests, through
`<this skill>/../build/scripts/cached-suite.sh -- <command>`, and wait for each once
(`<this skill>/../../references/waiting.md`). The fix is verified when both
pass. The full suite runs once, at `/wrap-up-session` § *Full suite*; until it is green, report
the fix as verified against the reproduction and the affected tests, never as a fixed bug
(`/verify-evidence` requires the full suite for that claim). A regression goes back to Phase 2 under the
same evidence rule; when it stops there, report what was fixed, what still fails, and the
hypotheses for the rest. On a `routine/fix/` branch, a test or verification that cannot start
for a practical obstacle (a missing service, credential, runtime or fixture) after the
reproduction was confirmed is not a regression: it goes to
§ *Canonical unattended escalation owner* as `verification-blocked` with
`reproduction-state=reproduced`, while a test that runs and fails its assertion stays a regression.

## Phase 4 — Record & Learn

Several root causes are fixed one at a time, each with its own bug document and
verification.

**The bug document** (`tasks/solutions/bugs/<slug>.md`, created with the
directory when absent) follows the
[bug document template](templates/bug-report-template.md): frontmatter carries
the fields; status and the regression-test name go in the body. The status is
`verified — YYYY-MM-DD (full suite pending)`, with the `**Regression test**:` line naming the test Phase 2 ran red and then green: `/wrap-up-session` § *Commit and push* makes it `fixed` after its full suite (a
batch's coordinator does it once the batch merges, `<this skill>/../wrap-up-session/references/batch-close.md` § *Marking the batch's bugs fixed*). A
document found in Pre-Flight is updated in place, never given a sibling.

**The lesson**: a reusable pattern beyond the fix gets a knowledge-track document
(`problem_type: pattern`, with `applies_when`, per `/learn`), cross-linked from
the bug document; a trivial bug gets none.

## Phase 5 — Report

The report contains:

- the root cause, with its `file:line`;
- the fix and the files changed;
- the reproduction test and the affected tests, with their results;
- the full suite as not run here (`/wrap-up-session` runs it);
- the bug document's path, added or updated;
- the lesson, captured or skipped;
- the next steps: `/quality-gate`, then `/wrap-up-session`.
