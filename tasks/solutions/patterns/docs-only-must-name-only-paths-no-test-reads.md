---
title: A docs-only skip may name only paths no test reads, sweeps included
date: 2026-12-24
problem_type: pattern
module: AGENTS.md `Docs only:` declaration, .github/workflows/tests-windows.yml, the whole-tree sweeps in tests/
tags: [docs-only, agents-md, ci-skip, whole-tree-sweeps, test-coverage]
applies_when: Declaring or widening a `Docs only:` line, or any other declaration that lets a change skip the test suite.
---

# A docs-only skip may name only paths no test reads

`Docs only:` is a promise that a matching change cannot break a test. The line
this repository declared — `Docs only: README.md docs/** specs/**` — broke the
promise twice over:

- **Direct assertions.** `tests/test-doc-conventions.sh:52` asserts that
  README.md's skills table lists `/refresh`; `tests/test-doc-conventions.sh:1168`
  and `:1204` assert the wording of `specs/spec-review.md` rows D5, D7 and RV.
  Editing either file can turn the suite red.
- **Whole-tree sweeps.** Several tests grep every tracked file outside `tasks/`
  and `specs/` — `tests/test-repo-identity.sh:31` (the old repository slug and
  title), `tests/test-instruction-budget.sh:133` (`.claude/project.md`),
  `tests/test-plugin-manifest.sh:183` (a bare `/verify`), and
  `tests/test-doc-conventions.sh:795` (the retired shims). So every path under
  `docs/` is read by a test, including `docs/bonsai-2-27b/`, which no test
  names. `specs/` is swept by `tests/test-doc-conventions.sh:1055` (`slice …
  --file`) and its files are cited by assertions throughout.

So the narrowing the issue first proposed — `docs/bonsai-2-27b/**` — would have
kept a route that still skips the suite for files a test greps, and a change
adding one of those needles to a `.txt` or `.diff` there would have been pushed
on a skipped run. The line was deleted instead (#684).

What to do when this comes up again:

1. Check direct references first: `grep -rn <path> tests/`, then by basename to
   catch globs.
2. Then check the sweeps — `git grep` over `. ':!tasks' ':!specs'` and any
   `grep -rn … specs` in `tests/`. A path no test names can still be read.
3. Prefer deleting the declaration to narrowing it when the sweeps cover the
   whole candidate directory: an empty `Docs only:` costs one suite run per
   docs-only branch, which is what CI already pays on Linux.

The guard is `tests/test-docs-only-line.sh`: it reads this repository's real
AGENTS.md through `batch.py`'s own `docs_only_match` and `record_or_docs`, and
routes every path the suite declares it covers (`tests/affected.sh --declared`)
as well as README.md and `specs/spec-review.md`.

Related: patterns/every-declaration-that-decides-what-runs-must-be-read-from-the-merge-base.md
