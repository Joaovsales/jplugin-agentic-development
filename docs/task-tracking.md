# Task tracking

> This project's configuration contract, read by `/task-registry`. Declared from
> `AGENTS.md` below the managed block's end marker — never inside the block,
> which `/sync` replaces wholesale. `docs/` is outside every syncable root, so
> what is chosen here survives a template update.
>
> Only the keys this project actually decides are listed. Everything omitted
> takes the shipped default; start from
> `.agents/skills/task-registry/templates/task-tracking.md` for the full
> annotated set.

```ini
[tracker]
provider = github
repository = Joaovsales/jplugin-agentic-development

; Unattended runs (a sweep filing what it found) may publish directly. The
; operator separately opts this host into trusting project policy with
; TASK_REGISTRY_TRUSTED_CONFIG=1.
require_write_approval = false
```

## Reading work

Read open work with plain `gh api` calls; no script stands in between. They are
REST on purpose: `gh issue list` and `gh issue view` go through GraphQL, which
some sessions refuse. The issues endpoint returns pull requests too, so the
list drops them.

```bash
R=Joaovsales/jplugin-agentic-development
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

## Credentials

None are read from this file. GitHub uses whatever credential `gh api user` succeeds with.
