---
implementation_paths:
  - .agents/skills/plan/SKILL.md
  - .agents/skills/system-design-planning/SKILL.md
  - tests/test-plan-render.sh
---

# Spec: simplify — duplicate-rule in .agents/skills/plan/SKILL.md

> Origin: #579 (`/make-it-simpler --unattended`, the `simplify` routine, 2026-12-15) · Signal: `duplicate-rule` · Class: minor · Review status: **built** 2026-12-15

## Behavior

The spec-prose rule — remove repetition, empty qualifiers and workflow
narration; write connected sentences, not slash-packed shorthand — is stated
twice: in `/plan` (Step 3) and in `/system-design-planning` (Step 3), each with
its own example. After this change `/plan` keeps the one statement under the
bold label `**Write it to be read.**`, a shape `tests/test-citations.sh`
resolves, and `/system-design-planning` replaces its four-line copy with a
one-line citation of `/plan` § *Write it to be read*. Both skills ask for the
same prose as before.

## Inputs

- `.agents/skills/plan/SKILL.md:205` — the home (`**Write it to be read:**`, four lines).
- `.agents/skills/system-design-planning/SKILL.md:171` — the copy (four lines).

## Outputs

- `/plan`: the label's colon becomes a period so the citation resolves; line count unchanged (297 → 297).
- `/system-design-planning`: four lines become one (334 → 331).

## Edge Cases

- **The colon does not resolve.** The resolver's bold-label pattern is `**<Heading>**` or `**<Heading>.**`; `**Write it to be read:**` would only resolve as the heading `Write it to be read:`. The home's label takes the documented `.` shape instead of the citation carrying a colon.
- **The copy's own example is dropped.** "the relay retries until the outbox row is acknowledged" illustrated the same rule; `/plan`'s example covers it.
- **The copy was pinned.** `tests/test-plan-render.sh` § editorial asserted the five phrases (`remove repetition`, `empty qualifiers`, `workflow narration`, `connected sentences`, `slash-packed shorthand`) in both skills. Those assertions follow the rule to `/plan`; for `/system-design-planning` they become one citation assertion plus five absence assertions, so pasting the copy back fails the suite.

## Decisions

| # | Decision | Status |
|---|----------|--------|
| D1 | Scope: the two "Write it to be read" paragraphs only; nothing else in either file changes | settled (unattended) |
| D2 | Byte-identical: every heading, both Required output lines, every test assertion except § editorial in `tests/test-plan-render.sh` (S3) | settled |
| D3 | Behavior changes: none — the `/plan` label's `:` becomes `.` (wording only) | settled |
| D4 | Slice cap: 1 | settled |
| S1 | Headings are names only (`make-it-simpler/references/safe-moves.md` 1). No heading changes | settled |
| S2 | Callers cite by § name; `bash tests/test-citations.sh` passes before and after (safe-moves 2). The new pointer is `/plan` § *Write it to be read* | settled |
| S3 | A moved assertion is repointed, never deleted without a replacement (safe-moves 3). § editorial's five `/system-design-planning` phrase assertions are repointed: the phrases are asserted in `/plan`, absent from `/system-design-planning`, and the citation is asserted in its place | settled |
| S4 | One home per rule: `/plan` § *Write it to be read* (safe-moves 4) | settled |
| S5 | No script behavior change unless declared minor (safe-moves 5). No script is touched | settled |
| S6 | Cross-area deduplication (`safe-moves.md` § *Cross-area deduplication*): one rule moved, the copy becomes a one-line `/<skill>` § citation that resolves from a plugin install, its pinning assertions repointed in the same change (S3) — one area for the cap | settled |

## Acceptance Criteria

1. `/system-design-planning` cites `/plan` § *Write it to be read* in one line, and "remove repetition, empty qualifiers and workflow" appears only in `/plan`.
2. `python3 .agents/skills/make-it-simpler/scripts/signals.py rank --limit 200` reports no `duplicate-rule` on `.agents/skills/plan/SKILL.md`.
3. The before-proof commands give the same result after the change.

## Implementation Paths

- `.agents/skills/plan/SKILL.md` — the home's label.
- `.agents/skills/system-design-planning/SKILL.md` — the copy becomes a citation.
- `tests/test-plan-render.sh` — § editorial follows the rule to its one home (S3).

## Build Order

Sizing: 1 slice. Ceiling: per `slice/references/sizing.md`. Over: none.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | system-design-planning cites plan's Write it to be read | the copy becomes a one-line citation of the home | `.agents/skills/plan/SKILL.md`, `.agents/skills/system-design-planning/SKILL.md`, `tests/test-plan-render.sh` | — | 1, 2, 3 | `bash tests/test-citations.sh && bash tests/affected.sh --run origin/master` | 3 files · 1 system · 3 ACs |
