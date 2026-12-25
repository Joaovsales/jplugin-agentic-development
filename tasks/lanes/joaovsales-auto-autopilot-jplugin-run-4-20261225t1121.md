## Lane: fix — #687
<!-- go lane=fix chain=debug,quality-gate,wrap-up-session date=2026-12-25 -->
1. `/debug #687` — root cause before code; a constraint in the goal ("don't change code yet", "repro first") is part of its problem statement. Reproduced and progressable work continues; unattended, an inconclusive or blocked investigation ends the run non-zero with what it tried and the question it needs answered, with no PR
2. `/quality-gate` — `/debug` has already run the fix through `/tdd`, so no fix ships without a failing test that now passes — **non-skippable**
3. `/wrap-up-session` — checks the quality receipt, tests, commit, push, and the pull request — **non-skippable**
