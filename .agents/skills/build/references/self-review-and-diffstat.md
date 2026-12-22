# Static Self-Review and Diff-Stat in /build

Two light checks before a slice closes, in the build session's own context.

## Static Self-Review

### The snapshot

Before the prompt, capture the working tree state:

```bash
python3 <this skill>/../quality-gate/scripts/gate-integrity.py --snapshot
```

After the self-review, diff against it:

```bash
git diff --numstat --no-renames <pre-tree> | python3 <this skill>/../build/scripts/diff_stat.py
```

### Escalation rule

If the self-review's diff exceeds ~20% of the slice's total diff (against the gate base), or touches
a file outside the slice's Surface, write `> Blocked: self-review exceeded <N>% (<add>+<del>) or
touched <path>` and leave the header `[ ]`. `slice.py ready` honours `> Blocked:` and will not
re-offer the slice; the reviewer receives it through the blocked chain.

**Why 20%.** A genuine clean-up on a well-sized slice rarely adds or removes more than a fifth of the
slice's own diff. Above that, the self-review is changing design, not cleaning it. The threshold is a
heuristic; the reviewer judges.

### Relation to /make-it-simpler

The prompt is the same as `/make-it-simpler`'s, but scoped to a single slice's diff and run in the
same build context — no separate skill invocation, no rubric.

## Diff-Stat Check

### The classifier

`diff_stat.py` (under `<this skill>/scripts/`) reads `git diff --numstat` from stdin or from a
`--base` argument. It classifies each file path using the same logic as `gate-integrity.py`'s
`is_test_file`: a file is **test** when its path includes a test directory (`test`, `tests`, `spec`,
`__tests__`) or its filename matches `test_`, `-test`, `_test.`, `.test.`, `.spec.` or `Test.`.
Everything else is **prod**.

It warns on malformed lines and exits 2 on usage errors. `git diff` errors are passed through.

### Output

One line: `diff-stat: +<add> -<del> | prod +<padd> -<pdel> | test +<tadd> -<tdel>`. The agent
states an expectation: `diff-stat expectation: <matches request | prod-heavy | test-heavy>`.
This is not a gate — it is a signal for the quality gate reviewer.