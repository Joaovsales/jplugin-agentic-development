---
implementation_paths:
  - .agents/skills/tidy/SKILL.md
  - .agents/skills/wrap-up-session/references/routines.md
  - .agents/skills/wrap-up-session/references/routine-prompts/tidy.md
  - .agents/skills/task-registry/lanes/tidy.md
  - tests/test-doc-conventions.sh
---

# Spec: simplify — citation-drift in .agents/skills/wrap-up-session/references/routines.md

> Origin: #437 (`/make-it-simpler --unattended`, the `simplify` routine, 2026-12-12) · Signal: `citation-drift` · Class: minor · Review status: **built** 2026-12-12

## Behavior

Callers cite `/tidy`'s check table as `/tidy` § *1–11. The checks*, so the
citation carries the heading's step range. `specs/diagram-skill.md` AC13
already cites it as `/tidy` § The checks, and that citation resolves to nothing.
A range in a heading goes stale when a check is added: it read `1–9` before
`shortcuts` and `tools` were added. After this change the heading is a name
only (`### The checks`, with its sibling `### Preconditions`), and every caller
cites it by that name. `/tidy` behaves the same as before.

## Inputs

- `.agents/skills/tidy/SKILL.md:62,85` — `### 0. Preconditions`, `### 1–11. The checks`.
- The three citers: `wrap-up-session/references/routines.md:423`, `wrap-up-session/references/routine-prompts/tidy.md:13`, `task-registry/lanes/tidy.md:10`.
- `tests/test-doc-conventions.sh:215` — the awk that reads the check table by its heading.

## Outputs

- Two headings renamed; three citations repointed; one test pattern repointed. No line is added or removed.

## Edge Cases

- **The sibling heading.** `### 0. Preconditions` is renamed with it, so the `## Steps` pair stays consistent. Nothing cites it.
- **The test anchor.** The awk pattern `^### [0-9]+.*The checks` would stop matching. It is repointed to `^### The checks$` in the same commit, and its non-vacuity assertion still requires `graph registers shortcuts tools`.
- **Out of scope:** the frontmatter `description` of `/tidy` still says "Nine checks" while the table holds eleven. That is a separate drift, reported in the PR.

## Decisions

| # | Decision | Status |
|---|----------|--------|
| D1 | Scope: the `/tidy` `## Steps` headings, their three citers and the one test anchor | settled (unattended pick) |
| D2 | Byte-identical: every check row, every other line of the touched files, every script | settled |
| D3 | Behavior changes: none | settled |
| D4 | Slice cap: 1 | settled |
| D5 | Rename the heading instead of matching the cited range. The issue's criterion names "The checks" exactly | settled |
| S1 | Headings are names only (safe-moves 1). This change applies it | settled |
| S2 | Callers cite by § name; `bash tests/test-citations.sh` passes before and after (safe-moves 2) | settled |
| S3 | A moved assertion is repointed, never deleted (safe-moves 3). The doc-conventions awk anchor follows the heading | settled |
| S4 | One home per rule: the check list stays in `/tidy`'s table (safe-moves 4) | settled |
| S5 | No script behavior change unless declared minor (safe-moves 5). No script is touched | settled |

## Acceptance Criteria

1. `.agents/skills/tidy/SKILL.md` has a heading named exactly `The checks`, and no file outside `tasks/` cites `1–11. The checks`.
2. `python3 .agents/skills/make-it-simpler/scripts/signals.py rank --path .agents/skills/wrap-up-session --limit 50` reports no `citation-drift` candidate for routines.md.
3. The before-proof commands (the 17 affected test files including `tests/test-citations.sh` and `tests/test-doc-conventions.sh`, at ae1df57) give the same result after the change.

## Build Order

Sizing: 1 slice. Ceiling: per `slice/references/sizing.md`. Over: none.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | tidy headings are names | `### The checks` cited by name everywhere | the five implementation paths | — | 1, 2, 3 | `bash tests/test-doc-conventions.sh tests/test-citations.sh` | 5 files · 1 system · 3 ACs |
