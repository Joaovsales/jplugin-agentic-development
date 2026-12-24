---
title: A changed-path scope is the union of committed, staged, unstaged and untracked paths
date: 2026-12-24
problem_type: pattern
module: .agents/skills/wrap-up-session/scripts/batch.py
tags: [git, scope, fail-closed, diff, review]
applies_when: Computing "what changed since the base" to decide which checks a tool must run, especially one that may skip a suite
---

## The shape

`git diff <merge-base>` compares the merge base with the **working tree**. That
is not the set of paths that will be pushed:

- commit a change, then restore the file on disk without staging the restore,
  and the working-tree diff is empty while `HEAD` still carries the change;
- stage a change, then restore the file on disk, and only the index has it;
- `git ls-files --others` lists untracked files **under the current directory**,
  so the same tree answers differently when the command is run from `apps/web`;
- `diff.relative=true` makes every path cwd-relative, so no declared glob
  matches it;
- a submodule marked `ignore = all` in `.gitmodules` hides its pointer move.

Every one of these makes a "may I skip the full suite?" selector answer
`affected` for a change it never saw. The 2026-12-24 independent review of the
`Isolated areas:` route found all five
(`.agents/skills/wrap-up-session/scripts/batch.py:305`, `changed_since`).

## The rule

The scope is the **union** of what is committed, staged, unstaged and untracked,
read from the repository root:

```python
root = git("rev-parse", "--show-toplevel")
diff = ("-c", "core.quotePath=false", "-C", root, "diff", "--no-renames",
        "--no-relative", "--ignore-submodules=none", "--name-only")
listed = [git(*diff, merge_base),              # working tree
          git(*diff, "--cached", merge_base),  # index
          git(*diff, merge_base, "HEAD"),      # what HEAD carries
          git("-c", "core.quotePath=false", "-C", root, "ls-files", "--others", "--exclude-standard")]
```

`--no-renames` counts a moved file at both paths, so code moved under a docs
glob is still code. The rule over-approximates on purpose: an extra path costs a
full suite, a missing one costs a skipped one. Both the docs-only skip and the
isolated-area route read it, so a fix there is a fix for both.

The companion rule for the same reason: a declaration is read from the project's
**active** text only — a line inside a code fence, an HTML comment or the
managed block is documentation, not an opt-in
(`active_text` in the same file).
