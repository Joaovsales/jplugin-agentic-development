---
title: Wrap-up lets a STOP receipt reach a pull request
date: 2026-12-28
problem_type: bug
module: quality-gate and wrap-up-session
tags: [quality-receipt, wrap-up, baseline-failures]
symptoms: A PR with a STOP receipt and a run record passed wrap-up-check.
root_cause: The PR check accepted any receipt line, and wrap-up treated a stored STOP as generic staleness.
resolution: Reject STOP explicitly in the PR check and closure loop. Store and validate the affected-test run at the merge base when claiming a pre-existing failure.
---

**Status**: fixed — 2026-12-28

**Regression test**: `tests/test-wrap-up-pr-check.sh`, `tests/test-closure.sh`, `tests/test-quality-receipt.sh`

The #681 reproduction passed the original PR check with a STOP line and a run
record. `receipt.py check` already reported `stale verdict STOP`. The PR body
parser failed to evaluate it, and the closure engine had no STOP observation
at its first receipt check. The installer fixture already cleared
`PI_CODING_AGENT_DIR` on `master` when this investigation began.
