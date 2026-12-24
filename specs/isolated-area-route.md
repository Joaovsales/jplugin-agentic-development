---
implementation_paths:
  - .agents/skills/wrap-up-session/scripts/batch.py
  - .agents/skills/wrap-up-session/scripts/pr_wrapup_check.py
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/wrap-up-session/references/closure-actions.md
  - tests/test-suite-batch.sh
---
# Spec — one app's change skips the other apps' tests

## Behavior

A repository holding several independent apps can declare which areas are
isolated, in two lines below its `AGENTS.md` end marker:

```
Docs only: docs/** tasks/**
Isolated areas: apps/web/** apps/api/**
```

Space-separated globs, one area each, with no `!` exception; `apps/**` is ONE
area covering every app, so naming the apps separately is what keeps them apart.
A glob with no literal top-level directory scopes nothing and is refused. In a
solo session, `batch.py mode wrap-up --base <base-branch>` then selects the
existing `affected` route instead of `full` when every path changed since the
merge base, committed or not, sits inside ONE declared area and the only other
changed paths are docs the merge base's `Docs only:` globs accept — a `tasks/`
record rides along only where that line covers it, which is why the example
carries `tasks/**`: `/wrap-up-session` writes `tasks/` records on every run.
`/wrap-up-session` § *Full suite* runs the project's declared `Affected tests:
<command with {base}>`
command and any declared `Lint:` and `Typecheck:` commands through
`cached-suite.sh`, and its `## Closure` section states that the full suite was
skipped, by which declaration, and what ran. A run that selects no test file
falls back to the full suite rather than reporting green.

The route is chosen by declaration and scope only; no new config file, no new
command, no new suite. A project that declares nothing behaves exactly as
before, and hears nothing on stderr.

## Inputs and outputs

Only the *active* text of the project's own block counts: a declaration inside a
code fence, an HTML comment or the managed block is documentation, not an
opt-in. Both declarations — `Isolated areas:` and the `Affected tests:` command
that produces this route's evidence — are read from `<merge-base>:AGENTS.md` and
compared with the working tree, and exactly one active line of each is required.
The route drops to `full` when a branch edits either one, inserts a second, or
changes a path the command names exactly (`bash apps/web/affected.sh`, with or
without a leading `./`). A directory argument names no file, so
`npm --prefix apps/web test` keeps the route. A script the command reaches only
through another script, or through a `cd`, is beyond that check.

The scope is `changed_since`: the union of the diffs for the working tree, the
index and `HEAD` against the merge base, plus the untracked files, read from the
repository root with renames counted at both paths and submodules included. A
change committed or staged and then reverted on disk therefore still counts, and
a run from a subdirectory sees the same paths as a run from the root. The
docs-only rule shares that scope, so it is stricter than it was: a `Docs only:`
declaration inside a fence or a comment no longer counts, and neither does a
reverted-on-disk code change.

`mode wrap-up --base` prints one route: `docs-only` (unchanged, and it wins over
this one), `affected`, or `full`. On `affected` or on a fallback to `full` it
prints one `batch: <route> selected: <why>` line on stderr naming the
declaration, the area globs, the command or the path that decided it.

The fail-closed routes print `full`, with the reason on stderr: a changed path
outside the declared areas, changes spanning two areas, a path matching more
than one area glob, a rename out of an area, a declaration carrying no glob or
appearing twice, a glob with no literal top-level directory, a branch that edits
either declaration, a change to a path the affected command names, a project
with no `Affected tests:` command or an empty `Affected tests:` line, nothing
changed since the base, a glob this program cannot interpret, and a scope it
cannot read (an unresolvable base, an unreadable AGENTS.md or diff — reported
once, by the docs-only line).

A worker batch (`JPLUGIN_BATCH_ID`) keeps its route and its silence: batch
`wrap-up` keeps `affected`, batch `baseline` keeps `skip`, and no reason line is
printed. The solo `affected` route is not the worker handover — no draft PR, no
coordinator, the usual `git push -u origin <branch>`.

## Edge cases

- A doc the base's `Docs only:` globs accept may accompany the area. A `tasks/`
  record accompanies it only where that line covers it, so a project with code
  under `tasks/` cannot slip past by writing there. With no code path at all,
  the docs-only rule is the one that decides, and anything it does not accept
  gives `full`.
- A solo session on this route ran no full suite, so it leaves a `verified` bug
  document `verified` and names it on the `Bugs:` line, exactly as a batch
  worker does; the merged regression test is the proof.
- `/build`'s baseline is unchanged: `mode baseline` takes no `--base` and runs
  the full suite, because the baseline runs before the session has changed
  anything and this declaration places a diff. A build session still pays one
  full suite there; the pre-push run is the one the declaration spares.

## Decisions

| # | Decision | Status | Rationale |
|---|---|---|---|
| 1 | One `Isolated areas:` line below the end marker, one glob per area | settled | Reuses the `Docs only:` parsing shape and `registry.globs`; no new config file |
| 2 | Both declarations read from the merge base, compared with the working tree, one active line each | settled | A branch must not widen its own scope, hide a declaration in a comment, or swap the command that is its only evidence |
| 3 | Fail closed to `full`, with the reason on stderr | settled | A wrong `affected` selection hides failures it cannot see; `full` is today's behaviour |
| 4 | Solo only: a batch member's route is unchanged | settled | The batch route ends in `worker-push` and a coordinator handover, which a solo run must not inherit |
| 5 | The baseline stays `full` | settled | There is no diff to place at baseline time; scoping it would need a base ref the mode refuses |
| 6 | The affected route also runs the declared `Lint:` and `Typecheck:` | settled | Without `/build` nothing else would run them, and a solo wrap-up on this route is the one suite that runs |
| 7 | The rule is stated as "the declarations and the command line may not change" | settled | A script the command reaches indirectly is out of reach without guessing; the docs say so rather than claiming more |

## Acceptance Criteria

- A change wholly inside one declared area selects `affected` in a solo
  wrap-up, and docs the base's `Docs only:` globs accept beside it keep that
  route; a `tasks/` record keeps it only when that line covers it.
- Every other scope selects `full` and prints the reason: outside the areas, two
  areas, a path matching two area globs, a rename out or into an area, an
  untracked code file, a change made from a subdirectory, a change committed or
  staged and then reverted on disk, no `Affected tests:` command, an empty one,
  an empty or duplicated `Isolated areas:` line, a glob with no literal
  top-level directory, a change to a path the command names exactly, nothing
  changed, an
  uninterpretable glob, a base that does not resolve, a branch that edits either
  declaration, and a deleted `AGENTS.md`.
- A project with no `Isolated areas:` line prints no route reason at all, and
  neither does one whose only `Isolated areas:` line sits inside a code fence, an
  HTML comment or the managed block: that is not a declaration, so the route is
  simply off and the full suite runs.
- A batch worker keeps `affected` across two areas with no reason line, and the
  solo build baseline keeps `full`.
- A declared docs-only change still skips the suite entirely, and the docs-only
  rule reads the same union scope and active text.
- `/wrap-up-session` § *Full suite* names the declaration, the solo command,
  `Lint:` and `Typecheck:`, the empty-selection fallback and the `## Closure`
  statement, and keeps the batch handover to its own route.
- The route's reasons are pinned by tests: each fail-closed case above has its
  own assertion and its own stderr line, and a case that removes the opt-in has
  its assertion and an empty stderr.

## Implementation Paths

- `.agents/skills/wrap-up-session/scripts/batch.py` — `active_text`,
  `declared_globs`, `isolated_area_lines`, `affected_commands`, `changed_since`,
  `command_paths`, `record_or_docs`, `isolated_route` and the `mode wrap-up
  --base` selection
- `.agents/skills/wrap-up-session/scripts/pr_wrapup_check.py` — the PR check
  reads the docs-or-record rule through `record_or_docs`
- `.agents/skills/wrap-up-session/SKILL.md` — § *Full suite*
- `.agents/skills/wrap-up-session/references/closure-actions.md` —
  § *Isolated-area route*, beside § *Docs-only skip*
- `tests/test-suite-batch.sh` — the isolated-area cases and the workflow pins
