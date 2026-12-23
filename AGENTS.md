# jplugin-agentic-development — Agent Instructions

<!-- jplugin-agentic-development:begin -->
## Session Start Checklist

1. Note the learning-store counts in the session banner. When a task touches a known area, grep `tasks/solutions/` frontmatter (`problem_type`, `module`, `tags`) — never bulk-load the store. Consult `tasks/concepts.md` for project terms you do not recognise and use its vocabulary when naming things.
2. Check in-progress work as `docs/task-tracking.md` § *Reading work* says.

## Workflow: PRD → Plan → Build → Wrap Up

Interactive work starts with `/go <goal>`: it picks one lane from the shared lane catalogue (`task-registry lanes`), prints a `[ROUTE]` line, and runs the steps below through the skills that own them.

1. **PRD** (greenfield only) — `/prd` writes `specs/prd-<name>.md`, `tasks/backlog.md`, `tasks/project-context.md`.
2. **Specify** — every non-trivial feature gets `specs/<feature>.md` (Behavior / Inputs / Outputs / Edge Cases / Decisions / Acceptance Criteria / Implementation Paths) through `/plan`, or `/system-design-planning` when the change crosses a component boundary, changes a persisted data model, or changes an external contract — its `/grilling` interview is mandatory at that bar, minus what is already settled. Optional precursors `/grill-me` (stateless, writes nothing) and `/brainstorm` (divergent exploration; its spec carries § Decisions) settle decisions that carry forward: `/plan` prints `DECISIONS CARRIED: <n> from <spec path | conversation>` and asks only the `open` rows and the gaps. Before asking approval of any spec, however written, run `/visual-plan`. A small, reversible change that crosses no boundary, data model or contract needs no spec: state its decisions, edit, grep for the old string, run affected tests, then `/quality-gate` and `/wrap-up-session`; a trivial no-PR edit (rename, typo) skips both. Unsure, unattended, or a crossing found mid-edit: take the spec route.
3. **Slice (hard gate)** — the planner invokes `/slice`, which sizes the spec into session-sized slices, writes § Build Order and the plan block in `tasks/plans/<feature>.md` (one header row under each `### Slice n/N` heading) and prints the build prompt. The planning session ends with `Spec and plan are ready to be built. Start a fresh session with this prompt:` — it never builds and never files. Change requests are applied in place: edit the spec, re-run `/slice`. `/auto-push` (behind its own `y`), `/yolo` (unattended) and an unattended lane run (a routine with no owning skill — `improve`, `refactor`, `babysit`; `<jplugin root>/skills/wrap-up-session/references/routines.md` § *Crossing the plan handover*) are the three named exceptions that build in the planning session.
4. **Build (fresh session)** — `/build` runs the plan autonomously in the session the build prompt starts. Pre-flight upserts the feature issue once (`upsert <id>` with the id `slice.py link` printed, only for an unlinked feature row) — the build prompt is the authorization the planning session did not have; `slice.py ready` names the slices whose blockers are done; the build session implements a slice itself and delegates only when that buys something — disjoint ready slices run in parallel, each agent editing only its slice's Surface, or a slice would crowd the session's context (`/build` § *Who implements a slice*). Every acceptance criterion needs a passing test by slice close; only the ones `/slice` marks `Test first` are written test-first. Every slice closes with the affected-test command, a surface check and a `> Handover:` blockquote under its heading — what landed, what the next slice must not re-derive. `/quality-gate` on the changed files when the tasks are done; every acceptance criterion validated; no prompts between tasks. The full suite runs up to twice in a solo session — `/build`'s baseline and `/wrap-up-session` § *Full suite* — both through `<jplugin root>/skills/build/scripts/cached-suite.sh`; run affected and targeted tests through the same wrapper and wait for each once (`<jplugin root>/references/waiting.md`). A project declares both below the end marker as `Full suite: <command>` and `Affected tests: <command with {base}>`, and may declare `Lint: <command>` and `Typecheck: <command>`, which `/build` runs once before the gate; with no suite line, the skills use the runner they discover and the test files covering the changed paths.
5. **Wrap up** — "wrap up" means `/wrap-up-session`, never the app's end-of-turn summary tool. After a correction, capture the root cause in `tasks/solutions/` (`/debug` or `/learn`); at session end run `/wrap-up-session` to sync learnings, run tests, and push.

**Worker batches.** Set the same `JPLUGIN_BATCH_ID` for every worker. Workers
skip the build baseline, verify affected tests and keep their PRs draft. The
coordinator closes the batch with one combined full suite before publishing
the integration branch and marking its PRs ready. See
`/wrap-up-session`'s `references/batch-close.md` for the close command
and how to narrow a red run by branch.

## Review Gate Taxonomy

```
Layer 1 — Per-task in /build       spec compliance check (inline) + tests pass
Layer 2 — Post-build quality-gate  one fresh-context reviewer · six lenses · tie-break on disputes
Layer 3 — Pre-push in /wrap-up     quality receipt check (re-enter the gate on a stale diff), full suite, closure loop
```

Every finding any layer emits carries the four axes of the *Finding Model* — `severity`, `confidence`, `autofix_class`, `owner` — and is auto-applied only when `gated_auto` at `confidence >= 75`; the emission format, anchors and gates are `<jplugin root>/references/finding-model.md`, and agreement between reviewers promotes nothing. Every reviewer dispatch carries the seven items of `<jplugin root>/references/review-dispatch-contract.md` § *The seven items*, stating `deferrals: none` and `no spec — <reason>` when an item is empty, and shares intent while withholding conclusions; a fork is never a reviewer.

## Core Principles

**Never Guess — Verify.** Read before editing. Check that files exist. Validate from actual content.

**Code Graph.** Optional: the measured Claude Code routing/hint treatment showed no lift on 2026-11-16 ([results](tasks/eval-results/code-graph/2026-11-16/results.md)). Use an existing, fresh per-project graph (`graphify-out/graph.json`) when helpful. Bound graph navigation calls with `timeout 20`; a missing, stale, broken, timed-out or empty graph result falls back to Grep, Glob and Read.

**Design standards.** Code is reviewed against Clean Code, SOLID and APOSD. The rules live where `/quality-gate` checks them: `<jplugin root>/skills/quality-gate/references/lens-structure.md` and `lens-design.md`.

**Observability Discipline.** Recurring jobs (cron, smoke tests, health checks) report failure only: success is silent (exit 0, no log line); failure is loud (structured error, actionable context, non-zero exit).

**Ownership.** You own the code you work in: improve it as you go, and keep review easy (§ *Changing Code*).

**No Silent Failures.** Explicit errors only. No `except: pass`. No fallback values that hide a broken assumption.

**File & Git Hygiene.** Prefer editing existing files. Never skip git hooks. Atomic, descriptive commits.

## Quality Gate

Before marking any task complete, confirm:
- All relevant tests pass, and every acceptance criterion has a test that exercises it
- Every user-facing acceptance criterion has an e2e walkthrough in `tasks/e2e-log.md` (`/verify-evidence --scope e2e`)
- No linting or type errors
- Code passes the `/quality-gate` review — its structure lens (Clean Code and SOLID), its design lens, and its security lens — and introduces no security vulnerability

## Key Directories

```
<jplugin root>/            → The install, not the project: skills/, references/, hooks/, git-hooks/
specs/                     → Feature specifications
tasks/todo.md              → Task index file (local provider; a declared GitHub provider uses its issues)
tasks/backlog.md           → Ordered work items (from /prd)
tasks/project-context.md   → Compressed agent briefing (auto-generated)
tasks/solutions/           → Typed learning store: one doc per learning, grep-first retrieval (schema in its README.md)
tasks/history.md           → Session narrative log (what happened, not learnings)
tasks/concepts.md          → Concept glossary: project vocabulary (bootstrapped by /memory-maintain, accreted by /learn)
tasks/checkpoint.md        → Session snapshots
```

## Agents

One focused task per sub-agent. A dispatch is a general agent at a tier whose prompt names the skill to run or the brief file to follow; the briefs, the tiers — Planner `opus`, Builder and Reviewer `sonnet`, Scout `haiku`, and *Ceiling*, which inherits the session model (the adversarial review with a planner floor) — and the agent each harness dispatches for a tier are `<jplugin root>/references/model-routing.md`. On Claude Code pass `model` explicitly for the Planner, Builder, Reviewer and Scout tiers and pass **nothing** for Ceiling; on Pi pass no per-call model params for routine routing, `subagents.agentOverrides` resolves them (exceptions: `<jplugin root>/references/model-routing.md` § *Rules*).

## Task Tracking

The task index is an **index**, not the detailed source of truth: one row per task — status box, title, stable ID, provider link, one-line summary, optional dependency marker. It lives in `tasks/todo.md` and the plan files, or, when the configuration declares `provider = github`, in the repository's issues, with unpublished tasks as `tasks/details/<id>.md` files; read it as the tracker doc's § *Reading work* says, either way. Acceptance criteria, discussion and evidence live in the external ticket or the linked spec, read one task at a time through `/task-registry show <task-id>`.

The configuration contract is `docs/task-tracking.md`, or wherever a `Task tracking instructions: <path>` line below the end marker of this file points; start from `/task-registry`'s `templates/task-tracking.md`. A pointer whose target is missing is refused, never read as "no configuration". Provider resolution — an explicit `provider =`, else GitHub when a GitHub remote and an authenticated `gh` both exist, else local Markdown — and the search order are `<jplugin root>/skills/task-registry/references/configuration.md` § *Discovery and selection*.

**No skill writes to a tracker directly.** `/plan`, `/build`, `/verify-evidence`, `/quality-gate` and `/wrap-up-session` write to the tracker only through `/task-registry`; reads follow the tracker doc's § *Reading work*. External task creation and status changes require explicit authorization unless the project's configuration enables them.

## Code Economy

A generation-time gate that runs before you write code — the cheapest line to review is the one never written. Walk the hierarchy top to bottom and stop at the first rung that applies:

1. **Necessity (YAGNI)** — skip speculative abstractions, one-setting knobs, features no AC asks for.
2. **Existing code** — a helper, type or pattern already in this repo; re-implementing what lives a few files over is the commonest slop.
3. **Standard library** — before a hand-rolled equivalent.
4. **Native platform** — the OS, browser or runtime primitive (`<input type="date">` over a date-picker dependency).
5. **Existing dependency** — before adding a new one; never add a dependency for what 1–4 cover.
6. **One line** — if a correct one-liner exists, write it.
7. **Minimal viable code** — only then the least code that satisfies the AC.

Understand first: trace the real flow through every file the change touches before picking a rung — the smallest change in the wrong place is a second bug. Fix the root cause, not the symptom: check every caller of the function you touch, because one guard in the shared function beats one per caller. Tiebreak on correctness: at equal line count take the option that handles the edge cases. Never on the chopping block — security, accessibility, trust-boundary validation, error handling that prevents data loss, and anything the user explicitly asked for. Mark a deliberate minimal solution with a `TODO(shortcut):` comment naming the limit and the upgrade path; `/quality-gate` preserves the marker.

## Changing Code

You are the owner and long-term maintainer of this codebase, and its design is up to you. Improve the code you touch: merge the duplication you would otherwise add to, fix a nearby bug you find, restructure when the current shape makes the change awkward. A problem you find and do not fix goes in the summary. Two habits keep that reviewable:

- **Unrelated work goes in its own commit** — or its own PR when it is large — so each change can be reviewed and reverted on its own.
- **The summary lists every change beyond the request**, small ones included: a renamed helper, deleted dead code, a test or doc you added, and above all any change in how an existing feature behaves. Closing summaries tend to drop the small ones, and reviewers read the summary first.

Follow the surrounding file's naming, error handling and comment density unless improving them is the point, and remove what your change left unused.

A project's own conventions, the ones no linter checks, are in `docs/conventions.md`: read the entries for the area you change.

## Ambiguity Protocol

When a sub-agent or `/build` hits **genuine semantic ambiguity** — a question whose answer changes the implementation, not a style choice or something one more file answers — it picks one option, proceeds, and emits a single parseable line:

```
[AMBIGUITY] <one-sentence description> | options: A) <option> B) <option> [C) ...] | picked: <letter> | reason: <one sentence>
```

`/build` collects every line and surfaces the batch to the user before `/quality-gate`. Use sparingly; when unsure whether a question qualifies, do not emit and note the assumption in the turn summary instead.

## Large-Artifact Handoff

Hand a large artifact (logs, command output, generated files, long diffs) to a sub-agent or the next context the same way every time: truncate with a pointer. Persist the full artifact to a file (`tasks/<name>-<sha>.log`, gitignored if transient), pass only the last 500 lines plus the path, and say the truncation happened. Bound what enters a context window at the source instead of compacting it afterwards.

## Skills

Skills are discovered from `SKILL.md` frontmatter; the README skills table is the one human catalog. On Claude Code they are the `jplugin` plugin: `/name` here is typed `/jplugin:name`; Pi and Codex use `/name`. Harness files come from the install: `<this skill>` is a skill's loaded directory, `<jplugin root>` two levels up (every dispatch brief states it); commands use absolute paths.
<!-- jplugin-agentic-development:end -->

## Project-Specific Rules

> Team-shared rules for this repository. `/sync` replaces only the block above; everything
> below the end marker is yours. Personal overrides go in `CLAUDE.local.md` (Claude Code,
> gitignored) or `~/.pi/agent/AGENTS.md` (Pi).

### Task Tracking

Task tracking instructions: docs/task-tracking.md

### Test Commands

Full suite: bash tests/run.sh
Affected tests: bash tests/affected.sh --run {base}
Expected failures: tests/expected-failures.txt
Protected paths: tests/run.sh tests/affected.sh tests/lib.sh
Docs only: README.md docs/** specs/**

### Code Graph

The optional graph covers the Python scripts under `.agents/skills/*/scripts/`.
Build or refresh it with `graphify update .`; `graphify-out/` stays gitignored
because the generated graph belongs to this clone.

## Deployment Targets (placeholder — run /setup-deployment to populate)

> This template repository has no deployment targets. The heading above is deliberately
> **not** the literal `## Deployment Targets`, so `/verify-deployment` and the session
> banner skip this repository silently. Downstream projects run `/setup-deployment`,
> which writes a real `## Deployment Targets` section below the end marker (matched by
> `^## Deployment Targets[[:space:]]*$`); the routing-table schema is in
> `.claude/deployments/README.md` § Routing Table Schema.