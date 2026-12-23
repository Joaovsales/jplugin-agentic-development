# Task tracking

> Copy this file to `docs/task-tracking.md` in your project and edit the block
> below. Discovery finds it there automatically; to keep it elsewhere, add a line
> `Task tracking instructions: <path>` to `AGENTS.md` below the managed block's
> end marker — never inside the block, which `/sync` replaces.
>
> Read by `/task-registry`. Everything is optional — without configuration,
> selection still prefers GitHub when a GitHub remote and an authenticated `gh`
> both exist, then falls back to local Markdown.

```ini
[tracker]
; github | local. Omit the key entirely to auto-select:
; GitHub when a GitHub remote and an authenticated `gh` both exist, else local.
; No tracker is ever selected implicitly beyond those two.
; Declaring `github` here also makes the issues the task index: no
; tasks/todo.md is written; § Reading work below says how to read open work.
provider = github

; GitHub: owner/name. Omitted means "ask gh for the current repo".
repository = my-org/my-repo

; Paths. Defaults shown. `index` is the file index, used unless the
; provider is declared `github` above.
index = tasks/todo.md
local_detail_dir = tasks/details

; true  — `--apply` alone is not enough; external writes also need `--approve`
; false — `--apply` is sufficient, but ONLY when the operator also exports
;         TASK_REGISTRY_TRUSTED_CONFIG=1. This is a floor: a file in the
;         repository may raise the requirement and can never lower it alone.
require_write_approval = true

; Ordinary sync NEVER creates a label. Set true only if you want the registry to
; add missing mapped labels to the tracker's vocabulary.
allow_label_creation = false

; degrade — an unreachable provider still reconciles the local half (default)
; fail    — any unreachable provider fails the run
offline_reads = degrade

; Free text, shown in the migration report. Describes how this project wants
; legacy plans handled: manual | grouped | per-spec | none.
migration_policy = manual

; ---------------------------------------------------------------------------
; Label -> kind. Provider vocabulary on the left, canonical kind on the right.
; This is a READING of the project's labels. It never renames or replaces one.
; Canonical kinds: epic, feature, bug, decision, research, operational, task.
[labels.kind]
bug = bug
enhancement = feature
design-decision = decision
; Do NOT map a label to `task` here. This section is read in BOTH directions:
; the GitHub provider reverse-looks-up kind -> first matching label to decide
; what to stamp on an issue it publishes, and `task` is the default kind. A
; `tech-debt = task` entry therefore labels every published task `tech-debt`.
; `question` is ambiguous between decision and research, so it maps only if you
; say which one you mean:
; question = research

; Queue label -> priority. A row with no queue label has priority unset — which
; is a distinct state from "low".
[labels.priority]
now = high
next = medium

; ---------------------------------------------------------------------------
; Where `in_progress` and `blocked` come from. They are NEVER inferred from
; GitHub's open/closed state, because GitHub does not have them. Supported
; sources: `label:<name>` and `assignee`.
; A `field:<name>` source names a GitHub Projects field this adapter cannot read
; through gh; it is reported as a limitation rather than silently ignored.
[status]
; in_progress = label:in-progress
; blocked = label:blocked

```

## Reading work

Session hooks and agents read open work from what this section says, so
keep it to the commands this project uses.

**Under `provider = github`** (the issues are the index). Read open work with plain `gh api` calls; no script stands in between. They are
REST on purpose: `gh issue list` and `gh issue view` go through GraphQL, which
some sessions refuse. The issues endpoint returns pull requests too, so the
list drops them.

```bash
R=my-org/my-repo
# Open work
gh api "repos/$R/issues?state=open&per_page=100" --jq '.[] | select(.pull_request|not) | "#\(.number) \(.title) [\([.labels[].name]|join(","))]"'
# Open work of one kind: add &labels=bug (any label) to the URL above
# One task
gh api "repos/$R/issues/<n>" --jq '{title,state,labels:[.labels[].name],body}'
# What blocks it, and its sub-issues
gh api "repos/$R/issues/<n>/dependencies/blocked_by" --jq '.[] | "#\(.number) \(.state) \(.title)"'
gh api "repos/$R/issues/<n>/sub_issues" --jq '.[] | "#\(.number) \(.state) \(.title)"'
# Tasks not published yet
grep -lE '^- status: (open|in_progress|blocked)$' tasks/details/*.md
```

Past 100 open issues, add `&page=2` and so on.

**Otherwise** (the file index): open rows are the `[ ]` and `[~]` lines of
`tasks/todo.md` and of the plan files.

```bash
grep -nE '^[[:space:]]*(- )?\[[ ~]\]' tasks/todo.md tasks/plans/*.md
```

One task's full record: `python3 <jplugin root>/skills/task-registry/scripts/task-registry.py show <task-id>`.

## Credentials

Never in this file, and no shipped provider needs one here. GitHub uses whatever
`gh api user` succeeds with; the local Markdown store has no credential at all. A
tracker added later reads its own from the environment, never from this file.

## Naming conventions

Adapt these examples to the repository's existing issue corpus:

- Title: `<PLAN-ID>: <lowercase deliverable phrase>`; use a work-type prefix
  such as `E2E:` or `Unit tests:` when verification is the deliverable, and a
  plain sentence when there is no parent plan.
- Never publish raw plan text. The `->` implementation clause belongs in the
  issue body, not its title.
- Labels: choose exactly one `area/*`, one priority tier, and one kind when the
  repository maps those vocabularies. Keep verification-work labels consistent
  with the repository's established convention.
