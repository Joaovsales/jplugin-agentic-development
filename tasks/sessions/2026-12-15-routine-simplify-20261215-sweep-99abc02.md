## Session Summary — [2026-12-15] [99abc02..8aef0ce]
- Completed: weekly simplify routine, week of 2026-12-15. Carried #580's six commits forward (#579). Two new simplifications: four unlinked `/debug` reference files deleted, two unread registry properties removed. Quality receipt GO 42af4890 policy qg1-b0441010.
- Pending: close #580 once the new PR is open.
- Carry-forward: `tests/test-routine-selectors.sh` slow path (~1,850 `gh` mock spawns at ~45 ms each) left to the open #582, which edits the same mock. `registry/detail.py` `Registry.resolve_task` has no caller but is the library seam a solution doc names; kept.

Step ledger (routine simplify, weekly):
1. doctor — `task-registry doctor` → github, reachable, exit 0
2. `/make-it-simpler --weekly` — select: `task-registry select --routine simplify` → no candidate; branch routine/simplify/20261215-sweep; carried #580 by cherry-pick (6 commits); before-proof `bash tests/run.sh` 117 files, 10579 passed; 2 simplifications; after-proof same command, 117 files, 10579 passed
3. `/quality-gate` — gate-integrity ASSERTION_DELETED tests/test-plan-render.sh:566 refuted (repointed in #580, not deleted); reviewer: no findings; affected tests 46 files, 6657 passed; receipt GO 42af4890
4. `/wrap-up-session` — learnings: 1 captured; /memory-maintain: skip: unattended weekly PR, a store sweep would add unrelated commits
