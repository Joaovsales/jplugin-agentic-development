---
name: task-registry
description: Resolve one task against an external tracker (GitHub Issues) or a local Markdown store. Use when reading a task's full record, recording discovered work as a task, checking which tracker is configured, or selecting and claiming the next issue for a routine.
argument-hint: "[list|retire-index|show <task-reference>|doctor|selectors|select|claim|workflow <task-reference>|lanes [<lane>]|upsert <task-id>|escalate <task-reference>|closes <pull-request>]"
disable-model-invocation: false
harness: universal
---

# /task-registry — Provider-Agnostic Task Tracking

`tasks/todo.md` is an **index**, not the source of truth. One row per task: status
box, title, stable ID, provider link, one-line summary, optional dependency
marker. The detail — acceptance criteria, discussion, evidence, history — lives in
the external ticket or the linked spec, and is fetched one task at a time.

That bound is the point. An index that stays small can be loaded at the top of
every session; a `tasks/todo.md` that has absorbed nine closed plan blocks cannot.

The index is read from two places as one: `tasks/todo.md`, for rows that belong
to no plan, and every plan file under `tasks/plans/`, which holds its feature row
and the rows a session added while that plan was active. An update edits the row
in the file that holds it. An id found in two files refuses the index, as a
malformed row does.

**Under a declared GitHub provider the tracker is the index.** A project whose
configuration says `provider = github` keeps no `tasks/todo.md`: open work is the
repository's open issues, and a task that cannot be published yet is its
`tasks/details/<id>.md` file alone, with no row anywhere. Plan files keep only
their feature row. An auto-detected GitHub provider keeps the file, because
detection follows whichever `gh` login the machine has. Every reader asks
`list`, so none of them learns which one applies.

## Iron Laws

1. **Dry-run is the default.** Every command previews. `--apply` is the only way
   anything is written, and external writes additionally honour
   `require_write_approval` — which is a floor a repository file may raise and
   never lower.
2. **A title is never an identity.** Matching is by stable ID or by a recorded
   provider reference. Same-title tasks are reported as *advisory*, never merged.
3. **The label vocabulary belongs to the project.** Ordinary sync never creates,
   renames, or removes a label. Every original label survives, `area/*` included.
4. **Never copy a ticket body into the index.** Detail is revealed by
   `show <task-reference>` and nowhere else; provider URLs and shorthand resolve
   through the configured provider without requiring a local row.
5. **Nothing unresolved is deleted.** Stale, superseded, and orphaned entries are
   classified and reported for a human to act on.
6. **Degrade reads, report the gap.** An unreachable provider still records the
   task locally and says outright that publication is pending. What it never does
   is go quiet about the half that did not happen.
7. **Investigation holds are human-owned.** The configured `escalation_label`
   excludes every consumer before routing or claiming. Only human re-triage
   removes it; routines retain any existing claim.

## Commands

All commands take `--repo <path>` (default: cwd) and print a bounded summary.

```bash
python3 <this skill>/scripts/task-registry.py doctor
python3 <this skill>/scripts/task-registry.py list            # open work, wherever the index lives
python3 <this skill>/scripts/task-registry.py list --offline  # no tracker read (the hooks)
python3 <this skill>/scripts/task-registry.py show recipe.morph-live-grid
python3 <this skill>/scripts/task-registry.py upsert <task-id> --apply \
  --title '...' --kind research --spec specs/x.md \
  --summary '...' --evidence 'inspected: ...' --criterion '...'
python3 <this skill>/scripts/task-registry.py upsert --apply \
  --derive-id spec-reconciliation --spec specs/x.md --title '...' --kind research
python3 <this skill>/scripts/task-registry.py escalate '#42' \
  --reason execution-blocked --reproduction-state unverified \
  --run-at 2026-09-12T15:00:00Z --repro-command 'make test' \
  --observed 'runner cannot load its fixture' --evidence tasks/routine-runs/run.md
python3 <this skill>/scripts/task-registry.py closes '#141' --apply --approve
```

| Command | Reads | Local writes | External writes |
|---------|-------|--------------|-----------------|
| `doctor` | provider | no | no |
| `list` | the index: tracker issues and pending records, or the file rows | no | no |
| `retire-index` | `tasks/todo.md` + the issues its rows link | `--apply`: pending records, deletes the file | no |
| `show` | one task | no | no |
| `upsert` | one task | `--apply` only | `--apply` (+ approval) |
| `selectors` | config + provider labels | no | no |
| `select` | provider | no | no |
| `claim` | one task | no | `--apply` (+ approval) |
| `workflow` | one task | no | no |
| `lanes` | the lane catalogue (+ config, non-strict) | no | no |
| `escalate` | parent + optional blocker | run artifact with `--apply` | hold, optional blocker, comment (`--apply` + approval) |
| `closes` | one merged PR + the issues it links | no | close each still-open one (`--apply` + approval) |

Exit codes: `0` success · `1` failure or partial failure · `2` usage error.

`workflow` splits the second code differently, because its caller is a scheduler
rather than a person: `2` is reserved for a fault a human must edit a file to
clear — a usage error, a contradictory `[routines]` block, or a selector label
the tracker does not have. Everything else that yields no routine to start —
an unknown reference, a closed issue, a tracker that did not answer — exits `1`.
A nightly wrapper pages on `2` and does not on `1`.

### `list` — open work, wherever the index lives

`list` prints one index row per open, in-progress or blocked task (`--all`: every
task). Under a file index the rows come from `tasks/todo.md` and the plan files.
Under a tracker index they come from the tracker's open issues, followed by the
pending records under a `pending:` line, each `<id> — <title> (tasks/details/<id>.md)`.
The last line is `<n> open, <m> pending publication`. A record is pending when
its status is open, in progress or blocked and no row marks it done or links its
issue; every other details file is history and never counted.

Exit `1` when the tracker cannot be read: the failure is named on a `failed:`
line and the pending records are still printed. `--offline` reads no tracker and
never fails on the network: it names where the index lives, then the pending
records (tracker) or the file rows (file). Only a declared provider can make the
tracker the index there, so it detects nothing. Like every read, it prints titles
and links only; a body is `show`.

### `retire-index` — drop a leftover `tasks/todo.md` under a declared GitHub provider

A one-shot for a project that declared `provider = github` while it still had a
`tasks/todo.md`. Every open row survives: a row linked to an open issue is
already the index, a row whose issue is closed is reported as
`drift: <id> row open, #N closed` (the issue owns status), a row with a local
record keeps its `tasks/details/<id>.md` as the pending record, and a plain row
gets a pending record written first. A record whose own status still says open
while its row says done is closed to match, since the row is about to go. Done
and cancelled rows, lane blocks and headings go with the file; the report prints
the sha `git show <sha>:tasks/todo.md` recovers them from. Dry run by default;
`--apply` writes and deletes. Exit `2` when the provider is not declared GitHub
or the file has uncommitted changes, `1` when the tracker cannot be read (before
any write), and a second run prints `nothing to do`. `doctor` and `/sync` name
the command when the file is left over; neither runs it.

### `escalate` — hand unresolved investigation back to a human

`escalate` accepts only inconclusive, execution-blocked, or verification-blocked
outcomes. It adds the configured hold, confirms it by fresh readback, optionally
files one validated blocker, and posts a safe JSON report to the parent in that
order. Dry-run previews all stages without writes. An applied run always exits 1
to stop the fix pipeline and retains its stage record under `tasks/routine-runs/`.
Do not pass secrets: evidence files are referenced, never uploaded automatically.

### `closes` — close what a merged PR's closing keywords left open

A merge made with a workflow's `GITHUB_TOKEN` fires no closing keyword, so the
automation that merged runs `closes '#<pr>' --apply --approve` right after its
merge call. It closes each issue the PR's `Closes #N` lines name that is still
open, through the same gated close as every other write, and prints one line per
issue it closed. Nothing left open exits `0` with `nothing to do`. An issue it
could not close — a refused write, a failed `gh` call, a dry run — is named and
exits `1`, as does a PR that is not merged or that links an issue in another
repository. The workflow token needs `issues: write`.

`select` catches a merge nobody ran `closes` after: an open issue whose closing
PR merged is never a candidate, and each one gets a line naming the repair —

```
stranded:      #155 — #189 merged and left it open; close it with `task-registry closes '#189' --apply --approve`
```

An issue a human reopened after its PR merged is not stranded and stays
selectable.

A declared blocker that is not done keeps an issue out too. Each
`depends-on:` entry, and on GitHub each open native blocked-by link, must
resolve to a closed task, and one that resolves to nothing is never read as
done. An open parent (a `parent:` line or a native sub-issue parent) blocks
nothing, since an epic stays open while its children are worked. An issue with no `depends-on:` whose
prose names a dependency that is not closed — open, or one the tracker cannot
resolve (`Parent: #83`, `Depends on #83`, `Blocked by #83`, outside code spans)
— is held until someone records it as metadata:

```
blocked:       #93 by #83 — not done yet
unparsed:      #91 names #83 as a dependency in prose, with no `depends-on:` metadata — record it as `depends-on: #83` or drop the line
```

### `workflow` — which routine owns one issue

```bash
python3 <this skill>/scripts/task-registry.py workflow '#42'
```

Answers the question `select` answers in bulk, for one issue a human names:
which routine's selector matches it, which skill chain that routine runs, and
whether anything makes it unrunnable right now. `select_routine` collapses five
distinct situations into a bare `None`; this command gives each its own sentence,
so "nobody owns it" and "somebody already claimed it" stop looking alike.

### `lanes` — every lane, or one lane's playbook

```bash
python3 <this skill>/scripts/task-registry.py lanes
python3 <this skill>/scripts/task-registry.py lanes fix
```

A **lane** is one markdown file under `lanes/` — the routine the scheduler runs
on a labelled issue and the route `/go` picks from a goal are the same
definition (specs/lane-catalogue.md). The registry derives every routine
attribute from those files: which lanes are routines, what each selects on,
which are producers or deferred, and what each runs. `workflow` answers with a
lane's chain; `lanes` prints the whole catalogue so `/go` can match a goal
against each lane's `cues:` and copy its steps into `tasks/todo.md`.
The prompt an operator pastes into the scheduler for each routine lives beside
them, one file per routine under `routine-prompts/` (its `README.md` maps
routine, tier and cadence).

The chain printed is the **effective** one — the project's `[routines.skills]`
entry for a consumer lane, the shipped chain otherwise — so `lanes` and
`workflow` never disagree. `lanes <name>` also checks that every chain skill is
installed under `.agents/skills/` and exits `2` naming the
missing one, so a lane is refused before a step is recorded, not at the step.

`lanes` reads no tracker: it selects no provider and loads the configuration
non-strictly. A configuration that cannot be read still prints the table (routine
rows carry the shipped chain and the error), `lanes investigate` still exits `0`,
and only `lanes <routine lane>` exits `2` — the one case where the chain a project
may have replaced is about to run.

### `upsert` — record one task, addressed by its ID

`upsert` is the one command that creates a task. It is for work a skill
*discovers at runtime* — documentation debt, an unresolved behavioral question —
where there is no row yet and no human in the loop to type one.

It is **idempotent**: given an ID, exactly one task ends up existing with that
content. A second run updates rather than appends, and a run against a task
someone had closed **reopens** it, because the same question recurring is the
same question, not a new one.

That guarantee rests entirely on two runs minting the same ID, so when a task is
*about* a repository path, pass `--derive-id NAMESPACE` with `--spec` (or
`--source`, for a task about a source file rather than a spec) instead of typing
one. Add `--fold-title` when several tasks share one path — a sweep files more
than one finding per file — so the short title keeps them apart. `is_valid_id` accepts both `ns.feature-c` and `ns.specs-feature-c-md`,
so a caller who normalizes differently creates a second task rather than updating
the first — silently, and only on the second run. Deriving the ID makes that
mismatch unrepresentable. Supplying both an explicit and a derived ID, or
neither, is a usage error rather than a silent default.

Content is passed as structured fields (`--summary`, `--evidence`, `--criterion`,
`--reproduction`, `--proposed-fix`, `--spec`, `--source`, `--label`) rather than
a Markdown body. Each round-trips through the
local provider's metadata block or a managed section, so re-running replaces the
record instead of accreting a second copy beside the first.

A new row goes to `tasks/todo.md` unless the caller names the active plan file
with `--plan tasks/plans/<feature>.md`; a `--plan` that names no plan file is
refused. Rows a session adds while a plan is active, such as deferrals, take
`--plan`, so two branches building two plans never append to the same file.

Under a tracker index `upsert` adds no row anywhere: it writes the issue, or the
pending `tasks/details/<id>.md` when publication needs approval or the tracker
is unreachable, and only refreshes a row that already holds the id (a plan's
feature row). With `--plan`, a published task becomes a sub-issue of the plan's
feature issue (its `> Issue:` line or linked feature row). A pending task that
publishes later is created from its record's body, and the record is deleted
once the issue reads back, so no task is both published and pending.

Omit `--summary` to keep the summary on an existing task update. Supply
`--summary ''` to clear the index summary. When an update rewrites the row,
it puts the summary after the link and dependencies. Preview and apply
refuse before writing if the updated fields cannot round-trip in this layout.
A shorter summary can resolve a row-length refusal. Wording that uses a row
delimiter may need an edit.

Where the canonical body lands follows the project's **existing** write policy
and never widens it: an external provider whose policy already permits unattended
writes gets the task and the index links it; otherwise the local Markdown record
stays canonical and the pending publication is reported. An unpublishable task is
never dropped and never blocks the caller.

## The index row

```markdown
- [ ] Morph live grid recipe <!-- task-id: recipe.morph-live-grid --> — ship the live grid morph ([#42](https://github.com/o/r/issues/42)) (blocked-by: recipe.color-lut)
```

Status boxes: `[ ]` open · `[~]` in progress · `[!]` blocked · `[x]` done ·
`[-]` cancelled. A plain `[ ] do the thing` row from before this capability
existed still parses — it is never rewritten silently.

## Configuration

Provider selection, in order:

1. explicit `provider =` in the project's task-tracking configuration;
2. GitHub, when a GitHub remote **and** an authenticated `gh` both exist;
3. local Markdown.

**No tracker is ever selected implicitly beyond those three rungs** — reachable
credentials are not consent to write to a company tracker. A tracker is added by
declaring `provider =`, never by being detectable.

The configuration document is `docs/task-tracking.md`, or wherever a
`Task tracking instructions: <path>` line in `AGENTS.md`, below the managed
block, points (a pointer still in the pre-migration project file is read too,
with a `doctor` notice — `references/configuration.md` § *Discovery and
selection*). Copy `templates/task-tracking.md` to start one. A
pointer whose target is missing is refused, naming the path — never defaulted.
Full field reference, provider examples, and troubleshooting:
`references/configuration.md`.

Deploy the selector and claim exclusions before enabling escalation writers.
Create the configured escalation label through an explicitly authorized tracker
operation, then verify it with `selectors`. Rollback disables writers while
retaining exclusions and existing holds until humans clear them.

## Task kinds

| Kind | Use for | Typical GitHub label |
|------|---------|----------------------|
| `epic` | a parent grouping several deliverables | — |
| `feature` | new user-facing capability | `enhancement` |
| `bug` | something behaves incorrectly | `bug` |
| `decision` | an open choice blocking work | `design-decision` |
| `research` | a spike whose output is knowledge | `question` (only when configured) |
| `operational` | deployment, smoke, e2e, runbook verification | — |
| `task` | anything else, including the unclassified default | — |

`operational` exists because verification work is real work: it has a status, a
blocker, and evidence, and it disappears when the only vocabulary available is
"feature" and "bug".

## Workflow integration

No workflow skill talks to a tracker about task state. They go through here.

| Skill | Point of contact |
|-------|------------------|
| `/plan` | after the plan is approved, offer to record tasks (`upsert`) |
| `/system-design-planning` | read the issue (`show`) at intake; the feature issue is filed by `/build`'s pre-flight in the build session |
| `/build` | claim a legacy block's task and update status at task boundaries; a new block's status lives in its one feature issue |
| `/verify-evidence` | attach evidence links to the task |
| `/quality-gate` | report findings against the task |
| `/wrap-up-session` | record deferred work (`upsert`) before the commit |

External task creation and status changes require explicit authorization unless
the project configuration turns approval off.

## Progressive disclosure

The index row is the summary; the body is one `show <task-reference>` away and
never arrives unasked. Rules, and what to do when a summary is still too long:
`references/progressive-disclosure.md`.

## Migrating an existing repository

A repository that predates the registry is converted **once**, by a one-shot
script outside this skill:

```bash
python3 <template-clone>/scripts/migrate-task-registry.py --repo .            # dry run — read the report first
python3 <template-clone>/scripts/migrate-task-registry.py --repo . --apply    # mint ids, write the audit trail
```

It classifies every row as `active`, `stale`, `completed`, or `superseded`; mints
stable IDs for the unresolved ones; groups tightly coupled work so a closed plan
block with nine ticked rows does not become nine issues; and writes an audit trail
to `tasks/task-registry-migration.md`. Dry-run first, always.

It lives in the template repository's `scripts/` rather than here because a
conversion every project runs once should not be carried in the skill forever,
and because `.agents/skills/` is a syncable root that `/sync` overwrites
wholesale. That is also why the path above is written against a template clone:
`/sync` copies skills, not `scripts/`, so the file is not in your project. It
reads no configuration — pass `--index`, `--backlog`, `--spec-dir`, or
`--closed-plan-marker` if this project moved them.

## Troubleshooting

| Symptom | Cause | Fix |
|---------|-------|-----|
| `provider: local` on a GitHub repo | `gh` not authenticated | `gh auth login`, then `doctor` |
| `reads degraded to local-only` | provider unreachable | expected offline; the local record is canonical |
| `external publication pending` | unreachable provider + `--apply` | restore connectivity, then re-run `upsert`; nothing was lost |
| `refusing to ... external writes need approval` | project requires review | re-run with `--approve` after reading the dry run |
| `label 'x' does not exist ... written without it` | mapped label absent upstream | create it in the tracker yourself, or set `allow_label_creation` |
| rows carry no `task-id` | pre-registry index | `python3 <template-clone>/scripts/migrate-task-registry.py --repo .`, then the same with `--apply` |

## Notes

- Python 3.8+, standard library only. No tracker SDK.
- GitHub goes through the `gh` CLI, reusing the auth the harness already assumes.
- Credentials are redacted at the boundary — see `references/configuration.md`
  § Credentials.
