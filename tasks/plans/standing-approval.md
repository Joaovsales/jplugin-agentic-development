## Plan: standing-approval
> Spec: specs/standing-approval.md
> Issue: #467

### Slice 1/2 — Stop list and owner lines
- [x] Stop list and owner lines — the reference, the `> Owner:` line, the flush that keeps it, and the edits that cite them in build, debug, verify-evidence, refresh, checkpoint, plan-block and spec-reconcile

> Dispatched: attempt 1 · gate base 2312c87 · 2026-12-23T15:30Z · returned 2026-12-23T16:05Z

> Handover: landed 4e29dad..64fae33 — `.agents/references/asking-the-person.md` (249 words: rule, five examples, harness-first, `> Owner:` line, append-only evidence), cited from build, debug, verify-evidence, refresh, checkpoint; `/debug` 0.5 proceeds, `/checkpoint` asks no y/n, pre-compact keeps `## Owner`.
> Do not re-derive: the Owner line format is `> Owner: "<words>" | <YYYY-MM-DD> | supersedes <date | Decisions row | none>`; /build is at 3,497 words (limit 3,500) and the build references total is at its 9,600 ceiling; test-doc-conventions pins 'ask the user instead of resetting' and test-e2e-classifier pins 'do not choose one'.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: none

### Slice 2/2 — Resume and stop runs
- [ ] Resume and stop runs — an eval suite beside `evals/resume/` proving a resumed build asks nothing, a paid step still stops and a no-retry limit holds
