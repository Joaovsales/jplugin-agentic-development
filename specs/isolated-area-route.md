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
isolated, in one line below its `AGENTS.md` end marker:

```
Isolated areas: apps/web/** apps/api/**
```

Space-separated globs, one area each, with no `!` exception. In a solo session,
`batch.py mode wrap-up --base <base-branch>` then selects the existing
`affected` route instead of `full` when every path changed since the merge base,
committed or not, sits inside ONE declared area and the only other changed paths
are records under `tasks/` or docs the `Docs only:` globs accept. `/wrap-up-session`
§ *Full suite* runs the project's declared `Affected tests: <command with
{base}>` command through `cached-suite.sh`, and its `## Closure` section states
that the full suite was skipped, by which declaration, and what ran.

The route is chosen by declaration and scope only; no new config file, no new
command, no new suite. A project that declares nothing behaves exactly as
before, and hears nothing on stderr.

## Inputs and outputs

Both lines — `Isolated areas:` and the `Affected tests:` command that produces
this route's evidence — are read from `<merge-base>:AGENTS.md`, as the docs-only
rule reads its own line, so a branch can neither widen a declaration nor weaken
its own command. `mode wrap-up --base` prints one route: `docs-only` (unchanged,
and it wins over this one), `affected`, or `full`. On `affected` or on a fallback
to `full` it prints one `batch: <route> selected: <why>` line on stderr naming
the declaration, the area globs or the path that decided it.

The fail-closed routes print `full`, with the reason on stderr: a changed path
outside the declared areas, changes spanning two areas, a path matching more
than one area glob, a rename out of an area (a rename counts at both paths), an
`Isolated areas:` line carrying no glob, a branch that edits either declaration,
a project with no `Affected tests:` command or an empty `Affected tests:` line,
nothing changed since the base, a glob this program cannot interpret, and a
scope it cannot read (an unresolvable base, an unreadable AGENTS.md or diff —
reported once, by the docs-only line).

A worker batch (`JPLUGIN_BATCH_ID`) keeps its route and its silence: batch
`wrap-up` keeps `affected`, batch `baseline` keeps `skip`, and no reason line is
printed. The solo `affected` route is not the worker handover — no draft PR, no
coordinator, the usual `git push -u origin <branch>`.

## Edge cases

- A `tasks/` record or a doc the `Docs only:` globs accept may accompany the
  area: `docs/guide.md` and `tasks/history.md` beside `apps/web/x.py` keep the
  affected route. With no code path at all, the docs-only rule is the one that
  decides, and anything it does not accept gives `full`.
- Untracked files count, committed ones count: the scope is the docs-only
  rule's scope, taken once.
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
| 2 | Both lines read from the merge base, and a branch that edits either runs the suite | settled | A branch must not widen its own scope or weaken the command that is its only evidence |
| 3 | Fail closed to `full`, with the reason on stderr | settled | A wrong `affected` selection hides failures it cannot see; `full` is today's behaviour |
| 4 | Solo only: a batch member's route is unchanged | settled | The batch route ends in `worker-push` and a coordinator handover, which a solo run must not inherit |
| 5 | The baseline stays `full` | settled | There is no diff to place at baseline time; scoping it would need a base ref the mode refuses |

## Acceptance Criteria

- A change wholly inside one declared area selects `affected` in a solo
  wrap-up, and `docs`/`tasks` records beside it keep that route.
- Every other scope selects `full` and prints the reason: outside the areas,
  two areas, a path matching two area globs, a rename out, an untracked code
  file, no `Affected tests:` command, an empty one, an empty `Isolated areas:`
  line, nothing changed, an uninterpretable glob, a base that does not resolve,
  a branch that edits either declaration.
- A project with no `Isolated areas:` line prints no route reason at all.
- A batch worker keeps `affected` across two areas with no reason line, and the
  solo build baseline keeps `full`.
- A declared docs-only change still skips the suite entirely.
- `/wrap-up-session` § *Full suite* names the declaration, the solo command and
  the `## Closure` statement, and keeps the batch handover to its own route.
- The route's reasons are pinned by tests: the edited declaration, an ambiguous
  area glob, an empty change set and an empty `Affected tests:` line each select
  `full` with their own line on stderr.

## Implementation Paths

- `.agents/skills/wrap-up-session/scripts/batch.py` — `isolated_areas`,
  `isolated_route`, `changed_since`, `record_or_docs` and the `mode wrap-up
  --base` selection
- `.agents/skills/wrap-up-session/scripts/pr_wrapup_check.py` — the PR check
  reads the docs-or-record rule through `record_or_docs`
- `.agents/skills/wrap-up-session/SKILL.md` — § *Full suite*
- `.agents/skills/wrap-up-session/references/closure-actions.md` —
  § *Isolated-area route*, beside § *Docs-only skip*
- `tests/test-suite-batch.sh` — the isolated-area cases and the workflow pins
