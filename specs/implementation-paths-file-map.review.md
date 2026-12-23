# Review record: specs/implementation-paths-file-map.md
> Run: 1 · general-purpose · dispatch ade0e93ba061f6f05 · spec ca80378fdfbd

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | zoom-out | SHOULD-FIX | 75 | manual | human | applied | — |
| 2 | readiness | SHOULD-FIX | 75 | manual | agent | applied | — |
| 3 | design | SHOULD-FIX | 75 | manual | agent | applied | — |

## Report

~~~
review-nonce: a0e46557b1cf1176ab4315fb302508f7
What this proposes: A spec's § Implementation Paths changes from a bullet list to a single `tree` fence. The fence lists the files the change touches, nested under their directories, and marks each one `+` new, `~` changed, `-` deleted or `>` moved, with a short note only where the path doesn't explain itself. `/visual-plan` draws it as Before and After columns with a count of each mark and the source tucked into a disclosure, and it refuses a malformed tree with `<spec>:<line>: <reason>`. The `/plan` template, the architecture template and `specs/README.md` are updated to match. The `implementation_paths` frontmatter stays the only matching contract and does not change.
How the existing system works, per this spec: Today the section is a bullet list of full paths, and a deleted file shows up only as a trailing "deleted." in prose. No script reads the section: `slice.py`, `spec-reconcile.py` and the glob matcher read the frontmatter, and `/build` reads each slice's Surface. `/visual-plan` already parses `flow` and `sequence` fences strictly, refusing a bad line with its spec line number and writing no page. The tree parser follows that pattern.
comprehension: none
zoom-out: 1 finding
readiness: 1 finding
design: 1 finding

1. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: human] specs/implementation-paths-file-map.md:59 — the marks stay in the spec after it lands, so the section becomes a change history. The repository's living-spec rule forbids that, and nothing says how wrap-up reconciliation treats a marked tree. (lens: zoom-out)
  evidence: spec:59-60 "Once the change lands the marks describe how the spec's surface arrived; an unmarked tree is a valid current-surface map." Against `.agents/skills/wrap-up-session/references/spec-reconcile.md:5-8` "A spec describes the repository's **current, tested behavior**. Git history keeps the earlier intent" and :92-95 "It **must not mention the session**, the diff, the fact that an update occurred, or the behavior it supersedes. That history belongs in Git, and a spec carrying it becomes a changelog that rots". `spec-reconcile.md` is not in the spec's frontmatter, its tree or the slice Surface.
  failure: after merge, the spec still lists `-` files that no longer exist and `>` source paths that are gone. A later `/wrap-up-session` that reconciles the spec has no rule to follow: it either leaves the stale history in place, which breaks spec-reconcile.md:92-95, or strips the marks on its own judgement. The spec should either have reconciliation drop the marks (put `spec-reconcile.md` in the Surface) or state that the marks are history the living-spec rule exempts.

2. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/implementation-paths-file-map.md:45 — the spec doesn't say where a moved file appears in the After column, or what its destination path is relative to. (lens: readiness)
  evidence: spec:39-40 "`>` moved (the note is the destination)" and spec:45 "an After column (no deleted files; new files highlighted, notes shown)"; AC2 "A `>` entry names its destination in the After column". The tree as built keeps the entry under its old directory with a "to <dest>" note (`.agents/skills/visual-plan/scripts/plan_tree.py:104` `note = ("to %s" % e.note) if e.kind == "moved" else e.note`). The fixture's destination is a repository-relative path (`tests/test-plan-render.sh:264` 'to src/util/helpers.py').
  failure: one builder reads "After" as the tree after the change and places the file under its destination directory, which may not be in the tree at all. Another keeps it at its old position with a note, as the code does. A spec author can't tell whether to write the destination relative to the repository or to the entry's directory. Both readings satisfy AC2, so the test can't tell them apart.

3. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/implementation-paths-file-map.md:52 — several refusals and rendering rules the spec states have no acceptance criterion and no test. (lens: design)
  evidence: spec:52-55 "a mark on a directory, a move with no destination, an odd indent, an entry indented past its directory, or an entry under a file is refused". AC4 covers only "An unknown mark or a bad indent", and only two failure fixtures exist (`tests/test-plan-render.sh:271-272`: "tree mark must be one of", "indented deeper"). Also uncovered: spec:45 "deleted ones struck through" (CSS `.agents/references/jplugin-theme.css:217`, no test) and spec:56-57 "A spec written before this format keeps its bullet list and renders as before" (no criterion names it).
  failure: the directory-mark, missing-destination, under-a-file and odd-indent checks (`plan_tree.py:50-54, 69-70, 76-77`) can be deleted or broken and the suite stays green. A malformed tree would then render a wrong Before/After figure instead of being refused. AC4 should name each refusal, with a fixture for each.

## Not verified
- I did not run `bash tests/test-plan-render.sh`, so whether the in-progress build passes AC1–AC5 is unchecked.
- I did not check whether any harness outside `.agents/` (Pi or Codex copies) carries its own spec template that would also need the tree format.
- No memory was used or found relevant.
~~~
