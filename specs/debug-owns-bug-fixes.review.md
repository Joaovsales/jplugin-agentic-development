# Review record: specs/debug-owns-bug-fixes.md
> Run: 1 · general-purpose · dispatch a51e7d33040ecf4e9 · spec f78857c8c765

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | design | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 3 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 4 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 5 | readiness | SHOULD-FIX | 100 | gated_auto | agent | applied | — |
| 6 | zoom-out | NITPICK | 100 | advisory | agent | applied | — |

## Report

~~~
review-nonce: 33aae3401600bc32a7f142d635c15cbe
What this proposes: `/debug` should own a defect from start to finish (reproduce, root cause, failing test, fix, verify), and `/build` should only run work that has an approved spec and plan. The spec removes two leftovers of the older `/debug` → `/build` chain. First, it deletes `/build`'s `routine-branches.md` reference and moves its one surviving rule (a test that cannot start versus a test that fails) into `/debug` § Phase 3. Second, it rewrites the `perf` lane and `/perf` Debug mode so that `/debug` makes the slow-path fix, with the baseline as its red proof. It also refreshes the lanes' wording for the gate, updates the living specs and adds or adjusts tests. It adds no new hand-off contract: the quality receipt stays the shared input to `/quality-gate`.
How the existing system works, per this spec: The `fix` lane already runs `/debug` → `/quality-gate` → `/wrap-up-session`, and no lane runs `/build` on a `routine/fix/` branch any more. Even so, `/build` (as PR 626 leaves it) still has a pre-flight pointer to `routine-branches.md`, which routes fix-routine verification blockers back to `/debug`'s escalation owner. The `perf` lane's Debug mode still sends the fix to `/build` after `/debug`, even though `/build`'s pre-flight stops when there is no plan file, so that step cannot work. `/wrap-up-session` already calls `/quality-gate` once when the receipt is missing, and it runs the full suite once.
comprehension: none
zoom-out: 1 finding
readiness: 4 findings
design: 1 finding

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/debug-owns-bug-fixes.md:113 — AC6's grep matches the spec itself, so AC6 can never pass
  evidence: spec:113 "AC6: `grep -rn '/debug -> /build\|/debug → /build' .agents specs` prints nothing". Running `grep -rln '/debug -> /build\|/debug → /build' .agents specs` in the tree lists `specs/debug-owns-bug-fixes.md` (its own line 113 contains the literal `/debug -> /build`), along with `specs/workflow-routing.md` and `specs/perf-audit-and-debug.md`.
  failure: after the builder fixes workflow-routing.md and perf-audit-and-debug.md, the AC6 check still prints this spec's line 113 (and later its `.review.md` and `.plan.html` copies). The builder either reports AC6 as failed or rewords this spec's own acceptance criterion to make it pass, and nothing in the spec says which is intended. (lens: design)

2. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/debug-owns-bug-fixes.md:133 — Deleting `routine-branches.md` breaks PR 626's tests, and slice 1 neither changes them nor runs them
  evidence: spec:121 "`.agents/skills/build/references/routine-branches.md` — deleted." and slice 1's Surface (spec:133) lists only debug/SKILL.md, build/SKILL.md, routine-branches.md, test-routine-escalation-handoff.sh and lean-build-skill.md. At origin/claude/project-thread-pti0fu:
  - `tests/test-lean-build-skill.sh:22` has `ROUTINE="$REFS/routine-branches.md"`, and `:66` has `assert_contains "$FLAT" 'On a \`routine/fix/\` branch, read \`<this skill>/references/routine-branches.md\`'`.
  - `tests/test-lean-build-results.sh:63` loops `for ref in parallel-dispatch resume routine-branches ...`, and `:72` loops `for cond in 'resume.md' 'routine-branches.md' ...`.
  - `tests/fixtures/build-eval/README.md:150` names `routine-branches.md`.
  - `specs/lean-build-skill.md:362`, AC2, states that `references/routine-branches.md` exist[s].
  failure: slice 1's Verify (`test-routine-escalation-handoff.sh && test-citations.sh`) passes. The surface check then flags the two lean-build tests as undeclared if the builder fixes them, and the full suite at `/wrap-up-session` goes red if the builder leaves them alone. The builder also has to decide alone whether to rewrite lean-build-skill.md's shipped AC2 or annotate it, because "describe ... as they are after this change" (spec:113) doesn't say which. (lens: readiness)

3. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/debug-owns-bug-fixes.md:134 — Taking `/build` out of the perf lane breaks the existing "gate before /build" assertions, including one in slice 2's Verify that slice 2 cannot edit
  evidence: spec:61 "The lane's chain becomes `/perf -> /debug -> /quality-gate -> /wrap-up-session`", and slice 2's Verify (spec:134) includes `bash tests/test-go-lanes.sh`, while its Surface leaves out tests/test-go-lanes.sh. In the tree:
  - `tests/test-go-lanes.sh:136` has `for lane in improve refactor perf babysit; do`, with `:146` `assert_precedes "$flat" "$gate" '/build'`.
  - `tests/test-lane-catalogue.sh:318` has `for lane in refactor perf babysit; do`, with `:323` `assert_precedes "$flat" "$gate" '/build'`.
  - `tests/lib.sh:614` `assert_precedes` fails when the token is missing.
  - `tests/test-lane-catalogue.sh:563` still asserts `/perf -> /debug -> /build -> /quality-gate -> /wrap-up-session`.
  failure: once perf.md no longer names `/build`, both loops fail on `/build missing` and test-go-lanes.sh is outside the slice's Surface. The spec also never says whether perf leaves these loops or the whole "/debug counts as the gate before /build" rule is replaced by AC4's new "/plan between /debug and /build" check. The builder has to pick a test design and edit an undeclared file. (lens: readiness)

4. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/debug-owns-bug-fixes.md:58 — No change is specified to `/debug` Phase 2's "failing regression test before any edit" and "stop and ask" rules, so a measurement cannot count as the red proof
  evidence: spec:58-59 "The red proof is a test that fails at the baseline when one can exhibit the slowness, otherwise the baseline measurement itself", and spec:89-91 "`/debug` § Phase 2's 'ask the user how to prove it' stop does not fire, because the measurement is automated". But Implementation Paths (spec:119) lists only "the practical-obstacle rule, the `/perf` intake row and the report's next steps" for debug/SKILL.md, and AC5 pins only the § *Issue intake* row. Meanwhile `.agents/skills/debug/SKILL.md:146` says "**A failing regression test comes before any edit to source**", and `:151-153` says "When no automated test can exhibit the bug, stop before editing and ask the user how to prove it; unattended on a `routine/fix/` branch, invoke § *Canonical unattended escalation owner*".
  failure: the builder adds only an intake row. A slow-path run with no exhibiting test then hits Phase 2's stop (interactive) or escalates and opens no PR (unattended), which is the opposite of what spec:89-91 promises. The bug document's `**Regression test**:` line also has nothing to name. Alternatively, the builder writes its own Phase 2 exception without a criterion to check it against. (lens: readiness)

5. [SHOULD-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/debug-owns-bug-fixes.md:120 — `/build`'s SKILL.md names `routine/fix/` in two places, and the spec mentions only one
  evidence: spec:120 "`.agents/skills/build/SKILL.md` — the pre-flight sentence about `routine/fix/` branches goes." versus AC1 (spec:108) "`/build`'s `SKILL.md` names neither `routine/fix/` nor `/debug`". At the PR ref, `.agents/skills/build/SKILL.md:263` (Phase 1.5) has "`blocked` STOPS the build and reports the maintainer's evidence, except on a `routine/fix/` branch (Pre-Flight)", and `:104-105` is the pre-flight sentence.
  failure: a builder following the Implementation Paths deletes only the pre-flight sentence, and AC1 then fails on line 263. If the builder notices, the spec doesn't say what Phase 1.5 should say once the exception is gone; dropping the clause is the implied answer, but the spec never states it. (lens: readiness)

6. [NITPICK | confidence: 100 | autofix_class: advisory | owner: agent] specs/debug-owns-bug-fixes.md:42 — Much of the "moved" rule and AC3's suite statement already exist in `/debug`
  evidence: spec:42-48 says the rule "moves into `/debug` § Phase 3", and AC3 (spec:110) asks that "`/debug` states that the full suite runs once, at `/wrap-up-session`". `.agents/skills/debug/SKILL.md` already has:
  - `:191-192` "The full suite runs once, at `/wrap-up-session` § *Full suite*".
  - `:193` "A regression goes back to Phase 2 under the same evidence rule".
  - `:62-64` (the canonical owner) "When the reproduction is inconclusive, cannot start for a practical environment reason, or later verification cannot safely run, invoke this command exactly once".
  failure: a builder who doesn't notice these lines adds a second statement of the full-suite rule and of the regression rule to Phase 3. That means two copies to keep in step, and test-routine-escalation-handoff.sh:18's `assert_eq "5"` count of 'Canonical unattended escalation owner' changes without the spec saying so. The real gaps are narrower: the explicit `verification-blocked` / `reproduction-state=reproduced` pairing in Phase 3, and the report's `/quality-gate` next step (`:243` currently reads "Ready for /wrap-up-session or continued work."). (lens: zoom-out)

## Not verified
- I did not run `tests/test-citations.sh` or any suite. Findings 2 and 3 come from reading the assertions, not from executing them.
- I did not check whether `/quality-gate` has a "Phase 3 waste scan" (perf.md:19 mentions one; grep found no "waste scan" under .agents/skills/quality-gate). The spec doesn't say whether the rewritten gate step keeps that phrase.
- `.agents/skills/build/references/run-ledger.md:94` (at the PR ref) still tells `/build` what to do on a `routine/fix/` retry, and `tests/test-doc-conventions.sh:1408` pins that token. I did not judge whether this is in scope, because AC1 covers only SKILL.md.
- `git fetch` of the PR branch failed ("couldn't find remote ref"), so I read the existing local ref `origin/claude/project-thread-pti0fu` and did not confirm it matches PR 626's latest head.
~~~
