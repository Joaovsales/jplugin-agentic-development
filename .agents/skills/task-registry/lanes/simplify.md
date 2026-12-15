---
routine: consumer
selects: simplify
cues: simplify, make it simpler, clean this up, dead code, dedupe, one home per rule, too long, trim
ends: ready PR whose body carries what step 3 names
---
# Lane: simplify

Runs when an issue carries the `simplify` label, or the goal asks to make
something simpler, remove dead code, share duplicated code, or trim what is too
long. A simplification preserves behavior and carries its proof; a design
choice is not one and belongs to `plan`. The scheduled entry is
`/make-it-simpler --weekly`, which reviews the week's merges and takes the
issue `select` names as one more candidate rather than claiming it.

1. `/make-it-simpler <ref>` — before-proof, the review, one commit per simplification, after-proof — **non-skippable**
2. `/quality-gate` — every finding carries a reproduction or is dropped; the declared `Behavior changes:` is the intent — **non-skippable**
3. `/wrap-up-session` — the PR body carries `/make-it-simpler` § *PR body*: diff stats by bucket, the changes, the before- and after-proof, `Behavior changes:` and `Not done:` — **non-skippable**

## Reply

The PR URL and its `Behavior changes:` and `Not done:` sections.
