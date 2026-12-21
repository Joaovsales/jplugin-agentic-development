## Plan: resolve-each-wait-once
> Spec: specs/resolve-each-wait-once.md
> Issue: #587

### Slice 1/2 — job-record
- [x] job-record — `job.py` records a job, resolves it to one outcome and maps only `passed` to exit 0

> Dispatched: attempt 1 · gate base 65eeb50fbbe0e5a714cfeaabb869c38ec068d0ed · 2026-12-21T14:21Z · returned 2026-12-21T14:27Z

> Handover: landed 62d71a8..94b7402 — `job.py start|wait|cancel` in build/scripts; records under `<git-common-dir>/jplugin-jobs/<id>/` (job.json, runner.pid, child.pid, log, outcome, ignored); first write of `outcome` (O_EXCL) wins; wait exits 0 passed, 1 failed, 3 not-run, 4 cancelled/timeout, 5 pending, 2 invalid/unknown id; defaults --deadline 14400, --for 540; start prunes resolved records older than 7 days
> Do not re-derive: id form `\d{8}T\d{6}Z-\d+-[0-9a-f]{6}`; pending line is `job: <id> pending exit=- log=<path>`; late-completion note `job: late <outcome> ignored: outcome already recorded` goes to wait's stderr; tests/test-job.sh covers AC1-AC3 (39 assertions)
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: specs/resolve-each-wait-once.md, tasks/plans/resolve-each-wait-once.md (plan bookkeeping and one edge-case line); gate integrity clean

### Slice 2/2 — one-wait-rule
- [ ] one-wait-rule — `waiting.md` states the rule once and every waiting skill cites it

> Dispatched: attempt 1 · gate base b8a28a70bfa7cd1efaf81f26e959c6d035b1ec6a · 2026-12-21T14:27Z
