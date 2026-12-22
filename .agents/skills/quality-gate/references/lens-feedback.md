# Lens: `feedback` — what the harness tells the model

**Question**: "After this returns, does the agent know what to do next?" — judged on what a tool, command, hook or sub-agent dispatch hands back to the agent that called it.

Tag every finding from this lens `(lens: feedback)`. List the boundaries the diff touches: a tool or command an agent runs, a hook whose output reaches the agent, a wrapper that shortens or times out another command, a dispatch whose reply the caller reads. With none, the lens is `none`.

## Four paths
For each boundary, ask what comes back on each path it has:

| Path | A finding when the return | Smallest fix |
|------|---------------------------|--------------|
| success | is a bare status word, or leaves out what changed, so the agent re-reads the file | return the diff |
| truncation | keeps the start of a long output and loses the end, where the error is | cut the start, keep the end, and say where the full output is |
| timeout | comes after killing a server or process the agent started and still needs | stop only the command that timed out |
| wrong argument | does not name the expected argument, or the values it accepts | name both in the error |

## Reproduce it
Run each path the diff touches through the probe, in a scratch copy, never in the reviewed tree:

```bash
python3 <this skill>/scripts/feedback-probe.py success --changes <file> -- <command>
python3 <this skill>/scripts/feedback-probe.py truncation --full <file with the full output> -- <command>
python3 <this skill>/scripts/feedback-probe.py timeout --port <n> -- <command>
python3 <this skill>/scripts/feedback-probe.py wrong-argument --argument <name> --accepts <value> ... -- <command>
```

`FIRES` (exit 1) is the evidence for a finding at `100`, `QUIET` (exit 0) is none, and `NOT JUDGED` (exit 2) means the command never reached that path: change the input. The timeout path expects the timed-out command to exit non-zero. Pipe a hook's event in on stdin. For a boundary the probe cannot run — a sub-agent dispatch, a process with no port — the reproduction is another command or test whose output shows the defect, such as the `sed -n` that prints a dispatch's return format.

- `evidence:` quotes the line that builds the return, then the reproduction command and its verdict. **No reproduction, no finding**, at any confidence: name the path in `Not checked:` instead.
- Severity: `MUST-FIX` when the return hides a failure or destroys work the agent needs (a lost end, a killed process); `SHOULD-FIX` when it costs a re-read or a guess (a bare success, an unnamed argument).

## Not a finding
- A silent success that leaves the agent nothing to learn: a passing check, a recurring job (`AGENTS.md` § *Observability Discipline*), a command that changed nothing.
- A summary that names where the full result is, when the agent does not need the rest to act.
- An error that is wrong, swallowed or leaks a secret: that is correctness or the security lens. An error the module could define away is the design lens. This lens reads only what the message tells the agent.
