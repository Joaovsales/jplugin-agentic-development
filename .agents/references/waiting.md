# Waiting

How every skill waits on a pending job — a test run, a CI watch, a deployment
build — so the job is resolved once, and no turn is spent asking whether it is
done (specs/resolve-each-wait-once.md).

Applies to `/build`, `/debug`, `/verify-evidence` and `/wrap-up-session`, and to
any worker they dispatch.

## Take the first path the host offers

1. **Notification.** The host reports completion to this owner and resumes it:
   Claude Code's `run_in_background`, in the session that launched the task.
   Launch the command itself as a background task and wait for its completion
   notification. While it runs, do only work that leaves the working tree
   alone, such as drafting the PR body in a scratch file. Never wait in a
   foreground `sleep` or agent-side poll loop.
2. **Blocking wait.** No notification reaches this owner — a worker or
   sub-agent, a host with no background tasks — but one tool call can block
   until the job ends. Start the command with
   `<jplugin root>/skills/build/scripts/job.py start -- <command>` and run
   `job.py wait <id>`; or use a command that blocks on its own, such as
   `gh_pr.py checks <n> --watch`. One call, one result.
3. **Bounded backoff.** Each tool call must return quickly. On a job record,
   repeat `job.py wait <id> --for <seconds>`, which prints a `pending` line
   until the outcome lands. On a status that cannot block at all (a deployment
   CLI), check 5 s after starting, double the interval each time up to 60 s,
   and stop at the target's timeout with `timeout`. A transient error from the
   check is retried inside the same backoff and never consumes a fix iteration.

Choose the path once per job, and never mix a notification with a poll of the
same job. A notification, an outcome or a status from another job — an
earlier launch of the same command, a sibling's task — answers nothing: only
the id this wait started counts.

## One outcome, and only a pass satisfies a gate

`job.py` records each job under the repository's common git directory, so a
wait can begin before or after the job ends, from any worktree, and every
read gives the same answer:

| Outcome | `wait` exit | Means |
|---|---|---|
| `passed` | 0 | the command exited 0 — the only outcome that satisfies a gate |
| `failed` | 1 | the command exited non-zero: fix the root cause, a fix attempt |
| `not-run` | 3 | nothing ran: exit 3 (the `cached-suite.sh` refusal), no start, or a dead runner |
| `cancelled`, `timeout` | 4 | `job.py cancel`, or the deadline (`start --deadline`, default 4 h) |
| (pending) | 5 | `--for` (default 540 s) ended first: wait again |

The first outcome recorded is final. `cancel` and the deadline stop the
command's process group, so a wrapped suite releases its lock; the command's
own end, arriving after that, is noted as ignored on stderr.

**A refusal is not a test result.** `not-run`, `cancelled`, `timeout` and a
pending wait mean no verdict. Exit 3 with `cached-suite: a suite is already
running` on stderr means nothing ran: never treat it as a failure to fix, and
never count it as a fix attempt. Report the timeout the wrapper printed.

## A worker that cannot wake itself

A worker's turn ending is the event its coordinator sees; nothing wakes it
later. It ends its turn only with an explicit result: when it started a job,
it waits inside its turn on path 2 or 3, or its result is the transfer line

```
[WAITING] job <id> — <what it verifies>
```

The job keeps running and its record stays readable, so the coordinator that
dispatched the worker runs `job.py wait <id>` and owns the outcome. Ending a
turn with a pending job and neither result is the detached-job park
(`subagent-resilience.md` § *The detached-job park*).
