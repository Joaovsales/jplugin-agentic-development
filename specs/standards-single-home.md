---
implementation_paths:
  - AGENTS.md
  - README.md
  - PI_SETUP.md
  - project-template/docs/conventions.md
  - mods/session-viz/hooks/dispatch.tsx
  - .agents/references/model-routing.md
  - .agents/skills/quality-gate/references/lens-structure.md
  - .agents/skills/quality-gate/references/lens-design.md
  - .agents/skills/quality-gate/references/reviewer.md
  - .agents/skills/tdd/SKILL.md
  - .agents/skills/task-registry/scripts/registry/providers/base.py
  - .agents/skills/task-registry/scripts/registry/providers/__init__.py
  - .agents/skills/prd/SKILL.md
  - .agents/skills/plan/SKILL.md
  - .agents/skills/build/SKILL.md
  - .agents/skills/build/references/harness-dispatch.md
  - .agents/skills/build/references/delegated-slice.md
  - .agents/skills/wrap-up-session/SKILL.md
  - .agents/skills/debug/SKILL.md
  - .agents/skills/refresh/SKILL.md
  - .agents/skills/yolo/SKILL.md
  - .agents/skills/auto-push/SKILL.md
  - tests/test-standards-single-home.sh
  - tests/test-doc-conventions.sh
  - tests/test-model-tiers.sh
---

# Spec: One home for each standard

> Review: run 1 · 16 findings — 15 applied, 0 declined, 1 open · spec eb36136c251e · standards-single-home.review.md

## Summary

Each standard an agent works to is written in one place, and that place is where
it is checked. Design standards live in the `/quality-gate` lenses, a project's
own conventions live in `docs/conventions.md`, and model routing lives in
`references/model-routing.md`. Jplugin ships no rules file per language. This
change builds after `specs/slice-close-checks.md` merges and before
`specs/lean-build-skill.md`.

## Behavior

### Design standards

Clean Code, SOLID and APOSD are stated in the two `/quality-gate` lens files,
`lens-structure.md` and `lens-design.md`, where the reviewer checks finished
work against them. Today the `AGENTS.md` managed block also states them in three
Core Principles entries (**Clean Code**, **APOSD Design**, **SOLID**), which
load in every session of every project.

Those three entries become one, labelled **Design standards**. It says that
code is reviewed against Clean Code, SOLID and APOSD and names the two lens
files as `<jplugin root>/skills/quality-gate/references/lens-structure.md` and
`lens-design.md`. The `<jplugin root>` form is required because the block ships
to projects where the skills are an installed plugin. `/tdd`'s refactor step
cites the same two files in place of `AGENTS.md`. The two code comments that
cite `AGENTS.md § *SOLID*` cite `lens-structure.md` § *SOLID*. The rest of Core
Principles, Code Economy and Changing Code are unchanged, because nothing else
states them.

No rule is lost. This is every rule the three entries state, and its home:

| Rule in the managed block today | Home after this change |
|---|---|
| A function doing several unrelated jobs is split by job, never by line count or into helpers that only shorten it | `lens-structure.md` § Clean code, already there |
| A long parameter list signals a shallow interface; fix the interface | `lens-structure.md` § Clean code, already there |
| One abstraction level per function | `lens-structure.md` § Clean code, added |
| Meaningful names | `lens-structure.md` § Clean code, already there |
| DRY | `lens-structure.md` § Code reuse, already there |
| KISS | `lens-structure.md` § Unnecessary complexity, already there |
| Single responsibility | `lens-structure.md` § SOLID, already there |
| Open/closed through a strategy or registry | `lens-structure.md` § SOLID, already there |
| Liskov substitution | `lens-structure.md` § SOLID, added |
| Small interfaces | `lens-structure.md` § SOLID, added |
| Injected dependencies | `lens-structure.md` § SOLID, already there |
| Hide information behind simple interfaces | `lens-design.md` item 2, already there |
| Pull complexity downward | `lens-design.md` item 3, already there |
| Deep modules over shallow ones | `lens-design.md` item 1, already there |
| General-purpose over special-case when it costs no complexity | `lens-design.md`, added |
| Define errors out of existence | `lens-design.md` item 8, already there |

Each added rule is written the way its neighbours are: the defect, an arrow, the
fix or `flag`.

### Project conventions

A project keeps the conventions a tool cannot check in `docs/conventions.md`:
choices a newcomer to the codebase would get wrong, such as which error type
crosses an API boundary. Formatting, import order and typing rules do not go
there; they go in the linter and type-checker configuration
(`specs/slice-close-checks.md`).

`project-template/docs/conventions.md` ships as an empty template. It holds a
title, two sentences on what belongs in the file, and the entry format inside an
HTML comment:

```markdown
<!-- One line per convention, under a heading that names the area:
- <the rule, in one sentence> — <why, in one clause>
-->
```

An entry is a `- ` list item outside an HTML comment. The template has none.

`git scaffold` copies the template into a project. An existing project gets the
file by re-running `install.sh`, which refreshes the installed copy of
`project-template/`, and then `git scaffold`, which only ever adds files. The
README says so where it describes the scaffold.

The managed block names `docs/conventions.md` in one line, so a builder opens it
when working in an area it covers. The `/quality-gate` reviewer brief
(`reviewer.md`) tells the reviewer to read the file when it exists and has
entries:

- Changed code that breaks an entry is a finding, tagged `(lens: structure)`.
- Where an entry and a lens item disagree, the entry wins and the lens item is
  not reported.
- A missing file, or a file with no entries, changes nothing and is not
  mentioned in the review.

The `[CONVENTIONS]` section of `tasks/project-context.md` is retired. `/prd` no
longer writes it, `/build` and `/wrap-up-session` no longer name it, and `/plan`
and `/build` no longer describe the project context as holding conventions.

### Model routing

`/build` today opens with a `Model Routing` section and closes with a `Claude
Code Enhancements` section. Both are removed, and their content goes to these
homes:

| Content in `/build` today | Home after this change |
|---|---|
| "Tiers are a cost policy: run each job on the cheapest tier that does it well…" | `model-routing.md` § *Tiers* |
| The **When a fix fails twice** paragraph, whole: stop repeating the fix, state what was tried, escalate one tier or ask the user, the three cases where asking replaces escalating, the rule that a third attempt never runs on the model that failed twice, the `fix failed twice:` line an escalated brief starts with, and `/refresh` before escalating | a new `model-routing.md` § *When a fix fails twice* |
| Ceiling-tier dispatches take no `model`; the adversarial review's planner floor | deleted from `/build`; `model-routing.md` § *Ceiling* and § *Floors* already state it |
| "Disjoint slices dispatch in parallel: multiple Agent tool calls in one message" | one sentence in `/build` § *Parallel Dispatch Assessment* |
| The pointer to `references/harness-dispatch.md` § *Pi Dispatch* and § *Codex Dispatch* | one sentence in `/build` § *Parallel Dispatch Assessment* |

`model-routing.md` § *Floors* keeps the definition of `ceiling (builder floor)`
and cites the new section in its own file, so the rule is stated once.

Every citation of `/build` § *When a fix fails twice* becomes a citation of
`model-routing.md` § *When a fix fails twice*: in `model-routing.md` itself,
`/debug` (whose own section of that name keeps its name), `/refresh`, `/yolo`,
`/auto-push`, `harness-dispatch.md`, `PI_SETUP.md`, and the comment in
`mods/session-viz/hooks/dispatch.tsx`. `/build` Step 3 and the delegated-slice
brief keep their sentences that apply the rule, and cite it there too. The
headings in `harness-dispatch.md` keep their names.

## Inputs

- `docs/conventions.md` in the project, when it exists.

## Outputs

- A shorter `AGENTS.md` managed block, synced into every project by `/sync`.
  The block shrinks: three entries become one and one line is added.
- `project-template/docs/conventions.md`.
- A `/build` skill with no routing section.

## Edge Cases

- **A project-context file that still has `[CONVENTIONS]`.** No skill names the
  section any more. Its entries are moved to `docs/conventions.md` by whoever
  next edits them; no migration runs.
- **A rule found in neither lens while building.** It is added to the lens it
  belongs to, not dropped, and the build report names it.
- **The lens files and the reviewer brief feed the quality receipt's policy
  hash.** A receipt written before this change is stale after it, which is the
  existing behaviour for any change to those files.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Does Jplugin ship a rules file per language? | No | user | The benchmarks ship none; linters enforce style and the model already writes idiomatic code |
| 2 | Where do Clean Code, SOLID and APOSD live? | Only in the `/quality-gate` lens files | user | The gate checks finished work; the always-loaded copy costs tokens in every session |
| 3 | Where do project conventions live? | `docs/conventions.md`, read by the reviewer | user | One project-owned file, portable across Claude Code, Pi and Codex |
| 4 | Is the conventions file created empty or on first use? | Shipped as an empty template in `project-template/` | user | Joao wants the file present so there is an obvious place to write |
| 5 | Does the template carry per-stack headings? | No. It shows the entry format in a comment and leaves headings to the project | assumed | A Python or TypeScript heading in a project that uses neither is noise |
| 6 | Does this repository get its own `docs/conventions.md`? | No | assumed | The scaffold adds the file when wanted |
| 7 | Does model routing stay in `/build`? | No. It moves to `references/model-routing.md`, including the failed-twice rule | user | That file is already the one routing table, and `/debug` needs the same rule |
| 8 | Are the routing sections of `/plan` and other skills trimmed here? | No | assumed | The request was about `/build`; the others are a follow-up |
| 9 | Do path-scoped `.claude/rules/` files get support? | No | assumed | They work only on Claude Code; a project can add them without Jplugin's help |
| 10 | Which lens tags a broken convention? | `structure` | assumed | The reviewer's output contract allows five tags, and a convention is a rule about how code is written |
| 11 | Does the reviewer suggest moving a lintable convention into the linter? | No | assumed | The file is outside the diff, and a fresh reviewer would repeat the suggestion on every run |
| RV1-4 | How does `docs/conventions.md` relate to the learning store's `convention` track (`tasks/solutions/conventions/`), which `/learn` already writes? | B) keep `docs/conventions.md` as written and state the boundary. The template's text on what belongs in the file ends with one sentence: the file holds the standing one-line rules the reviewer enforces, and the account behind a lesson stays in the learning store (`tasks/solutions/`). The reviewer does not read the learning store, `/learn` does not write `docs/conventions.md`, and the `convention` track is unchanged | user | Joao chose the template on 2026-12-21; review run 1, finding 4 |

## Acceptance Criteria

- AC1: The `AGENTS.md` managed block has one **Design standards** entry in place of **Clean Code**, **APOSD Design** and **SOLID**, the entry names both lens files by their `<jplugin root>` paths, and every rule in the Behavior table is present in the lens file the table names.
- AC2: `/tdd`'s refactor step and the two provider comments cite the lens files, not `AGENTS.md`.
- AC3: `project-template/docs/conventions.md` exists, states what belongs in it, shows the entry format inside an HTML comment, and has no `- ` list item outside a comment.
- AC4: The managed block names `docs/conventions.md` in one line, and `reviewer.md` tells the reviewer to read it when it has entries, to report a broken entry under `(lens: structure)`, to let an entry override a lens item, and to say nothing when the file is missing or has no entries.
- AC5: `[CONVENTIONS]` appears in no skill, and `/plan` and `/build` no longer describe `tasks/project-context.md` as holding conventions.
- AC6: `/build` has no `Model Routing` and no `Claude Code Enhancements` section and keeps the one-message dispatch sentence and the Pi and Codex pointer under *Parallel Dispatch Assessment*; `model-routing.md` has a § *When a fix fails twice* that holds the whole rule and § *Tiers* holds the cost-policy sentence; no file cites `/build` for that rule.

## Implementation Paths

- `AGENTS.md` — the managed block: the Design standards entry and the conventions line.
- `README.md` — its one-line description of the managed block, and the scaffold section.
- `PI_SETUP.md` — its citation of the failed-twice rule.
- `project-template/docs/conventions.md` — the empty template.
- `mods/session-viz/hooks/dispatch.tsx` — the comment that cites the failed-twice rule.
- `.agents/references/model-routing.md` — gains § *When a fix fails twice* and the cost-policy sentence.
- `.agents/skills/quality-gate/references/lens-structure.md`, `lens-design.md` — the added rules.
- `.agents/skills/quality-gate/references/reviewer.md` — the conventions rule.
- `.agents/skills/tdd/SKILL.md` — the refactor step's citation.
- `.agents/skills/task-registry/scripts/registry/providers/base.py`, `providers/__init__.py` — one comment each.
- `.agents/skills/prd/SKILL.md`, `.agents/skills/plan/SKILL.md`, `.agents/skills/wrap-up-session/SKILL.md` — the retired `[CONVENTIONS]` section.
- `.agents/skills/build/SKILL.md`, `.agents/skills/build/references/harness-dispatch.md`, `.agents/skills/build/references/delegated-slice.md` — routing text and citations.
- `.agents/skills/debug/SKILL.md`, `.agents/skills/refresh/SKILL.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md` — citations of the failed-twice rule.
- `tests/test-standards-single-home.sh` — the new assertions for AC1 to AC6.
- `tests/test-doc-conventions.sh`, `tests/test-model-tiers.sh` — existing assertions that pin the wording this spec moves.

## Build Order

Sizing: 4 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 4: 13 files, because every citation of the failed-twice rule moves with the rule; slices 1 to 3 pair prose with the tests that pin it and touch more than two systems; slice 1 has 9 files because each rule's old and new home change together.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Design standards in the lenses | the managed block has one Design standards entry, every rule it stated is in a lens file, and `/tdd` and the provider comments cite the lenses | `AGENTS.md`, `README.md`, `.agents/skills/quality-gate/references/lens-structure.md`, `.agents/skills/quality-gate/references/lens-design.md`, `.agents/skills/tdd/SKILL.md`, `.agents/skills/task-registry/scripts/registry/providers/base.py`, `.agents/skills/task-registry/scripts/registry/providers/__init__.py`, `tests/test-standards-single-home.sh`, `tests/test-doc-conventions.sh` | — | 1, 2 | `bash tests/test-standards-single-home.sh && bash tests/test-doc-conventions.sh && bash tests/test-instruction-budget.sh && bash tests/test-citations.sh` | 9 files · 7 systems · 2 ACs |
| 2 | Conventions file | `project-template/docs/conventions.md` ships empty, the managed block names `docs/conventions.md`, and the reviewer brief reads it | `project-template/docs/conventions.md`, `AGENTS.md`, `README.md`, `.agents/skills/quality-gate/references/reviewer.md`, `tests/test-standards-single-home.sh`, `tests/test-doc-conventions.sh` | 1 | 3, 4 | `bash tests/test-standards-single-home.sh && bash tests/test-doc-conventions.sh && bash tests/test-instruction-budget.sh` | 6 files · 6 systems · 2 ACs |
| 3 | Retire the conventions section | no skill names the `[CONVENTIONS]` section or describes the project context as holding conventions | `.agents/skills/prd/SKILL.md`, `.agents/skills/plan/SKILL.md`, `.agents/skills/build/SKILL.md`, `.agents/skills/wrap-up-session/SKILL.md`, `tests/test-standards-single-home.sh`, `tests/test-doc-conventions.sh` | 2 | 5 | `bash tests/test-standards-single-home.sh && bash tests/test-doc-conventions.sh` | 6 files · 6 systems · 1 AC |
| 4 | Routing out of build | `/build` has no routing section, `model-routing.md` holds the failed-twice rule and the cost-policy sentence, and every citation points there | `.agents/skills/build/SKILL.md`, `.agents/references/model-routing.md`, `.agents/skills/build/references/harness-dispatch.md`, `.agents/skills/build/references/delegated-slice.md`, `.agents/skills/debug/SKILL.md`, `.agents/skills/refresh/SKILL.md`, `.agents/skills/yolo/SKILL.md`, `.agents/skills/auto-push/SKILL.md`, `PI_SETUP.md`, `mods/session-viz/hooks/dispatch.tsx`, `tests/test-standards-single-home.sh`, `tests/test-model-tiers.sh`, `tests/test-doc-conventions.sh` | 3 | 6 | `bash tests/test-standards-single-home.sh && bash tests/test-model-tiers.sh && bash tests/test-doc-conventions.sh && bash tests/test-citations.sh` | 13 files · 10 systems · 1 AC |


Build prompt:

```
Invoke `/build` for `specs/standards-single-home.md`.
Plan: `## Plan: standards-single-home` in `tasks/plans/standards-single-home.md`, 4 slices, ready set 1.
Files: AGENTS.md, README.md, PI_SETUP.md, project-template/docs/conventions.md, mods/session-viz/hooks/dispatch.tsx, .agents/references/model-routing.md, .agents/skills/quality-gate/references/lens-structure.md, .agents/skills/quality-gate/references/lens-design.md, .agents/skills/quality-gate/references/reviewer.md, .agents/skills/tdd/SKILL.md, .agents/skills/task-registry/scripts/registry/providers/base.py, .agents/skills/task-registry/scripts/registry/providers/__init__.py, .agents/skills/prd/SKILL.md, .agents/skills/plan/SKILL.md, .agents/skills/build/SKILL.md, .agents/skills/build/references/harness-dispatch.md, .agents/skills/build/references/delegated-slice.md, .agents/skills/wrap-up-session/SKILL.md, .agents/skills/debug/SKILL.md, .agents/skills/refresh/SKILL.md, .agents/skills/yolo/SKILL.md, .agents/skills/auto-push/SKILL.md, tests/test-standards-single-home.sh, tests/test-doc-conventions.sh, tests/test-model-tiers.sh.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: 
- No rule is dropped: the Behavior table names the home of every rule that leaves `AGENTS.md`.
- The conventions template has no entry and no per-stack heading (decisions 4, 5).
- The conventions template states the boundary with the learning store in one sentence, and `/learn` and the `convention` track are not changed (decision RV1-4).
- The failed-twice paragraph moves whole, and the `fix failed twice:` marker text is unchanged, because `mods/session-viz` matches on it.
- Routing sections of skills other than `/build` are left alone (decision 8).
- An assertion that pins moved wording is rewritten to pin its new home; none is loosened to pass.
```
