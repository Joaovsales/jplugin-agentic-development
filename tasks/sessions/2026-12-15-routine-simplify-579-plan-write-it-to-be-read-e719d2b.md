## Session Summary — [2026-12-15] [e719d2b..ceda11e]
- Completed: simplify routine #579. The duplicated "Write it to be read" spec-prose rule now has one home in `/plan`, and `/system-design-planning` cites it by § name. The § editorial assertions in tests/test-plan-render.sh were repointed, and absence assertions were added. Quality receipt GO 58908b1e.
- Pending: none in this plan.
- Carry-forward: the first `select --routine simplify` straight after `upsert` again reported no candidate, and a re-run 20 s later selected #579 (the same as #561 on 2026-12-14; likely GitHub label-search lag, root cause not checked). The clone was shallow, and `receipt.py fingerprint` gave a stale merge-base until `git fetch --unshallow`. Candidates dropped in deep review: build/wrap-up-session background-test duplicate (deliberately pinned in both skills by test-doc-conventions.sh § suite admission; already decided in #368); AGENTS.md / README enforced-prose cues (the pinned sentences are the rules themselves); sweep/tidy "Record HEAD" (two procedures, not one rule). Done ids skipped: duplicate-rule in build, quality-gate, auto-push and slice.

Step ledger (routine simplify, #579):
1. doctor — `task-registry doctor` → github, reachable, write approval not required
2. select — `task-registry select --routine simplify` → #579 (second call; first call reported none)
3. claim — `task-registry claim 579 --routine simplify --apply --approve` → lease host-d289e15a6829
4. branch — routine/simplify/579-plan-write-it-to-be-read
5.1 `/make-it-simpler #579` — scope re-check passed (minor, one area through § Cross-area deduplication, reproduces); before-proof recorded (9 covering test files green, test-citations 7/7); spec specs/simplify-duplicate-rule-in-agents-skills-plan-skill-md.md
5.2 `/plan` — under the make-it-simpler overrides: DECISIONS CARRIED: 10 from the spec; plan tasks/plans/simplify-duplicate-rule-in-agents-skills-plan-skill-md.md, 1 slice
5.3 `/build` — slice 1/1; the after-proof went red on test-plan-render § editorial (an unspotted pin), and the assertions were repointed
5.4 `/quality-gate` — first review (nonce f486…): 2 manual findings (an absence half of AC1 untested; the spec misrecorded the pin), fixed as a new edit, so the gate re-ran; second review (dispatch a6ed7645): 1 gated_auto NITPICK applied (spec surface declares the test file); gate-integrity ASSERTION_DELETED at test-plan-render.sh:566 refuted (repointed, not deleted); affected tests 40 files / 6212 assertions green; receipt GO 58908b1e policy qg1-b0441010
6. `/wrap-up-session` — learnings: 2 captured; /memory-maintain: skip: due (125 sessions), but a full store sweep would put unrelated commits in a one-simplification PR — left for an interactive session
