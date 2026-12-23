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

; Scheduled routines may publish directly. The operator separately opts this
; host into trusting project policy with TASK_REGISTRY_TRUSTED_CONFIG=1.
require_write_approval = false

; ---------------------------------------------------------------------------
; Selection and routing. The label vocabulary below is the one this repository's
; issues actually carry; `kind_precedence` and `[routines.selectors]` are the
; shipped defaults, restated so a vocabulary change is a one-file edit here
; rather than a code edit.
[routines]
claim_label = in-progress
escalation_label = needs-investigation
kind_precedence = bug, design-decision, simplify, tech-debt, enhancement, documentation

[routines.selectors]
plan = design-decision
fix = bug, tech-debt
improve = enhancement, documentation
simplify = simplify

; What each routine RUNS. Replaces wholesale, so every selected routine needs a
; chain here. `build` carries one though it is deferred (#97/#98), so
; `task-registry workflow <ref>` can answer "this routine owns your issue and is
; not runnable yet" instead of "no routine owns it" — a different fact, and one
; that should not send a correctly labelled issue back to triage.
[routines.skills]
plan = /plan, /wrap-up-session
fix = /debug, /quality-gate, /wrap-up-session
improve = /plan, /build, /quality-gate, /wrap-up-session
simplify = /make-it-simpler, /quality-gate, /wrap-up-session
build = /build, /quality-gate, /wrap-up-session
```

To defer issues from every consumer routine, add `exclude_labels = parked, deferred`
under `[routines]` and apply either label to the issues you want to hold. Label
matching is case-insensitive. An omitted or blank list leaves this filter off.

GitHub claims always keep the configured claim label. Native status mirroring is
opt-in: add `mirror_claim_status = true` under `[routines]` to enable it; an
absent or false value makes no status-mirroring reads or writes. When enabled,
claims set native issue status to `In progress` when the repository supports
GitHub's issue-status preview. A 200 response with a null status is a non-fatal
unsupported-preview skip. Retries repair queue or missing status, preserve `In
review` and later states, and leave closed issues unchanged. This status switch
does not control optional run attribution: a matching GitHub Actions run can
still be linked in a comment when the complete comment history and authenticated
author can be verified and the Actions context contains the exact canonical
`GITHUB_SERVER_URL=https://github.com` plus an ASCII decimal run ID. Malformed
or mismatched Actions context is skipped silently; once the context is valid,
unavailable or incomplete comment history and unverified authenticated
identity skip attribution with a warning. Attribution is sent explicitly to the
verified provider host from the loaded issue URL. Serial retries deduplicate by
run and author only while the exact marker line and generated standalone run
URL line remain intact; added notes elsewhere are allowed. Reformatting or
replacing a managed line with Markdown is outside the retry guarantee.
Concurrent invocations can both read before either posts and create duplicate
comments. A fresh status read that finds
the issue closed suppresses attribution; a status API error does not. Local
providers and dry runs do not write to GitHub.

Status reads and writes use REST API version `2026-03-10`; GitHub documents issue
statuses as a public preview. The API does not support conditional headers on
PATCH, so a concurrent close or later-status change after the final GET can
still race with the status write. The implementation skips issues already
closed at that GET and only writes from missing, Backlog or Todo. See [Update an
issue](https://docs.github.com/en/rest/issues/issues?apiVersion=2026-03-10) and
[REST API best practices](https://docs.github.com/en/rest/using-the-rest-api/best-practices-for-using-the-rest-api).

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
