---
implementation_paths:
  - .agents/skills/tidy/SKILL.md
  - README.md
  - tests/test-doc-conventions.sh
---

# Spec: simplify — enforced-prose in .agents/skills/tidy/SKILL.md

> Origin: #561 (`/make-it-simpler --unattended`, the `simplify` routine, 2026-12-14) · Signal: `enforced-prose` (cue, confirmed as count drift) · Class: minor · Review status: **built** 2026-12-14

## Behavior

`/tidy`'s frontmatter `description` — loaded every session — says "Nine checks"
and lists eight surfaces in parentheses. The check table under
`### 1–11. The checks` has eleven rows (`suite` … `tools`). It is the same count
drift #202 removed from the routine contract, the lane and the routine prompt.
After this change the description gives no count and no list of checks: it
points at the check table, so a new check cannot make it stale again. The
README skills row is generated from the description and is re-rendered. The
skill's behavior does not change.

## Inputs

- `.agents/skills/tidy/SKILL.md:3` — the description.
- `README.md` — the `/tidy` row between the skills-table markers, rendered by `scripts/render-skills-table.py`.
- `tests/test-doc-conventions.sh` § tidy — the #202 guard, which covers three docs but not the description.

## Outputs

- A shorter `description` in `.agents/skills/tidy/SKILL.md`, with no count word and no list.
- The re-rendered README row.
- One new assertion: the tidy description carries no check count.

## Edge Cases

- **Partial lists drift too.** Swapping the count for a full list of eleven only moves the drift. The description says the check table lists the surfaces.
- **The trigger text gets shorter.** The description is what a harness matches on, so this is declared under Behavior changes.
- **#559 is open on the same file** (the `### 1–11.` heading rename). This change edits only line 3, so the two don't conflict.

## Decisions

| # | Decision | Status |
|---|----------|--------|
| D1 | Scope: the tidy description, its generated README row, one guard assertion. `make-it-simpler/references/lens.md`'s "its nine checks" is out (another area; reported in the PR) | settled (unattended pick) |
| D2 | Byte-identical: the tidy body, every heading, every script | settled |
| D3 | Behavior changes: the `/tidy` description (trigger text) is shorter and lists no checks | settled |
| D4 | Slice cap: 1 | settled |
| S1 | Headings are names only (`make-it-simpler/references/safe-moves.md` 1) — no heading is touched | settled |
| S2 | Callers cite by § name; `bash tests/test-citations.sh` passes before and after (safe-moves 2) | settled |
| S3 | A moved assertion is repointed, never deleted without a replacement (safe-moves 3) — the frontmatter tokens test-doc-conventions pins stay; one assertion is added | settled |
| S4 | One home per rule: the check list lives only in the check table (safe-moves 4) | settled |
| S5 | No script behavior change unless declared minor (safe-moves 5) — no script is touched | settled |

## Acceptance Criteria

1. The `description` in `.agents/skills/tidy/SKILL.md` matches no `(eight|nine|ten|eleven|twelve) checks` and names no check list. `tests/test-doc-conventions.sh` asserts the count part.
2. `bash tests/test-skills-table.sh` is green, so the README row matches the description.
3. The before-proof commands (`bash tests/test-doc-conventions.sh`, `bash tests/test-skills-table.sh`, `bash tests/test-citations.sh`) are green after the change.

## Build Order

Sizing: 1 slice. Ceiling: per `slice/references/sizing.md`. Over: none.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | tidy description drops check count | the description points at the check table; README re-rendered; guard extended | `.agents/skills/tidy/SKILL.md`, `README.md`, `tests/test-doc-conventions.sh` | — | 1, 2, 3 | `bash tests/test-doc-conventions.sh` | 3 files · 1 system · 3 ACs |
