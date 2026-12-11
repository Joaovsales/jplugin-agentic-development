---
name: spec-review
description: Review a spec with one reviewer that never saw the planning conversation, answer every finding, and turn what still blocks into open decisions. Use after a spec is written and sliced, or on any spec by path.
argument-hint: "<spec path>"
disable-model-invocation: false
harness: universal
---

# /spec-review — one fresh-context review of a spec before it is built

## The script

`scripts/spec_review.py` keeps the run's bookkeeping, so this skill never decides
whether a review counts or which answer is legal:

```bash
python3 .agents/skills/spec-review/scripts/spec_review.py begin    <spec>
python3 .agents/skills/spec-review/scripts/spec_review.py findings <spec> --outcome <json>
python3 .agents/skills/spec-review/scripts/spec_review.py record   <spec> --outcome <json>
```

- **`begin`** prints `run: <n>`, `review-nonce: <32 hex>` and `builder-canary: <32 hex>`, and stores all three under
  the git common directory of the working directory, keyed by branch and spec path. It writes nothing in the worktree.
  It refuses with `spec-review refused: <spec> not found`, or `spec-review refused: <spec> has no § Decisions table`.
- **`findings`** reads only. It checks the outcome's one pass (the dispatch evidence and the output contract, through
  `quality-gate/scripts/review_evidence.py` with the four lenses of this skill) and prints one
  `<n> <severity> <confidence> <autofix_class> <owner> <lens>` line per finding, or exits 2 naming what does not hold.
- **`record`** checks the same, then every answer against § Decisions, and writes nothing unless all of it holds. Then it
  writes the record beside the spec, then the spec's `> Review:` line, and prints its closing lines. It never writes
  § Decisions: the `RV` rows are this skill's to write.

The outcome file lives outside the worktree and has one of two shapes:

```json
{"review": {"dispatch": "dispatched",
            "passes": [{"agent": "critic", "dispatch_id": "…", "transcript": "<path>", "output": "<path>"}]},
 "answers": [{"finding": 1, "answer": "applied"},
             {"finding": 2, "answer": "declined", "basis": "<reason>"},
             {"finding": 3, "answer": "open"}]}

{"not_run": "<reason>"}
```

## Review record

`specs/<feature>.review.md` holds the latest run only; earlier runs are in git history.

```text
# Review record: specs/<feature>.md
> Run: <n> · critic · dispatch <id>

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | zoom-out | SHOULD-FIX | 75 | advisory | agent | declined | <reason> |
| 3 | design | MUST-FIX | 100 | manual | human | open | RV<n>-3 |

## Report

~~~
<the reviewer's final message, verbatim, paraphrases included>
~~~
```

A review that did not run writes `> Run: <n> · not run — <reason>` and neither section. The Lens, Severity, Confidence,
Class and Owner cells are read from the report, never from the outcome: the author answers a finding and never re-grades
it. The spec's `> Review:` line is the last line of the blockquote under its title:

```text
> Review: run <n> · <k> findings — <a> applied, <d> declined, <o> open · <feature>.review.md
> Review: run <n> · not run — <reason> · <feature>.review.md
```
