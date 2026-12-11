## Plan: GitHub claim status
> Spec: specs/github-claim-status.md
- [x] GitHub claim status <!-- task-id: plan.specs-github-claim-status-md -->

### Slice 1/1 — GitHub claim write
- [x] GitHub claim write — Native status, safe retry, optional Actions comment, focused fake-CLI evidence and contract note

> Handover: opt-in revision adds `[routines] mirror_claim_status` (absent/off skips status API calls); labels and optional attribution remain independent. Explicit on retains unsupported/null handling, closed-state and ownership guards, approved retry repair, canonical GitHub.com/ASCII run validation, and authenticated run-scoped attribution. Follow-up fixes bind attribution calls to the provider host, skip unknown or GHES targets, clarify silent malformed-context behavior, and cover local claims, failed labels, repository mismatches, malformed status responses, null marker authors, every attribution host flag, malformed comment pages/entries, and invalid issue references confined to optional attribution. Focused fake CLI passes 497 assertions; affected and full suites passed through `cached-suite.sh`. The GET-to-PATCH status race, concurrent same-run comment race, and Actions `GITHUB_TOKEN` `/user` limitation remain documented. No real issue was mutated; the independent review left one advisory fixture-helper refactor unchanged.
