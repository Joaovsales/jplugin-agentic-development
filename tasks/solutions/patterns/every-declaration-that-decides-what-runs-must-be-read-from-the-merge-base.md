---
title: Every declaration that decides what runs must be read from the merge base
date: 2026-12-24
problem_type: pattern
module: .agents/skills/wrap-up-session/scripts/batch.py
tags: [security, trust-boundary, merge-base, declarations, self-certification]
applies_when: Adding a project declaration that changes which command or check a tool runs, especially one an agent reads and acts on
---

## The shape

`batch.py` reads a project's suite declarations from its own `AGENTS.md`. When a
declaration decides *what a push is verified against*, the party being verified
is the branch, and the branch can edit `AGENTS.md`. So each such declaration
needs two halves, and the first is not enough on its own:

1. **Read the value from `<merge-base>:AGENTS.md`**, so a branch cannot widen a
   grant it did not have at the base.
2. **Compare the working tree's copy with the base's**, and refuse the fast path
   when they differ — otherwise the branch keeps the old grant while swapping in
   a value it wrote itself.

The `Docs only:` rule had half 1 and its own version of half 2
(`docs_only_patterns(current) != declared`). The `Isolated areas:` route added
on 2026-12-24 first repeated only half 1 for `Affected tests:`: it checked that
the command was *declared* at the base, then let `/wrap-up-session` run the
branch's own copy. A branch that committed `Affected tests: true` beside a file
in its area selected the route that skips the full suite, and ran nothing —
found by the quality gate's security lens on the first pass. The fix is the
comparison at `.agents/skills/wrap-up-session/scripts/batch.py:343`.

## The rule

A declaration read from the base and acted on from the working tree is a
self-certification hole: the check that matters is the *pair*, base value and
working-tree value, and any difference belongs in the fail-closed set with a
reason on stderr (`.agents/skills/wrap-up-session/scripts/batch.py:337` and
`:343`). Where the value is a command rather than a grant, the
comparison covers it too — "the branch may not weaken the evidence" is the same
rule as "the branch may not widen the scope".

The same lens also produced the three-state fix in the sibling
`isolated_areas` reader: an empty declaration is not an absent one, so it prints
a reason rather than disappearing
(`tasks/solutions/patterns/a-declared-intent-with-a-broken-target-is-not-an-absent-one.md`).
