---
implementation_paths:
  - .agents/skills/visual-plan/scripts/plan_tree.py
  - .agents/skills/visual-plan/scripts/plan_diagrams.py
  - .agents/skills/visual-plan/scripts/plan_figures.py
  - .agents/skills/visual-plan/SKILL.md
  - .agents/references/jplugin-theme.css
  - .agents/skills/plan/SKILL.md
  - .agents/skills/system-design-planning/SKILL.md
  - .agents/skills/system-design-planning/templates/architecture-spec-template.md
  - .agents/skills/wrap-up-session/references/spec-reconcile.md
  - specs/README.md
  - tests/test-plan-render.sh
  - tests/fixtures/plan-render/file-map.md
  - tests/fixtures/plan-render/fail-tree-mark.md
  - tests/fixtures/plan-render/fail-tree-indent.md
---

# Spec: Implementation Paths as a file map

> Review: run 1 · 3 findings — 3 applied, 0 declined, 0 open · spec ca80378fdfbd · implementation-paths-file-map.review.md

## Summary

A spec's § Implementation Paths is one `tree` fence instead of a bullet list:
the files the change touches, in their directories, each marked new, changed,
deleted or moved, with a short note only where the path does not say why. The
visual plan draws it as Before and After columns. The `implementation_paths`
frontmatter stays the matching contract and does not change.

## Behavior

The bullet list repeated full paths, hid structure, and made a new or deleted
file look like any other ("deleted." at the end of a line). No script reads
the section: `slice.py`, `spec-reconcile.py` and the glob matcher read the
frontmatter, and `/build` reads each slice's Surface. What the section can add
for an agent is what globs cannot say: which files to create, which to delete,
and where a new file sits among its siblings.

A `tree` fence holds one entry per line, two spaces of indent per directory
level. A directory ends in `/` and takes no mark. After the name, two or more
spaces, then the mark: `+` new, `~` changed, `-` deleted, `>` moved (the note
is the destination, a repository-relative path). An unmarked entry is unchanged
context. An optional
`caption:` line names the figure.

`/visual-plan` renders the fence as a figure with a count of each mark, a
Before column (no new files; changed, deleted and moved files marked, deleted
ones struck through) and an After column (no deleted files; new files
highlighted, notes shown). A moved file keeps its old position in both columns,
and After shows `to <destination>` beside it, since the destination directory
may not be in the tree. A directory appears in a column while any entry
under it does. The fence source sits in a collapsed disclosure, so the page
keeps every line of the spec.

## Edge Cases

- A mark outside `+ ~ - >`, a mark with only one space before it, a mark on a directory, a move with no destination,
  an odd indent, an entry indented past its directory, or an entry under a file
  is refused with its spec line, like a malformed `flow` line; the page is not
  written.
- A spec written before this format keeps its bullet list and renders as
  before; nothing migrates.
- Notes are escaped and take inline markdown only.
- Once the base branch carries the change, a later wrap-up's spec
  reconciliation settles the tree to the current surface (while the change is
  still the branch's own, the marks stay so its PR shows Before and After): deleted entries go, moved entries sit at their destination,
  and the marks are removed. An unmarked tree is a valid current-surface map.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Bullets, one marked tree, Before/After, or drop the section? | One marked tree in the spec, Before and After on the page | user | Joao picked it from the mockup canvas |
| 2 | Keep the `## Implementation Paths` heading? | Yes | assumed | spec-reconcile migrates legacy specs to it and two test files pin it |
| 3 | Does `/slice` or `/build` read the marks? | No, they stay prose for the builder | assumed | the surface contract is the frontmatter; adding a reader adds a guardrail nobody asked for |
| 4 | Check marks against the repository (a `+` path must not exist)? | No | assumed | the page renders from the spec alone, and the check would go stale once the change lands |
| 5 | Change `/brainstorm`'s template too? | No | user | `/brainstorm` is being retired in a separate change |

## Acceptance Criteria

- AC1: A `tree` fence renders as a file-map figure whose Before column omits `+` entries and whose After column omits `-` entries and directories left empty by them.
- AC2: A `>` entry stays at its old position and shows `to <destination>` in the After column, and an unmarked entry appears in both columns.
- AC3: The figure head counts each mark, a `caption:` line becomes its caption, and each mark is also given as text for screen readers.
- AC4: An unknown mark, a mark with one space before it, a mark on a directory, a move with no destination, an entry under a file, an odd indent, or an entry indented past its directory exits 1 with `<spec>:<line>: <reason>` and writes no page.
- AC6: Before strikes a deleted file through, and a spec whose § Implementation Paths is still a bullet list renders it as a list.
- AC7: Wrap-up's spec reconciliation settles a tree whose change the base branch already carries to the current surface: no `-` entries, moved entries at their destination, no marks.
- AC5: `/plan`'s spec template, the architecture spec template and `specs/README.md` describe § Implementation Paths as the marked tree, and the architecture template still renders.

## Implementation Paths

```tree
.agents/
  references/jplugin-theme.css          ~ file-map styles
  skills/
    plan/SKILL.md                       ~ template and the tree's grammar
    wrap-up-session/references/spec-reconcile.md  ~ settles a landed tree
    system-design-planning/
      SKILL.md                          ~ section table row
      templates/architecture-spec-template.md  ~
    visual-plan/
      SKILL.md                          ~ names the tree fence
      scripts/
        plan_tree.py                    + parser and Before/After renderer
        plan_diagrams.py                ~ routes `tree` fences
        plan_figures.py                 ~ draws a parsed tree
specs/README.md                         ~
tests/
  test-plan-render.sh                   ~ AC1 to AC7
  fixtures/plan-render/
    file-map.md                         +
    fail-tree-mark.md                   +
    fail-tree-indent.md                 +
```

## Build Order

Sizing: 1 slice. Ceiling: per `slice/references/sizing.md`. Over: slice 1 touches 14 files, most of them a fixture or a one-paragraph prose edit restating the same grammar.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | File map | The `tree` fence parses, renders Before and After, and the spec templates write it | `.agents/skills/visual-plan/scripts/plan_tree.py`, `.agents/skills/visual-plan/scripts/plan_diagrams.py`, `.agents/skills/visual-plan/scripts/plan_figures.py`, `.agents/skills/visual-plan/SKILL.md`, `.agents/references/jplugin-theme.css`, `.agents/skills/plan/SKILL.md`, `.agents/skills/system-design-planning/SKILL.md`, `.agents/skills/system-design-planning/templates/architecture-spec-template.md`, `.agents/skills/wrap-up-session/references/spec-reconcile.md`, `specs/README.md`, `tests/test-plan-render.sh`, `tests/fixtures/plan-render/file-map.md`, `tests/fixtures/plan-render/fail-tree-mark.md`, `tests/fixtures/plan-render/fail-tree-indent.md` | — | 1, 2, 3, 4, 5, 6, 7 | — | `bash tests/test-plan-render.sh` | 14 files · 3 systems · 7 ACs |

Build prompt:

```
Invoke `/build` for `specs/implementation-paths-file-map.md`.
Plan: `## Plan: implementation-paths-file-map` in `tasks/plans/implementation-paths-file-map.md`, 1 slices, ready set 1.
Files: .agents/skills/visual-plan/scripts/plan_tree.py, .agents/skills/visual-plan/scripts/plan_diagrams.py, .agents/skills/visual-plan/scripts/plan_figures.py, .agents/skills/visual-plan/SKILL.md, .agents/references/jplugin-theme.css, .agents/skills/plan/SKILL.md, .agents/skills/system-design-planning/SKILL.md, .agents/skills/system-design-planning/templates/architecture-spec-template.md, .agents/skills/wrap-up-session/references/spec-reconcile.md, specs/README.md, tests/test-plan-render.sh, tests/fixtures/plan-render/file-map.md, tests/fixtures/plan-render/fail-tree-mark.md, tests/fixtures/plan-render/fail-tree-indent.md.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: frontmatter `implementation_paths` stays the matching contract; the `## Implementation Paths` heading stays; `/slice` and `/build` do not read the marks; the page renders from the spec alone; `/brainstorm` is not changed.
```
