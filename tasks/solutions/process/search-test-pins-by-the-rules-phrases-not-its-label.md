---
title: Search test pins by the rule's phrases, not its label, before moving a rule
date: 2026-12-15
problem_type: process
module: /make-it-simpler (duplicate-rule moves), tests/test-plan-render.sh
tags: [make-it-simpler, safe-moves, test-pins, deduplication]
applies_when: writing a simplify spec that removes a copy of a rule and claiming "no assertion pins the copy"
---

In #579 the spec claimed no test pinned the copy of the "Write it to be read" rule
because `grep -rn "Write it to be read" tests/` was empty. In fact
`tests/test-plan-render.sh` § editorial looped `assert_prose_contains` over both skills
for five phrases of the rule's body (`remove repetition`, `empty qualifiers`, …).
The after-proof went red, and the reviewer flagged that the spec's record was wrong.

Before writing S3 ("a moved assertion is repointed"), grep `tests/` for two or three
distinctive phrases from the rule's body, as well as for its label or heading. Repointing a pin
that asserted the copy *exists* also needs an absence assertion on the old home, or a
re-pasted copy passes the suite. `assert_not_contains` over the flattened file works,
and it refuses an empty haystack.
