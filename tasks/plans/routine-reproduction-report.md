## Plan: routine reproduction report — escalate, hold, and unblock
> Spec: specs/routine-reproduction-report.md
> Approved by direct `/build` request on 2026-09-12.

- [x] TDD: investigation hold configuration and selector enforcement -> add escalation-label config/default validation, additive label provider operation, authoritative readback, select/claim/workflow exclusion, and rollout guidance; mirror skill files (AC3, AC4, AC8, AC11, AC13)
- [x] TDD: structured blocker upsert outcomes -> expose `UpsertResult` behind the compatible public wrapper, preserve labels and terminal/held blockers, and distinguish unknown creation from confirmed external publication followed by index failure (AC6, AC7, AC12)
- [x] TDD: escalation command and ordered reporting -> add the validated `escalate` CLI/request v1, safe payload parsing, hold/readback/blocker/comment coordination, dry-run behavior, retained run artifact, and every partial-failure result (AC2, AC5–AC10, AC12)
- [x] TDD: routine integration and retained execution evidence -> update every debug/build/verify/wrap-up/sweep entry and stop path, run isolated reproduced/fixable and escalation scenarios, preserve canonical/Claude parity, and record e2e evidence (AC1, AC2, AC9, AC13, AC14)
