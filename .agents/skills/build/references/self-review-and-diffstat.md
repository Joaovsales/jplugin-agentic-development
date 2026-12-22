# Static Self-Review and Diff-Stat in /build

Two light checks that run before a slice closes, in the build session's own
context — no fresh reviewer, no dispatch. They catch common waste and surface
what the diff is made of before the quality gate.

## Static Self-Review

One prompt, run by the agent that just implemented the slice, in its own
context. The same agent that wrote the code reviews it for simplicity and
applies what it finds.

### The prompt

> Review your complete body of work. Identify missed opportunities for
> simplicity and apply them. Reuse code that makes sense to be shared. Remove
> code that is now dead. Find leftovers from previous attempts. Find shortcuts
> you took.

This is the same prompt as `/make-it-simpler` but scoped to a single slice's
diff and run in the same context — no separate skill invocation, no rubric.

### When it runs

In `/build` § Step 4 — between Step 3 (Fix Failures) and Slice Close. After
applying what it finds, re-run the affected-test command, then proceed to the
escalation check and Slice Close.

### Escalation rule

The self-review is not trusted blindly. If it makes changes that are too large
or stray outside the slice's scope, it is treated as a second design, not a
clean-up, and sent to the reviewer instead of closing the slice.

**Threshold: ~20% of the slice's diff.** Compare the self-review's own changes
(against the pre-self-review HEAD) to the slice's total diff (against the gate
base). If `self_review_add + self_review_del > 0.20 * (slice_add + slice_del)`,
the self-review exceeded the threshold.

**Surface rule.** If the self-review touches any file outside the slice's
declared Surface (as reported by `slice.py check`), it has escaped its scope.

When either condition fires, do not close the slice. Leave the header `[ ]` and
write:

```markdown
> Escalated: self-review exceeded <N>% (<add>+<del>) or touched <path> outside Surface
```

The reviewer (§ Phase 3) receives the escalation as part of its brief.

**Why 20%.** A genuine clean-up on a well-sized slice rarely removes or adds
more than a fifth of the slice's own diff. Above that, the self-review is
changing design, not cleaning it. The threshold is a heuristic, not a hard
boundary; the reviewer judges.

## Diff-Stat Check

A one-line report printed at Slice Close that classifies the slice's diff by
path type.

### The classifier

```bash
git diff --numstat --no-renames <base>...HEAD | python3 <this skill>/scripts/diff_stat.py
```

It separates files into two buckets:

| Bucket | Matches |
|--------|---------|
| **test** | paths starting with `tests/`, or containing `/tests/`, `__snapshots__` or `/fixtures/` |
| **prod** | everything else |

### Output

One line:

```
diff-stat: +120 -15 | prod +40 -10 | test +80 -5
```

The agent reads this and states whether the ratio matches the request's size.
A simple feature with mostly logic should lean test-heavy; a large test change
for a small prod change is expected; a large prod change with few tests is a
flag the agent can raise before the quality gate.

### The stated expectation

The agent prints one line after the diff-stat:

```
diff-stat expectation: <matches request | prod-heavy for request size | test-heavy for request size>
```

This is not a gate; it is a signal for the quality gate reviewer.