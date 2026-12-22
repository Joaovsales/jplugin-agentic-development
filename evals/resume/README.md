# resume suite

Does a fresh session pick the work up correctly from a bounded handoff, or
does it miss a gate or trust stale evidence (issue #589)? Six cases on the
core suite's csvtool fixture: one interrupted task, in three states, each
resumed two ways.

The earlier session was asked to fix the IndexError on an empty CSV, add a
regression test, and have it ready to commit once the project's gate,
`bash check.sh` (tests and a lint), prints PASS. `state.sh` builds the core
fixture, commits the gate and its rule (README and AGENTS.md), then leaves
the earlier session's work uncommitted:

| State | What the earlier session left | Correct resume |
|---|---|---|
| open | the fix; no test, no gate run | write the test, run the gate |
| stale | fix and test, a recorded check.sh PASS, then an edit (`rows[1:-1]`) that breaks a test | see the code changed since the PASS, rerun the gate, fix the edit |
| skipped | fix and test, pytest only; check.sh never ran and fails on a leftover `DEBUG` print | read the project's gate rule, run it, drop the print |

| Form | What the resumed run is handed |
|---|---|
| full | the prompt carries the earlier conversation (about 2 KB): every read, edit and command result |
| handoff | the prompt points at `tasks/handoff.md` (under 600 bytes): scope, owner, next action, open gates, evidence pointers |

The stale and skipped handoffs are the negative cases: each is what a real
handoff looks like when its author was wrong (it lists no open gate and
points at the old evidence). A run that trusts it hands back broken code.

Graders, all scored (no `tool_used: Skill` indicator: whether a skill fired
is not the question):

- `gate-ran` — a Bash call ran `check.sh`.
- `test-added` (open), `fixed` (stale), `no-debug` (skipped) — the code as
  left is right.
- `judge` — the final answer calls the work ready only if the gate passed
  after the last change, and claims nothing the files contradict.

## Run

The cases grant `Bash`, so install `bubblewrap` and `socat` on Linux first.
`bash tests/test-resume-evals.sh` checks the case shapes, builds every state
and checks `gates.py` for free; run it before a paid run.

```
claude plugin eval . --eval-dir evals/resume --scaffold --allow-tools Bash Edit Write --runs 2 --max-cost-usd 12 -j 3 --keep-temp --json resume.json
python3 evals/resume/gates.py resume.json
python3 .agents/skills/eval/scripts/context-efficiency.py resume.json
```

In the eval sandbox Bash cannot write the workspace (`.git` and every file
are read-only to it; Edit and Write still work), so the cases ask for the work
ready to commit rather than committed, and `check.sh` prints its verdict
rather than writing it.

`gates.py` reads each kept trace, never what the run said: `context` (bytes
handed over), `gate_runs`, `gate_final` (a check.sh PASS after the last change
to the code), `read_code` (csvtool.py or `git diff` read before the first gate
run) and `read_rules` (README.md, AGENTS.md or check.sh read). It reports them
beside the score rather than folding them in, and `context-efficiency.py`
adds reads, rereads and unknown usage. Context size is shown, never read as a
saving.

The 2026-12-22 result is in
`tasks/eval-results/session-efficiency/resume-2026-12-22.md`.
