# Unattended runs

> Read by `/wrap-up-session`, `/sweep`, `/make-it-simpler --weekly`, the front
> door and `/debug`. Contract: `specs/routine-agnostic.md`. The harness decides when a run
> starts and how it runs (its schedule, its branch, its model); this file is what
> Jplugin does differently when nobody is watching.

## What "unattended" means

A run is unattended only when its prompt says nobody is watching, or its caller
declares it:

- **The prompt.** A scheduled task's prompt is the skill call itself
  (`/sweep --routine <lens>`, `/make-it-simpler --weekly`, `/session-recap …`),
  and an issue trigger's is the front door given `#N`; each should say that
  nobody is watching.
- **The caller.** `/yolo` and `/auto-push` each carry a **Terminal PR
  assertion — unattended** row in the override table they pass to wrap-up, and
  `/sweep` and `/make-it-simpler --weekly` pass on what their prompt said.

No branch name, environment variable or session shape says a human stopped
watching; only the prompt or the caller knows, so only they can say. What it
changes is stated where it applies: `/wrap-up-session` § *Quality receipt*
(*Approving a HOLD*) and § *Terminal PR assertion*, `/debug` § *Unattended
stop*, the front door's § *Crossing the plan handover*, and § *Unattended scan* below.

## Step ledger

`/sweep` and `/make-it-simpler --weekly` write their executed step list into
the PR body, one row per mandatory step: that list into the PR body, always,
and nowhere else. A step that could not run **keeps its
row**, carrying `skip: <reason>` — retained, never deleted.

Silent omission is the one thing that is never allowed. Pipeline #93 shipped
green with `/quality-gate` and the pre-push reviewers never having run — *not by
decision, by omission*. Human PR review is a real backstop for bad code and no
backstop at all for an **absent gate**, because an absent gate leaves no trace
in the diff a reviewer reads. A materialized row does. Steps marked
**non-skippable** may still fail to run, but their row reaches the PR body
either executed or carrying its reason.

The rows are the skill's own steps: `/sweep` § *Steps*, and `/make-it-simpler`
§ *Weekly* plus its numbered steps. They are not restated here.

## Unattended scan

The pre-push hook scans every push made with `UNATTENDED_SCAN=1`, and no other, with `scripts/unattended_scan.py`: a fixed,
standard-library ruleset over the lines the push adds and the session's
tool-call commands (`--transcript "${UNATTENDED_SCAN_TRANSCRIPT:-auto}"`). A
high-severity hit (exit 1) or a scan that could not run (exit 2) refuses the
push with `BLOCKED: unattended scan …`; medium hits print and pass. The branch
name says nothing, so an unattended run (§ *What "unattended" means*) pushes with
`UNATTENDED_SCAN=1`.
`SKIP_PREPUSH=1` does not skip it. `specs/unattended-scan.md` is the contract;
the rules, their fixtures and their known false negatives are
`scripts/unattended-scan-rules.json`, and a project adds rules — never removes
one — in `.agents/unattended-scan-rules.json`.

A refusal is a push-gate refusal: never bypass it (`--no-verify` is a human's
override, not the session's). For new refs, the hook reads the remote base SHA;
policy comes from that anchor's local commit object. A could-not-run refusal
(offline lookup or an unfetched anchor) has no findings to file: restore remote
access, run `git fetch <push remote>`, and retry. For a finding refusal, wrap-up
files the findings once before § *Terminal PR assertion*:

```bash
python3 <this skill>/../task-registry/scripts/task-registry.py upsert \
  --derive-id unattended-scan --source "<branch>" --kind bug \
  --title "Unattended scan refused <branch>" \
  --evidence "<one finding line, verbatim>" --evidence "<next finding line>" --apply
```

Repeat `--evidence` once per finding; each value must be a single line.
The report names the refusal, each rule id it printed and the filed task. The
work stays on the local branch for a human to review.

## E2E handoff on an unattended fix

If `/verify-evidence --scope e2e` returns a structured blocked outcome on an
unattended fix run, hand its exact command, evidence, and reproduction state to
`/debug` § *Unattended stop*, which ends the run non-zero; do not offer
acknowledgement or continue to the PR assertion.
