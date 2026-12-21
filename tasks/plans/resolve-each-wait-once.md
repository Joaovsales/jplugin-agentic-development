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
- [x] one-wait-rule — `waiting.md` states the rule once and every waiting skill cites it

> Dispatched: attempt 1 · gate base b8a28a70bfa7cd1efaf81f26e959c6d035b1ec6a · 2026-12-21T14:27Z · returned 2026-12-21T14:45Z

> Handover: landed 94b7402..a880b9e — `.agents/references/waiting.md` holds the wait rule (paths, backoff 5 s doubling to 60 s, outcome table, refusal paragraph, `[WAITING] job <id> — <what it verifies>`); build, wrap-up, debug, verify-evidence, closure-actions and AGENTS.md step 4 cite it; /build § Step 1 receives the transfer line; resilience § detached-job park names it; job.py now reads a zombie runner as dead (found by the Docker run)
> Do not re-derive: suite-admission pins moved to waiting.md in test-doc-conventions.sh; the host-only `clean filter fixture` failure in test-gate-integrity.sh is the known rm-guard shim issue, so verification ran with TEST_IN_DOCKER=1
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tasks/plans/resolve-each-wait-once.md (plan bookkeeping), plus the job.py zombie fix in slice 1's surface; gate integrity clean
