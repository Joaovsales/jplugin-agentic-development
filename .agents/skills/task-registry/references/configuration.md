# Provider Configuration Guide

Reference for `/task-registry`. The starting file is `templates/task-tracking.md`;
this document explains what each provider does with it, and what to do when
something fails.

---

## Discovery and selection

The registry looks for its configuration in this order:

1. a `Task tracking instructions: <path>` line in `AGENTS.md` — below the
   managed block's end marker, the part of the file `/sync` never rewrites —
   or, for a project not yet migrated, in `.claude/project.md`, searched in that
   order; the first path found wins, and a pointer found in `.claude/project.md`
   makes `doctor` print `pointer found in .claude/project.md — /sync will move it
   to AGENTS.md`. `CLAUDE.md` is the `@AGENTS.md` import and is not searched;
2. `docs/task-tracking.md`;
3. nothing — configuration defaults apply; provider auto-selection still follows
   the table below.

A pointer is a declaration. One whose target is missing or outside the project
root is refused, naming the declaring file and the path it named — it is never
read as "no configuration", because a project that says it is configured and is
running on defaults is the failure nobody notices. Only step 3, no pointer and no
default file, is silent. `doctor` still runs on a broken pointer and reports it
on its `configuration:` line; every other command exits non-zero.

Every path the configuration names — the pointer target, the index, the detail
directory — must resolve inside the project root. One that escapes is refused,
because the configuration arrives as a file in the repository and a file in the
repository must not be able to make the tool read or write somewhere else.

Then it selects a provider:

| Precedence | Condition | Result |
|-----------|-----------|--------|
| 1 | `provider =` set in the configuration | that provider, always |
| 2 | GitHub remote **and** `gh api user` exits 0 | `github` |
| 3 | anything else | `local` |

**No tracker beyond rows 2 and 3 is reached by inference.** Credentials in the
environment do not select one; only an explicit `provider =` does. A tracker
that other teams depend on is not something a tool should start writing to
because it could.

### Where the index lives

| Selection | Index | `tasks/todo.md` |
|-----------|-------|-----------------|
| `provider = github` set in the configuration | the tracker's issues; unpublished tasks are `tasks/details/<id>.md` files | not written; a leftover one is still read until `retire-index` removes it |
| `github` by auto-detection (row 2) | the file index | written as before |
| `local` | the file index | written as before |

Only a declared provider moves the index, because detection follows whichever
`gh` login a machine has, and two clones would keep the index in two places
(`registry/config.py` `index_owner`, the one place the rule is written). Readers
never branch on it: the tracker doc's § *Reading work* holds the commands
that read open work for the index this project has.

`doctor` prints the selection and the reason:

```bash
python3 <this skill>/../task-registry/scripts/task-registry.py doctor
```

---

## GitHub

Driven through the `gh` CLI — the same tool `/wrap-up-session` already uses for
PRs — so it inherits existing auth and adds no dependency.

### Reading the existing label vocabulary

The mapping is a *reading*, not a rename. These are the defaults, matching the
label set this harness already ships:

| Label | Becomes | Notes |
|-------|---------|-------|
| `bug` | kind `bug` | |
| `enhancement` | kind `feature` | |
| `design-decision` | kind `decision` | |
| `question` | *unmapped by default* | ambiguous — configure `decision` or `research` |
| `now` | priority `high` | |
| `next` | priority `medium` | |
| *(no queue label)* | priority **unset** | unset is not `low` |
| `area/*` | the task's `area` | the label itself is also preserved |
| `documentation`, `tech-debt`, anything else | preserved verbatim | still gets a kind (`task`) |

Every label on an issue survives a round trip. Nothing is removed, renamed, or
replaced, and an ordinary sync never *creates* a label: if a mapped label does
not exist upstream, the issue is written without it and the omission is reported.
Set `allow_label_creation = true` only if you want that changed: the adapter then
runs `gh label create` for the missing label, reports having done so, and adds it
to the issue. Creation still passes the write gate, so it never happens on a
dry run or without approval.

### Status

GitHub issues have two states, so:

| GitHub | Normalized |
|--------|-----------|
| open | `open` |
| closed | `done` |

`in_progress` and `blocked` do not exist in GitHub's issue state and are never
inferred from it. They come only from a source you name under `[status]`:

```ini
[status]
in_progress = label:in-progress
blocked = label:blocked
; or: in_progress = assignee
```

A `field:Status` source names a GitHub Projects field. This adapter cannot read
project fields through `gh`, so it reports that as a limitation rather than
silently leaving the status wrong.

### Capabilities

| Capability | GitHub |
|-----------|--------|
| native hierarchy | **no** — parent stored in the task's metadata block, reported `inferred` |
| native dependencies | **no** — same |
| comments | yes |
| labels | yes |
| offline | no |
| atomic updates | no |

### Example

```ini
[tracker]
provider = github
repository = my-org/project-name
require_write_approval = true

[labels.kind]
bug = bug
enhancement = feature
design-decision = decision
question = research

[labels.priority]
now = high
next = medium

[status]
in_progress = assignee
```

---

## Local Markdown

The offline default. Canonical task detail lives in one file per task under
`local_detail_dir` (default `tasks/details/`), and `tasks/todo.md` links to them.
Under a declared GitHub provider the same directory holds only tasks that are not
published yet, with no row pointing at them (§ *Where the index lives*).

- Fully offline: create, update, close, comment, parent, dependency.
- Hierarchy and dependencies are **native** to this format, because the format is
  ours.
- Writes are atomic (temp file plus `os.replace`).
- Sections a human adds to a task file are preserved; only `## Summary`,
  `## Acceptance Criteria`, and the metadata block are rewritten.

```ini
[tracker]
provider = local
local_detail_dir = tasks/details
```

---

## Unattended routines

Set `exclude_labels = parked, deferred` under `[routines]` in your task-tracking
configuration to keep issues carrying any listed label out of consumer routines.
Use commas or indented continuation lines to separate labels. Matching is
case-insensitive. `select` skips these issues, and `workflow` and `claim` exit 1
with the matching label. Missing or blank configuration means an empty list.
Labels in this list are optional matches and can be configured before they exist
in the tracker. The separate investigation hold still applies.

The routines in `<this skill>/../wrap-up-session/references/routines.md` run with nobody
watching, so everything a human would answer at a prompt has to be settled in
configuration first. `task-registry doctor` checks the provider, its
reachability, and the label policy at a routine's first step and fails loudly
before a branch exists; the routine checks the rest itself. The checklist:

- **Both write switches**, for a producer (`janitor`, `architect`) to publish the
  issues it files: `require_write_approval = false` in this file **and**
  `TASK_REGISTRY_TRUSTED_CONFIG=1` exported in the routine's environment. The
  file alone is ignored (see *Troubleshooting* below), because a repository must
  not be able to switch off a safety gate for everyone who clones it. With either
  missing, a sweep still runs and files local records marked *publication
  pending*; its PR body names the switch to flip.
- **An authenticated `gh`** in the routine's environment — the GitHub provider is
  `gh`-only, and `gh api user` must succeed with a token that reads and
  writes issues.
- **Mapped labels pre-existing** in the tracker: every `[labels]` value and every
  `[routines.selectors]` value, plus the priority labels `now` and `next` that
  a sweep files with, the `in-progress` claim label, and the configured
  `needs-investigation` escalation label. A label the tracker
  lacks is reported and the issue is written without it, unless
  `allow_label_creation = true`.
- **`janitor` only: an app that launches** in the routine's environment, because
  the sweep drives every mapped feature live through the project's `verify-<app>`
  skill. Missing prerequisites become coverage gaps in the session record, not
  findings.
- **`doctor` run once by hand** in the target environment before scheduling,
  so the first unattended run is not the first time the configuration is read.

Deploy selector and claim exclusions before enabling escalation writers. Create
the configured escalation label as a separate, explicitly authorized tracker
operation, then run `task-registry selectors` to verify the vocabulary. Ordinary
sync never creates this policy label. During rollback, disable writers first and
keep the exclusions in place until humans have cleared every retained hold; do
not remove labels, comments, or related task records automatically.

---

## Troubleshooting

**`provider: local` on a repository that has GitHub issues.**
`gh` is missing or logged out. `gh api user` to confirm, `gh auth login` to
fix. Selection deliberately falls back rather than failing — reads still work.

**`reads degraded to local-only: ...`**
The provider was unreachable and `offline_reads = degrade` (the default). The
local half of the reconciliation still ran. Set `offline_reads = fail` if you
would rather the whole run stop.

**`refusing to publish: <provider> is unreachable`**
An external write was requested against a provider that is down or unauthorized.
Nothing was written and the exit code is 1. Degrading a read is a service;
degrading a write is data loss with a success message.

**`refusing to create issue — external writes need approval`**
Read the dry run, then re-run with `--approve`. Note that approval is a *floor*:
`require_write_approval = false` in this file is ignored unless the operator also
exports `TASK_REGISTRY_TRUSTED_CONFIG=1`, because a file in the repository must
not be able to switch off a safety gate for everyone who clones it. `doctor` says
so when it has ignored a relaxation.

**`label 'area/render' does not exist in <repo> and allow_label_creation is off`**
Create the label in the tracker yourself, or set `allow_label_creation = true`.
The issue was still written, just without that label.

**`missing-id` on every row.**
The index predates the registry. Run `python3 <template-clone>/scripts/migrate-task-registry.py --repo .`,
read the report, then re-run it with `--apply`. The script is a one-shot in the
template repository rather than in this project; see SKILL.md § Migrating an
existing repository.
