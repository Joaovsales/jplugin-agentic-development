# Run ledger — who records what

Every run that ships, build or not, leaves one record,
`tasks/runs/<run-id>.json`, written only through
`<this skill>/../build/scripts/run_ledger.py` (contract: `specs/run-ledger.md`).
`/wrap-up-session` commits the record it writes in its own commit and pushes it, so the record merges with the PR. No record holds
a total, and none holds a token count or a dollar figure: the repository may be
public (`specs/run-ledger-private-usage.md`). `run_ledger.py stats` derives
first-pass rate and attempts per merged PR from the files each time it runs,
and cost and tokens per merged PR by joining them with the session recap's
private data repository (§ *Reading the ledger*).

## The session

Both recording callers pass `--session <id>`, the id of the session that runs
the call, as the session recap keys it:
`${CLAUDE_CODE_REMOTE_SESSION_ID:-$CLAUDE_CODE_SESSION_ID}` on Claude Code. A
cloud or project session's remote id is the `cse_…` id the recap's project
reader stores; a local session has none, and its transcript id is the one the
local reader stores. On Codex it is `$CODEX_THREAD_ID`, the id the session's
rollout is named by, which the local reader stores for a Codex root. On Pi pass
`$PI_SESSION_ID`, the header id of the session file the local reader stores
when it reads `~/.pi/agent/sessions`. Where the harness exposes no id, mint one at
the first ledger write of the session
(`python3 -c 'import uuid; print(uuid.uuid4())'`) and pass the same one to every
later write. `record` stores only the id in the run's `sessions`, once however
often the session records; what the session cost lives in the recap's data
repository, never in the record, and `load_record` refuses a record that carries
`tokens` or `cost_usd`. A build session and its wrap-up session can be
different sessions on the same run; each gets its own entry.

`grep -l '<session id>' tasks/runs/*.json` finds the run a session recorded,
or nothing for a session that never reached a ledger write.

## The callers

| Caller | When it runs | What it writes |
|---|---|---|
| `/build` § Phase 6 | a build run, once every slice has closed | the build's own facts: `--slice` repeats, `--model`, `--spec`, `--session` |
| `/wrap-up-session` § *The Pull Request* | every session that reaches Ship, once the branch is pushed — the one step all fourteen lanes run | the same run again, adding `--pr` and `--session`; the only record a lane that never ran `/build` gets |
| `/receive-review` | a reviewer asks for changes on an open PR | the parent `changes_requested`, then a rework run with `--parent` |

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
- `--session` is § *The session*.
- The run id defaults to `<branch slug>-<base sha, 12 chars>`, so running the
  same `record` again rewrites the same file and changes no count. Phase 6 has
  no `--pr` to pass: `/wrap-up-session` re-runs the same call
  with it once the pull request exists.
- On a run that retries an earlier fix of the same issue, pass
  `--parent <run-id>` of the earlier run (`run_ledger.py last --branch <its branch>`).

## `/wrap-up-session` — every run, build or not

`/build` § Phase 6 is reached by six of the fourteen lanes. `fix` — the most
frequently selected consumer lane — is `/debug` → `/quality-gate` →
`/wrap-up-session` with no build anywhere, and the producer routines never build
either. So `/wrap-up-session` records the run too, after the
pull request exists, with the same `record`:

```bash
python3 <this skill>/../build/scripts/run_ledger.py record --branch "$(git branch --show-current)" \
  --base "$(git merge-base <base-branch> HEAD)" --session <id> --lane-from tasks/lanes/<branch-slug>.md \
  [--pr <n>] [--spec <path>]
```

- **No `--slice`.** A run with an empty `slices` list is valid and counted; a
  fix has no slices. The slices belong to the build that produced them, and
  repeating `--slice` here would overwrite them.
- Every option left out keeps the value the earlier call stored, which is what
  makes this call additive: Phase 6's slices, models and session entry survive
  it, and wrap-up contributes the `--pr` the build could not know and its own
  session's id.
- `--pr <n>` once the pull request exists. A pushed branch whose `pr:` failed
  still records, without it.
- `--lane-from tasks/lanes/<branch-slug>.md` stores `lane`, the lane of the newest
  `<!-- go lane=… -->` key line `/go` added on this branch (`/go` § *2. Record*):
  the working tree is diffed against `--base`, so a block not yet committed
  counts and blocks merged branches left behind do not. With none added — a
  build session started from a build prompt, a routine — the stored lane stays,
  or the record has none.
- Pass `--spec` only when the session has a spec and no earlier record carries
  it.

### Committing the run record

After `record: recorded <run-id>`, set `record_path=tasks/runs/<run-id>.json`.
Check `git status --porcelain --untracked-files=all --ignored -- "$record_path"`.
For a new or changed JSON, run `git add -- "$record_path"` and
`git commit --only -m 'chore(tasks): record the run' -- "$record_path"`.
If status is `!!`, report the rule from `git check-ignore -v -- "$record_path"`
and leave the file local. The project decides whether to track it.
Push after a successful write and any needed commit. Push on retry even when
the JSON is unchanged and its commit may still be local. On any failure report the error,
then report the PR number if one exists. Wrap-up checks publication at
`record-closure`.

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

## The merge or close — read from GitHub

Nobody records the merge. `stats --github` asks GitHub, through `gh`, for the
state of every PR whose runs carry no final result: a merged PR counts as
`merged`, one closed without merging as `closed`, and an open one stays
`open`. A PR it cannot read stops `stats` with the PR number and gh's reason,
because counting it open would hide the failure. Without `--github`, `stats`
reads only the records and makes no network call.

`decide --result merged` or `--result closed` still records a result by hand,
and a recorded result wins over GitHub's. `merged` and `closed` are final:
`decide` refuses to change them, since
a final human decision is never overwritten, and `record` has no option that
sets a human result. Deciding the same result twice is a no-op.

Both writers hold the same per-run OS lock across read, validation and atomic
replacement: `flock` on Unix, a one-byte `msvcrt` lock on Windows. A writer
waits at most 10 seconds, then refuses with the lock path. The OS releases
locks when a process exits, so a crashed writer leaves no stale ownership;
the ignored `.lock` files stay in place so waiters keep using the same file.

## A record is not a rate

Recording makes the run exist; it does not make a total known. With one record,
**no** `decide` and no `--github`, `stats` prints:

```
run-ledger: runs=1 prs=1 merged=0 closed=0 open=1
run-ledger: first_pass_rate=unknown — no decided PRs
run-ledger: attempts_per_merged_pr=unknown — no merged PRs
```

Once the PR merges, `stats --github` (or a `decide --result merged`) prints
`first_pass_rate=1/1 (100%)` and `attempts_per_merged_pr=1.00` for the same
ledger. Recording the run is what makes that number possible later; it never
invents one now.

## Reading the ledger

```bash
python3 <this skill>/../build/scripts/run_ledger.py stats --github --usage <data repository>
```

A PR is a chain of runs linked by `parent_run_id`. First pass is a PR merged
in one run with no `changes_requested`, over the merged plus closed PRs; an
attempt is a run in the chain. A rate or per-PR value with nothing to divide
by prints `unknown`, never 0%.

Cost and tokens per merged PR come from `--usage`: the session recap's data
repository (every `*.jsonl` below it, `specs/session-recap.md` § Snapshots) or
one `.jsonl` file of lines in its shape, repeatable. A session's usage is its
line with the greatest cumulative `cost_usd`; `cse_X` and `session_X` are one
session. Each merged PR sums its runs' distinct sessions, in the recap's four
token classes, and the cost line counts the sessions whose cost is an
`estimate` rather than a `list` price. A merged PR with a run that has no
session, or a session with no line or no price, drops out of both averages,
which then say how many merged PRs they cover (`over 8 of 20 merged PRs`). Both
are `unknown` when no merged PR has known usage, and without `--usage` they say
`no usage store`. A session that recorded runs on two PRs counts in both. A
malformed line or a missing path refuses, naming it.

Malformed stored decisions, histories or telemetry refuse with the record's
path. `last` keeps exit 1 for both absence and errors; only its exact diagnostic
`last: no run on branch <branch> in <ledger>` means absence. Callers stop and
report every other failure rather than skipping the ledger step.
