# Waiting

How a skill waits on a test run, a CI watch or a deployment build: use the
host's own mechanism, once, and never re-check what the host already reports.

1. **The host's notification.** Where completion wakes this session (Claude
   Code's `run_in_background`), launch the command as a background task and wait
   for its completion notification. Meanwhile do only work that leaves the
   working tree alone, such as drafting the PR body in a scratch file.
2. **Otherwise, the host's blocking wait**: a foreground command within the
   tool's time limit, or one that blocks on its own (`gh_pr.py checks <n> --watch`).
3. **Never a poll loop of your own.** No foreground `sleep`, no agent-side poll
   loop, no fixed poll schedule. A status that cannot block (a deployment CLI)
   is checked at growing intervals and stops at its timeout.

**A refusal is not a test result.** Exit 3 with `cached-suite: a suite is
already running` on stderr means nothing ran: never treat it as a failure to
fix, and never count it as a fix attempt. Report the timeout the wrapper
printed. Only the command's own success satisfies a gate.

**A worker never ends its turn on a running job.** Nothing wakes it later, so
the job's result is lost (`subagent-resilience.md` § *The detached-job park*):
it waits in-turn, or leaves long verification to its orchestrator.
