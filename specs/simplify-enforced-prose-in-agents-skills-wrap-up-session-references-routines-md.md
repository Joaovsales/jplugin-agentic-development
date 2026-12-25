---
implementation_paths:
  - .agents/skills/wrap-up-session/references/unattended.md
---

# Spec: simplify — enforced-prose in .agents/skills/wrap-up-session/references/routines.md

> Origin: #453 (`/make-it-simpler --unattended`, the `simplify` routine, 2026-12-13) · Signal: `enforced-prose` · Class: minor · Review status: **built** 2026-12-13

## Behavior

`routines.md` § *Priority is not a selector* states one rule: `now` and `next`
order candidates within a routine's pool and never select a routine. It also
restated the measurement that led to the rule ("9 of 28 open issues carried both
a priority and a kind label…"). That measurement is design history. Its home is
`specs/category-routines.md` (line 103 at ae1df57), and the test comment at
`tests/test-routines-contract.sh:61` repeats it. After this change the section
keeps the rule and a one-clause reason (selecting on both axes would let two
routines claim one issue), and drops the measurement.

## Inputs

- `.agents/skills/wrap-up-session/references/routines.md` § *Priority is not a selector* (lines 102–108 at ae1df57).
- `specs/category-routines.md`, the design record, unchanged.
- `tests/test-routines-contract.sh`, which pins `never select a routine`, unchanged.

## Outputs

- § *Priority is not a selector*: 7 lines → 6 (routines.md 630 → 629). Always-loaded delta: 0 (`references/` is read on demand).

## Edge Cases

- **The rule's tokens stay.** `never select a routine` (pinned by `tests/test-routines-contract.sh:64`) and `total function` (pinned by no test; AC 1 checks it by reading the section) are both still in the section.
- **The test comment at `tests/test-routines-contract.sh:61`** still quotes the measurement. A comment next to its assertion is the test's own rationale, so it stays (out of scope).

## Decisions

| # | Decision | Status |
|---|----------|--------|
| D1 | Scope: the one paragraph in § *Priority is not a selector*. The spec record and the test are out | settled (#453 criterion) |
| D2 | Byte-identical: every heading in routines.md, every other section, every script | settled |
| D3 | Behavior changes: none — prose only, no rule changes | settled |
| D4 | Slice cap: 1 | settled |
| S1 | Headings are names only (`make-it-simpler/references/safe-moves.md` 1). No heading changes | settled |
| S2 | Callers cite by § name; `bash tests/test-citations.sh` passes before and after (safe-moves 2) | settled |
| S3 | A moved assertion is repointed, never deleted without a replacement (safe-moves 3). No assertion moves | settled |
| S4 | One home per rule (safe-moves 4). The rule stays in routines.md; its measurement stays in `specs/category-routines.md` | settled |
| S5 | No script behavior change unless declared minor (safe-moves 5). No script is touched | settled |

## Acceptance Criteria

1. § *Priority is not a selector* states the rule without the measurement history; `never select a routine` and `total function` remain.
2. `bash tests/test-routines-contract.sh` and `bash tests/test-citations.sh` are green, as in the before-proof.

## Implementation Paths

- `.agents/skills/wrap-up-session/references/routines.md` — § *Priority is not a selector* only.

## Build Order

Sizing: 1 slice. Ceiling: per `slice/references/sizing.md`. Over: none.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | Priority section states the rule only | measurement history dropped, rule and reason kept | `.agents/skills/wrap-up-session/references/routines.md` | — | 1, 2 | `bash tests/test-routines-contract.sh && bash tests/test-citations.sh` | 1 file · 1 system · 2 ACs |
