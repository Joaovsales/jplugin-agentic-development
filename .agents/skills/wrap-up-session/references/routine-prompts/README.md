# Routine prompts

One file per routine in `routines.md`. Each is the **entire** prompt an
unattended routine runs — copy it into the scheduler verbatim. The prompt names
the routine and the one skill that carries its logic; it is project-agnostic.
Producer skills run inline. A consumer's `/debug` and `/build` dispatch
sub-agents where the harness offers them and run inline where it does not.

## Which prompt, which tier, how often

| Routine | Kind | Prompt | Skill | Model tier | Suggested cadence |
|---|---|---|---|---|---|
| `janitor` | producer | `janitor.md` | `/sweep --routine janitor` | Planner | weekly |
| `architect` | producer | `architect.md` | `/sweep --routine architect` | Planner | weekly |
| `tidy` | producer | `tidy.md` | `/tidy` | Planner | weekly |
| `workflow` | producer | `workflow.md` | `/sweep --routine workflow` | Planner | weekly, after a manual run |
| `fix` | consumer | `fix.md` | `/debug #N` | Builder | daily |
| `improve` | consumer | `improve.md` | `/plan` from `task-registry show <N>`, then `/build` | Builder | daily |
| `plan` | consumer | `plan.md` | `/plan` from `task-registry show <N>` | Planner | daily |
| `simplify` | consumer | `simplify.md` | `/make-it-simpler --unattended` | Planner | daily |

Producers run on the **Planner** tier because verification and design review are
judgement; consumers `fix` and `improve` run on the **Builder** tier because the
issue body already carries the reproduction and the proposed fix. `simplify` is a
consumer that files its own candidates first, so it runs on **Planner**: its
rank, deep review and minor/significant call are the same judgement a producer
makes. Cadence is the
operator's — weekly for producers so consumers have a week of daily runs to drain
what they filed.

## Environment checklist

`task-registry doctor` checks the provider, its reachability, and the label
policy at the routine's first step, so a missing one fails loudly before a branch
exists; the routine itself checks the `verify-<app>` skill and the app launch.
Configure once per project:

- **Two write switches**, both required for a producer to publish issues
  unattended: `require_write_approval = false` in the project's task-tracking
  file **and** `TASK_REGISTRY_TRUSTED_CONFIG=1` in the routine's environment.
  With either missing the sweep still runs and files local records marked
  *publication pending*; the PR body names the switch to flip.
- **An authenticated `gh`** — the GitHub provider is `gh`-only. `gh api user`
  must succeed in the routine's environment, with a token that can read and
  write issues.
- **Mapped labels pre-existing** — every label in `[labels]` and every routine
  selector (`bug`, `tech-debt`, `enhancement`, `documentation`,
  `design-decision`, `simplify`, `now`, `next`, `in-progress`) must
  exist in the tracker unless `allow_label_creation = true`. A missing label is
  reported, and the issue is written without it.
- **`janitor` only: an app that launches here.** The routine drives every mapped
  feature live through the project's `verify-<app>` skill, so its environment
  needs whatever that skill's doctor step needs — a database, seeded fixtures, a
  browser. A feature that cannot launch is a coverage gap, not a finding, so an
  environment that launches nothing produces a record that proves nothing.
- **`tidy` only: an authenticated `gh` that can read pull requests.** Its
  `worktrees` check proves a merge by listing the merged pull requests; without
  it every worktree is report-only. A fresh checkout has no installed copies
  and no worktrees, so `installed` and `worktrees` report *skipped* there —
  those two surfaces are only ever checked by a run on the operator's machine.
- **`workflow` only: the operator's own transcripts, and a manual run first.**
  The engine reads this repository's sessions under `~/.claude/projects` on
  the machine that runs it — each user's own — and keeps its cursor under
  `~/.local/state/jplugin/`, so it runs where the sessions are, never in a
  fresh cloud checkout. Other projects' sessions are counted, never read. Run it by hand once and review the
  findings before scheduling it; the repository ships no scheduler binding. A
  cheap precheck is `workflow-incidence.py pending`, which exits 1 when no
  settled session waits after the cursor.
- **`task-registry doctor` green** in that environment, once, by hand, before
  scheduling anything.

The same checklist is the *Unattended routines* section of
`<this skill>/../task-registry/references/configuration.md`.
