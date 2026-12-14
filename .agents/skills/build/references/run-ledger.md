# Run ledger — who records what

Every run that ships, build or not, leaves one record,
`tasks/runs/<run-id>.json`, written only through
`<this skill>/../build/scripts/run_ledger.py` (contract: `specs/run-ledger.md`).
The records are committed with the run's other `tasks/` files. No record holds
a total: `run_ledger.py stats` derives first-pass rate, attempts per merged PR
and cost and tokens per merged PR from the files each time it runs.

## The session

Both recording callers pass `--session <id>`, the id of the session that runs
the call: `$CLAUDE_CODE_SESSION_ID` on Claude Code. Where the harness exposes no
id (Pi, Codex), mint one at the first ledger write of the session
(`python3 -c 'import uuid; print(uuid.uuid4())'`) and pass the same one to every
later write. `record` stores it in the run's `sessions` with the tokens the
session's transcript and its sub-agent files billed, per model and billing
class (input, five-minute and one-hour cache writes, cache reads, output). A
session with no Claude Code transcript stores tokens `unknown` and says so on
stderr; the record still lands. Recording the same session again replaces its
count with the newer, larger one, so a session that records twice is counted
once; a later read that finds no transcript keeps the stored count. A build session and its wrap-up session can be different sessions on the
same run; each gets its own entry.

`grep -l '<session id>' tasks/runs/*.json` finds the run a session recorded,
or nothing for a session that never reached a ledger write.

## The callers

| Caller | When it runs | What it writes |
|---|---|---|
| `/build` § Phase 6 | a build run, once every slice has closed | the build's own facts: `--slice` repeats, `--model`, `--spec`, `--session` |
| `/wrap-up-session` § *The Pull Request* | every session that reaches Ship, once the branch is pushed — the one step all fourteen lanes run | the same run again, adding `--pr` and `--session`; the only record a lane that never ran `/build` gets |
| `/receive-review` | a reviewer asks for changes on an open PR | the parent `changes_requested`, then a rework run with `--parent` |
| the merge or the close | whoever merges or closes the PR | `decide --result merged` or `--result closed`: the human result |

The two recording callers write the **same** run through the same idempotent
`record`. The run id follows from the branch and the base (§ *The base*), so the
second call rewrites the file instead of adding a run — recording is additive,
not cumulative.

## The base — stated here, once, and used verbatim by both recording callers

```bash
--base "$(git merge-base <base-branch> HEAD)"
```

`<base-branch>` is the first of `origin/main`, `origin/master`, `origin/develop`
that resolves, else the same three names locally, else `origin/HEAD` — the
`<base-branch>` `/wrap-up-session` § *No-change exit* resolves. The result is the
commit the branch forked from, so it is stable for the whole run: `/build` §
Phase 6 and `/wrap-up-session` both pass this exact
expression, and neither derives the base any other way.

**The build's Pre-Flight base SHA is not this base.** `/build` records
`git rev-parse HEAD` at Pre-Flight as the before-picture for the affected-test
command; on a branch that already carried commits that SHA is a later commit
than the fork point, so using it here would mint a second run id for the same
work and double `runs`, `prs` and every attempt count. The run's base is the
fork point, above, at both call sites.

## `/build` Phase 6 — the build run

Once every slice has closed, record the run against the base from § *The base*:

```bash
python3 <this skill>/../build/scripts/run_ledger.py record --branch "$(git branch --show-current)" \
  --base "$(git merge-base <base-branch> HEAD)" --spec specs/<feature>.md [--pr <n>] \
  --model planner=<model> --model builder=<model> --model reviewer=<model> \
  --slice "<n> attempts=<k> <Outcome line>" ... --session <id> [--parent <run-id>]
```

- `--slice` repeats once per slice: its number, the dispatches it took
  (`attempts`, the first counts as 1), then its `> Outcome:` line without the
  `> Outcome: ` prefix. A label that does not follow from its results is refused.
  A run with no slices is valid and counted — `--slice` is optional, `slices` is
  simply empty (§ *`/wrap-up-session`*).
- **Counting `attempts`.** `/build` writes one `> Dispatched:` line each time a
  slice starts and each time Step 3 dispatches a repair, and `attempts` counts
  those lines. A `> Candidates: <N>` slice starts once but runs N Builders, so it
  reports `attempts=<N>` (`candidates.md`).
- `--model` names the model each tier actually ran on.
- `--session` is § *The session*. The tokens are counted when Phase 6 runs;
  wrap-up's later call in the same session replaces the count with the larger
  one.
- The run id defaults to `<branch slug>-<base sha, 12 chars>`, so running the
  same `record` again rewrites the same file and changes no count. Phase 6 has
  no `--pr` to pass: `/wrap-up-session` re-runs the same call
  with it once the pull request exists.
- On a `routine/fix/` branch that retries an earlier fix, pass
  `--parent <run-id>` of the earlier run (`run_ledger.py last --branch <its branch>`).

## `/wrap-up-session` — every run, build or not

`/build` § Phase 6 is reached by six of the fourteen lanes. `fix` — the most
frequently selected consumer lane — is `/debug` → `/quality-gate` →
`/wrap-up-session` with no build anywhere, and the producer routines never build
either. So `/wrap-up-session` records the run too, after the
pull request exists, with the same `record`:

```bash
python3 <this skill>/../build/scripts/run_ledger.py record --branch "$(git branch --show-current)" \
  --base "$(git merge-base <base-branch> HEAD)" --session <id> [--pr <n>] [--spec <path>]
```

- **No `--slice`.** A run with an empty `slices` list is valid and counted; a
  fix has no slices. The slices belong to the build that produced them, and
  repeating `--slice` here would overwrite them.
- Every option left out keeps the value the earlier call stored, which is what
  makes this call additive: Phase 6's slices, models and session entry survive
  it, and wrap-up contributes the `--pr` the build could not know and its own
  session's tokens.
- `--pr <n>` once the pull request exists. A pushed branch whose `pr:` failed
  still records, without it.
- Pass `--spec` only when the session has a spec and no earlier record carries
  it.

## `/receive-review` — a rework run

A human or external reviewer asking for changes on an open PR starts a rework
run whose parent is the branch's latest run. `/receive-review` decides the
parent `changes_requested` and records the rework with `--parent`; see its
§ *Record the rework run*.

## Candidates

A slice built by several candidates (`<this skill>/../build/references/candidates.md`)
is recorded by `candidates.py rank` itself, into the same run record (the run
id from `--branch` and `--base`, as `record` derives it): a `candidates`
field, `{"<slice>": [ … ]}`, one entry per candidate with `candidate`, `rank`,
`selected`, `eligible`, the three outcomes and `label`, `checks_passed`,
`diff_lines`, `outside_surface` and `reason`. `record` has no option for it
and keeps it; `stats` does not read it. The write takes the same per-run
lock as `record` and `decide` and refuses a malformed stored record; a
`candidates` field that is not an object is malformed. The schema stays `run-ledger/1`.

## The merge or close — the human result

Whoever merges or closes the PR — the owner, or the job that performs the
merge, next to its `task-registry closes` call — records the decision on the
branch's latest run. Automating this step is #457 and is not part of the
recording change above; until it lands, a run reaches its totals only when this
`decide` runs (§ *A record is not a rate*):

```bash
run="$(python3 <this skill>/../build/scripts/run_ledger.py last --branch <branch>)"
python3 <this skill>/../build/scripts/run_ledger.py decide --run-id "$run" --result merged   # or --result closed
```

`merged` and `closed` are final: `decide` refuses to change them, since
a final human decision is never overwritten — and `record` has no option
that sets a human result at all, so a later run cannot either. Deciding the same
result twice is a no-op.

Both writers hold the same per-run OS lock across read, validation and atomic
replacement: `flock` on Unix, a one-byte `msvcrt` lock on Windows. A writer
waits at most 10 seconds, then refuses with the lock path. The OS releases
locks when a process exits, so a crashed writer leaves no stale ownership;
the ignored `.lock` files stay in place so waiters keep using the same file.

## A record is not a rate

Recording makes the run exist; it does not make a total known. With one record
and **no** `decide`, `stats` prints:

```
run-ledger: runs=1 prs=1 merged=0 closed=0 open=1
run-ledger: first_pass_rate=unknown — no decided PRs
run-ledger: attempts_per_merged_pr=unknown — no merged PRs
```

After `decide --result merged` the same ledger prints
`first_pass_rate=1/1 (100%)` and `attempts_per_merged_pr=1.00`. So the first line
counts the run and shows the PR as `open` while every rate stays `unknown` until
the merge-time `decide` exists (#457). Recording the run is what makes that
number possible later; it never invents one now.

## Reading the ledger

```bash
python3 <this skill>/../build/scripts/run_ledger.py stats
```

A PR is a chain of runs linked by `parent_run_id`. First pass is a PR merged
in one run with no `changes_requested`, over the merged plus closed PRs; an
attempt is a run in the chain. A rate or per-PR value with nothing to divide
by prints `unknown`, never 0%.

Tokens per merged PR sum each session of the PR's runs once, per billing
class. Cost per merged PR prices those tokens with
`<this skill>/../eval/scripts/token_cost.py`, list prices as of the date it
prints, so it is an estimate. It is `unknown` when any run of a merged PR has
no session or a session with unknown tokens, and when a model has no price
(fast mode, a model newer than the table), naming the model. A session that
recorded runs on two PRs counts in both, and the turns a session takes after
its last ledger write are not counted.

Malformed stored decisions, histories or telemetry refuse with the record's
path. `last` keeps exit 1 for both absence and errors; only its exact diagnostic
`last: no run on branch <branch> in <ledger>` means absence. Callers stop and
report every other failure rather than skipping the ledger step.
