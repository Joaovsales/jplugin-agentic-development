# Closure actions

> Performed by `/wrap-up-session` when `closure.py step` names the action.
> Design rationale: `specs/quality-receipt-closure.md`. Each section reports the
> observation `closure.py`'s module docstring defines.

## Action map

Each action `closure.py step` can name, the section that performs it, and the
observation it reports back. Sections of `/wrap-up-session` are cited by name;
the rest are below.

| Action | Performed by | Reports |
|--------|---------------|---------|
| `check-receipt` | `/wrap-up-session` § *Quality receipt*, `receipt.py check` | `receipt: valid` \| `receipt: record-only` (confirmed against the PR base) \| `receipt: hold` (on `stale verdict HOLD`) \| `receipt: stop` (on `stale verdict STOP`) \| `receipt: stale`, `scope: delta\|full` |
| `quality-gate` | `/wrap-up-session` § *Quality receipt*, the `/quality-gate` re-entry | `gate: GO\|HOLD-approved\|HOLD\|STOP\|none` |
| `approve-hold` | `/wrap-up-session` § *Quality receipt*, *Approving a HOLD* | `approve: approved\|declined` |
| `run-suite` | `/wrap-up-session` § *Full suite*, `cached-suite.sh` | `suite: green\|red\|blocked` |
| `commit-push` | `/wrap-up-session` § *Commit and push* | `push: ok` \| `push: non-ff` \| `push: denied` |
| `pr-sync` | `/wrap-up-session` § *The Pull Request* | `pr: <n>` \| `pr: failed` |
| `mergeability` | § *Mergeability* | `mergeable: clean\|conflicting\|unknown` |
| `merge-base` | § *Conflict repair* | `merge: resolved\|unresolved` |
| `watch-ci` | § *CI watch and repair* | `ci: pass\|none\|fail\|timeout` \| `mergeable: conflicting`, `base: <name>` \| `mergeable: unknown` |
| `debug-ci` | § *CI watch and repair* | `debug: fixed\|not-fixed` |
| `verify-deploy` | § *Deployment verification* | `deploy: pass\|n/a\|fail` |
| `record-closure` | § *Recording the closure* | `record: recorded\|record-failed` |
| `mark-draft` | § *Marking a partial PR draft* | `partial: drafted\|draft-failed\|no-pr` |

A `terminal` line ends the run: the engine records it, and the next
`/wrap-up-session` on the branch starts a fresh run, while a run interrupted before its
terminal line resumes where it stopped.

## Resolving a STOP

Print both remedies when the closure loop stops on a STOP receipt.

1. Fix the finding and re-run `/quality-gate`.
2. Reclassify the failing check as pre-existing when the affected tests
   reproduce the same failure at the merge base. Include the base commit,
   command and result in the next receipt (see `/quality-gate` § *Phase 4 — Tests*).
   Where the project has an expected-failure procedure, use it to handle the
   verified failure and re-run `/quality-gate` with a green reviewed-tree test run.

Resume wrap-up with a GO or approved HOLD receipt.

## Record-only closure

For `receipt: stale record-only`, resolve the target before reporting the
observation. Run `gh_pr.py view <head-branch> --open --json number,baseRef`
using the wrap-up script. Use `origin/<baseRef>` for an open PR. Exit 1 uses the
base selected for the new PR. Any other failure or a missing base leaves the
target merge-base unknown. Use the freshly fetched target to compute
`git merge-base <target> HEAD`.

Report `{"receipt":"record-only","base":"<SHA printed by receipt.py check>","target_base":"<computed SHA>","pr":<open PR number>}`.
Omit `target_base` if it is unknown and `pr` if no open PR was found. The closure
loop stops on missing or unequal SHAs and marks a known open PR as draft.
Matching SHAs advance to the full suite. The PR body carries
`Quality receipt: no reviewable changes (tasks only)` for this path.

## Handovers

When the branch's `## Plan:` block carries `> Handover:` blockquotes, the PR
body gains a `## Handovers` section: one `### Slice n/N — <name>` heading per
slice, followed by that slice's whole blockquote verbatim — the `> Handover:`,
`> Do not re-derive:`, `> Outcome:`, `> Surface:` and `> Open:` lines `/build`
§ Slice Close defines, then any `> [AMBIGUITY]` lines below them, so a reviewer sees each pick
made inside the slice. Write this section
before the linkage check below runs on the body — the check has to read the
body as it will actually ship. With no tracker to host a PR, the same
section lands in the commit message instead.

## Stacked PRs

A sliced build can ship as a stack of PRs, one per slice or per run of
adjacent slices, each based on the one below and merged bottom-up, instead of
one PR. Weigh it before § *Commit and push*'s first push, because building a
stack rewrites the branch; no size or count decides it. A stack fits when the
slices are separable components with a real merge order (a schema, then the
service on it, then its UI) and one diff would be hard to review. It does not
fit when the slices only make sense together, or the whole diff reads fine as
one. Say in the report which you chose and why.

Use GitHub's native stacked PRs rather than hand-built branches
(<https://docs.github.com/en/pull-requests/reference/stacked-pull-requests>):
GitHub rebases the stack when its bottom PR merges, with any merge method, so
nothing here restacks by hand. Commits made after the last slice closed, the
gate's and review debt's fixes among them, sit above every slice: fold each
into the slice whose files it changes (`git commit --fixup=<slice commit>`,
then `GIT_SEQUENCE_EDITOR=: git rebase -i --autosquash <base>`) before
cutting, so a lower PR never ships code the gate already flagged, or open one
PR when they do not split cleanly. With the `gh stack` extension (`gh
extension install github/gh-stack`), cut one branch at each group's last
commit, keep the build branch as the top, adopt them with `gh stack init
--base <base> <bottom> … <build branch>`, and open the linked PRs with `gh
stack submit --auto` (no editor; add `--open` only when § *Draft and linkage*
would open them ready), titles and bodies set afterwards. Without it, push the
branches and open each PR as `/wrap-up-session` § *The Pull Request* does,
with `--base <branch below>`, then link them as a stack on GitHub.

Each PR's body carries only its own slices' `## Handovers` and closing lines,
its `landed` ranges naming the folded commits, and passes `pr_linkage.py
check` (§ *PR re-sync*), written with `gh_pr.py edit`. The quality receipt and
the run record cover the whole build, so they belong on the top PR; each lower
PR's body says `Wrap-up: skipped — reviewed with its stack in #<top>`.

## Review debt

A valid receipt can still carry findings nobody fixed: SHOULD-FIX under the
HOLD bar, every finding from gate round 3 on, and those of an approved HOLD.
The receipt lives under the git common dir and dies with the clone, so once
`receipt.py check` reads valid, before § *Full suite*, record them
(rationale: `specs/review-debt.md`):

```bash
python3 <this skill>/scripts/review_debt.py --context '<branch> @ <short-sha>'
```

It upserts one task through `/task-registry` per MUST-FIX and SHOULD-FIX, its
id derived from the finding's file and title so a re-run updates instead of
duplicating, and lists NITPICKs without recording them. It never passes
`--approve`: the project's write policy decides whether a task becomes an issue
or a local row pending publication, and a project with no tracker keeps it in
the local store. Unattended runs record the same way.

Its stdout is the PR body's `## Review debt` section, one line per finding with
the task's reference; paste it verbatim, and leave the section out when stdout
is empty. Its stderr `review-debt:` line is the report's `Review debt:` line.
Exit 1 (an upsert failed) is reported there and never blocks the push.

## Issue linkage

A plan block links one feature issue. Run
`python3 <this skill>/../slice/scripts/slice.py link --plan tasks/plans/<feature>.md --spec <spec>`
and act on it: `issue <ref>` or `linked <id> <ref>` names the feature issue, and the
body carries one `Closes <ref>` for the feature issue (the `<ref>` the line prints, `#N` or `owner/repo#N`, copied verbatim) only when `done: yes`; `unlinked <id>` (a local task has no keyword) writes none. A PR
that lands some of the slices writes `Refs <ref>` instead (`done: no`), so a
partial PR never closes the feature. A `legacy` block keeps the per-row path
below, each slice header row carrying its own task id and link.

When a PR resolves several issues, the body repeats the keyword per issue —
`Closes #A, closes #B` — rather than trailing the rest after a single keyword.
GitHub binds a closing keyword to the one reference that immediately follows
it: `Closes #A, #B` links only the first reference and leaves the rest as
plain mentions, so they stay open after merge with nothing reporting it. The
linkage check in § *PR re-sync* catches the failing form before
the body is written.

## PR re-sync

Creating a PR writes the description once, from the branch as it stood at
that moment. Every later commit can falsify it — a follow-up session, a review fix, a
resolved deferral — and nothing re-reads it. The body is what reviewers act on, so
a stale one is not cosmetic: a PR whose notes still list a defect as "deferred" is
asking for review of work that no longer exists.

Both paths below run the **linkage check** on the body they are about to trust.
It prints every reference that no closing keyword reaches, one per line, and
exits 3; exit 0 prints nothing. Any other exit — 2 is a usage error, 1 a crash
— is the script failing, not a clean body. A listed reference is a claim to
rewrite: repeat the keyword before it, and report `linkage repaired` on the
`PR:` line of `/wrap-up-session` § *Report*.

**No PR for this branch** → `/wrap-up-session` § *The Pull Request* owns
creation; the check it runs on the draft body is:

```bash
python3 <this skill>/../wrap-up-session/scripts/pr_linkage.py check --body-file <draft>
```

**A PR already exists** → reconcile the body against the branch before reporting done:

1. Read it: `gh_pr.py view <n> --json body -q .body`, and run the check on what
   comes back **whether or not anything else looks stale** — an open PR whose
   only defect is a keyword that reaches one reference is exactly the case
   this catches, and it would otherwise take the "already accurate" path:
   `python3 <this skill>/../wrap-up-session/scripts/gh_pr.py view <n> --json body -q .body | python3 <this skill>/../wrap-up-session/scripts/pr_linkage.py check`.
   Then list every factual claim —
   counts (files changed, tests, assertions) and every item marked deferred,
   known-gap, unresolved, or not-yet-done.
2. Check each against the branch now. `git log <sha-when-body-was-written>..HEAD`
   names what landed since; anything a later commit resolved is now false.
3. Rewrite every claim that no longer holds.

**Correct, do not erase.** When a later commit resolved something the body called
deferred, say so and name the commit — do not silently delete the bullet. A
reviewer who read the earlier version needs to see what changed, and a description
edited to look as though the gap never existed hides the decision that mattered.
Same rule as a commit that fixes an earlier commit: the history stays visible.

This runs on **every** push to a branch with an open PR, including a
`/wrap-up-session` run that adds a single commit. Report the outcome on the `PR:`
line of the Done report — a sync step with no visible result is one that silently
stops happening.

## Push failures

| Failure | Action |
|---------|--------|
| Network error | Retry up to 4 times with backoff (2s, 4s, 8s, 16s) |
| Non-fast-forward | Report `push: non-ff` to the closure loop, which merges (never rebases) the remote branch — see § *Conflict repair* |
| Permission denied | Report to user — do not retry |
| Branch protection | Report to user — do not retry |

## Mergeability

The `mergeability` action, run once the PR exists: `gh_pr.py mergeable <n>`.
It prints `mergeable: clean`, or `mergeable: conflicting with <base>` (exit 1),
which the engine routes to § *Conflict repair* below. A `null` mergeable is
re-read up to 3 times inside the script before it gives up and prints
`mergeable: unknown` — GitHub has not finished computing it, not a real
conflict. A branch that is merely behind its base is not a trigger
(Decision 9): REST's `mergeable` still reads true, and CI watch proceeds.

## CI watch and repair

The `watch-ci` action: `gh_pr.py checks <n> --watch --required`, waited on once
as `<this skill>/../../references/waiting.md` says (a background task with
`run_in_background` on Claude Code, like `/wrap-up-session` § *Full suite*). When the base
branch declares no required checks, the script says so and watches all of them,
the same as `gh_pr.py checks <n> --watch`. Budget 30 minutes (the script's own
watch budget); past it, report `ci: timeout`.

The push just landed, so checks may not be registered yet. Give the push a
2-minute registration window before deciding there are none: report `ci:
none` only when that window saw no checks running **and** no
`.github/workflows/*` file triggers on `pull_request`. Otherwise, no checks
within the window is a `ci: timeout`, not a `ci: none` — a workflow that
exists but is slow to start is still expected to run.

All checks green (or none, per the rule above) reports `ci: pass`. A failing
required check reports `ci: fail` with the failing check names.

The base can move while CI runs. Before reporting any result other than `ci:
fail` (a failure re-reads mergeability on its way back through `commit-push`),
re-read `gh_pr.py mergeable <n>` and report what § *Mergeability* would: on
`mergeable: clean`, the CI result; on `mergeable: conflicting with <base>`,
`mergeable: conflicting`, `base: <base>`, which the engine routes to § *Conflict
repair* within the same 1-round bound as a conflict seen before CI; on
`mergeable: unknown`, `mergeable: unknown`, which ends the run as it does there.

The `debug-ci` action runs on `ci: fail` with rounds left (2 total): fetch
the failing run's log with `gh run view <run-id> --log-failed`. If
`wrap-up-check` reports a missing run record and publication is still blocked,
report the publication error with `debug: not-fixed`. Otherwise hand the
failure to `/debug`. The fix re-enters `/wrap-up-session` § *Quality receipt* (`check-receipt`) and
`/wrap-up-session` § *Full suite* (`run-suite`) before the next push — the same gates every other commit passes, so a repair
commit is never smuggled past the receipt or the suite. Report `debug: fixed`
once the fix is committed — the engine then routes it through
`check-receipt`, `run-suite` and `commit-push`, so this action never pushes
itself — or `debug: not-fixed` when the round is
spent without a passing push.


## Conflict repair

The `merge-base` action, entered from a `push: non-ff` or a `mergeable:
conflicting` observation (from `mergeability` or `watch-ci`), for at most 1 round: `git merge origin/<base>` (a
conflicting mergeability) or `git merge origin/<branch>` (a non-fast-forward
push) — **never `rebase`, never `--force` or `--force-with-lease`**. This
repository does not rewrite history that may already be on someone else's
machine (Constraint *No history rewrite*).

Resolve every conflict and commit the merge; report `merge: resolved`, which
re-enters `/wrap-up-session` § *Quality receipt* so the merged tree gets checked before
the next push. A
conflict that cannot be resolved in this round is aborted —
`git merge --abort` — and reported as `merge: unresolved`, which ends the run
(stopped while no PR exists, partial with the PR drafted after) rather than
leaving a half-resolved merge in the tree.

## Deployment verification

The `verify-deploy` action, entered once `watch-ci` reports `ci: pass` or a
registration-checked `ci: none`.

**A `## Deployment Targets` row applies to the pushed branch** — the section
below the `AGENTS.md` end marker (or, until `/sync` moves it, still in
`.claude/project.md`, which `/verify-deployment` reads second with a one-line
notice, Claude Code only), matched by `^## Deployment Targets[[:space:]]*$`:
run `/verify-deployment`, which loads each target's runbook from
`.claude/deployments/`, waits for the build, fetches logs on failure and loops
a delegated fix cycle up to 3 iterations, and record its evidence.

That skill may push its own fix commit, so compare the head it leaves
against the head this loop pushed: `git rev-parse HEAD` differing from the
pushed head is `head-moved: true`, matching it is `head-moved: false`.
Report `deploy: pass` or `deploy: fail` with that flag.

**Accepted exception.** `head-moved: true` re-enters
`/wrap-up-session` § *Quality receipt* (`check-receipt`) at most once — `closure.py` counts it in
`deploy_reentries`. For the length of one deployment fix the remote holds a
tree no receipt covers, and the very next action gates it, so the gap never
outlives that single re-entry. A second `head-moved: true` after the
re-entry is spent ends the run `partial` (`mark-draft`).

**No target applies, or `--skip-deploy` was passed**: report `deploy: n/a`
with a one-line reason — `--skip-deploy`, no `## Deployment Targets`
section, or no row matching the pushed branch — recorded in the Done report
as `Deployments: not applicable — <reason>`. With no section, also check the
project root for any file a runbook in `.claude/deployments/*.md` lists under
`detect_files`; when one exists, nudge the user to type `/setup-deployment`.

## Recording the closure

The `record-closure` action is entered once `deploy` reports `pass` (with
`head-moved: false`) or `n/a`. If publishing a required run record failed
and remains unresolved, report `record: record-failed`. When resuming after
an interruption, verify the PR head contains the expected run JSON in its diff
before reporting closure. Then re-sync the PR body's `## Closure` section
(`/wrap-up-session` § *The Pull Request*) with every outcome the loop now knows — the CI
result, conflict-repair rounds, the deployment result or its
not-applicable reason, and the `Quality receipt:` line from `/wrap-up-session` § *Quality receipt*,
unchanged:

```bash
python3 <this skill>/../wrap-up-session/scripts/gh_pr.py edit <n> --body-file <redrafted body>
```

Report `record: recorded` on success, `record: record-failed` when `gh`
refuses. `tasks/history.md` and the task files (`/wrap-up-session` § *Task register*) record only facts
known before the push (Decision 7) — CI, conflict and deployment outcomes
are never written there; they live only in the PR body's `## Closure`
section and the report's `Closure:` line.

## Marking a partial PR draft

The `mark-draft` action, entered on every non-`complete` end once a PR is
open (`pr_open: true`). Use the action's `pr` value when present. If resuming a
record-only closure in `partial`, use the saved `pr` from the closure state.

```bash
python3 <this skill>/../wrap-up-session/scripts/gh_pr.py ready <n> --undo
```

Report `partial: drafted` on success, `partial: draft-failed` when `gh`
refuses, or `partial: no-pr` when no PR exists to draft. A partial run
never leaves a ready PR behind.

## Local worktree merge

`/wrap-up-session` § *Worktree integration*, when the repo merges locally (no remote, or the
user asked for a direct merge):

1. Verify clean: `git status --porcelain` empty
2. Switch to the parent worktree, `git pull --ff-only`
3. `git merge --no-ff <branch>`
4. Run the **full** suite on the merged result, through
   `<this skill>/../build/scripts/cached-suite.sh -- <full-suite command>` — this is
   the first time these two lines of history have coexisted, so a green run on
   either side proves nothing about the merge; the merged tree is new, so the
   cache runs it for real
5. Green → `git worktree remove <path>` and delete the branch
6. Red → keep both, report the failures, change nothing else

**Conflicts.** Expect them in `tasks/*.md` — the append-only registers are
touched by nearly every session and are a bigger conflict source than source
code. A `.gitattributes` with `merge=union` on those files removes the mechanical
conflict but not the semantic one: two sessions that each allocate the next
`BUG-NNN` produce duplicate IDs with no marker to catch it. After merging, scan
the register for repeated IDs before trusting it.

## Docs-only skip

A project opts in with one line below the `AGENTS.md` end marker, such as
`Docs only: docs/** *.md !docs/examples/**`: space-separated globs, where a leading !
marks an exception such as the paths a test reads. `batch.py mode wrap-up --base
<base-branch>` prints `docs-only` when every path changed since the merge
base, committed or not, matches an include glob and no exception. The line
is read from the merge base's own `AGENTS.md`, so a branch cannot widen it
for itself, and a branch that edits it runs the suite. Only active text counts:
a line inside a code fence, an HTML comment or the managed block is not a
declaration. The scope is the union of what is committed, staged, unstaged and
untracked, read from the repository root, so a change committed and then
reverted on disk still counts and a run from a subdirectory sees the same paths.
The skip never asks `cached-suite.sh` for a slot and writes no green record. A
rename counts at both paths. Mixed scope prints the usual `full` or `affected`,
and so does a scope it cannot verify (a base that does not resolve, a glob it
cannot read), after a `docs-only not checked:` line on stderr.

## Isolated-area route

A project holding several independent apps opts in with two lines below the
`AGENTS.md` end marker:

```
Docs only: docs/** tasks/**
Isolated areas: apps/web/** apps/api/**
```

`Isolated areas:` takes space-separated globs, one area each. `apps/**` is ONE
area, not one per app, so a change to `apps/web` and a change to `apps/api` both
land in it; name the apps separately to keep them apart. A glob with no literal
top-level directory (`**`, `*/web`) scopes nothing and is refused, and so is a
leading exclamation mark.

`batch.py mode wrap-up --base <base-branch>` prints `affected` for a solo
session when every path changed since the merge base, committed or not, sits
inside ONE of those areas, and every other changed path is a doc the merge
base's own `Docs only:` globs accept. That is why the example carries `tasks/**`
on the `Docs only:` line: `/wrap-up-session` writes `tasks/` records on every
run, and without it those records would send the route to `full`. A `tasks/`
record rides along only where that line covers it.

Only the *active* text of the project's own block counts, and both declarations
are read from the merge base and compared with the working tree. A declaration
inside a code fence, an HTML comment or the managed block is documentation, not
an opt-in. Exactly one active `Isolated areas:` line and one active `Affected
tests:` line are required, and the route drops to the full suite when a branch
edits either one, inserts a second, or changes a path the command names exactly
(`bash apps/web/affected.sh`, with or without a leading `./`). A directory
argument names no file, so `npm --prefix apps/web test` keeps the affected
route. A script the command reaches only through another script, or through a
`cd` (`cd apps/web && bash affected.sh`), is beyond that check, so the rule is
"the declarations and the command line may not change", not "the branch cannot
weaken its evidence".

The declaration selects the route only. `/wrap-up-session` § *Full suite* then
runs the project's `Affected tests: <command with {base}>` command and any
declared `Lint:` and `Typecheck:` commands through `cached-suite.sh`, and its
`## Closure` section states that the full suite was skipped, which declaration
chose the route and what ran. A run that selects no test file reports nothing
green: it falls back to the full suite, because a selector that matched nothing
has proved nothing. A solo session's `affected` route is not the worker
handover: with no `JPLUGIN_BATCH_ID` there is no draft PR and no coordinator,
and the push is the usual `git push -u origin <branch>`.

Everything else prints `full`, after a `batch: full selected:` line on stderr
naming the reason: a path outside the areas, a change spanning two, a path
matching two area globs, a declaration carrying no glob or appearing twice, a
glob with no literal top-level directory, an edited declaration or command line,
a change to a path the command names exactly, a project with no `Affected
tests:` command or an empty one, nothing changed since the base. A scope the route
cannot read — a glob it cannot interpret or a diff it cannot walk — falls back
the same way after a `batch: isolated areas not checked:` line instead. A
project that declares no `Isolated areas:` line prints neither line and behaves
as it did before; a scope the docs-only rule cannot read is reported once, by
its own `docs-only not checked:` line, and the isolated route is not asked.

The build baseline is unchanged: `mode baseline` takes no `--base` and runs the
full suite, because the baseline runs before the session has changed anything
and this declaration places a diff. A build session therefore still pays one
full suite there; § *Full suite* pre-push is the run the declaration spares.
