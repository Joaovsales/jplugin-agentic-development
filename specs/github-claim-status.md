---
implementation_paths:
  - .agents/skills/task-registry/scripts/task-registry.py
  - .agents/skills/task-registry/scripts/registry/config.py
  - .agents/skills/task-registry/scripts/registry/providers/github.py
  - .agents/skills/task-registry/templates/task-tracking.md
  - tests/fixtures/task-registry/gh
  - docs/task-tracking.md
---

# Spec: GitHub claim status

> Superseded by specs/routine-agnostic.md: `claim`, the claim label and native status mirroring are gone. The text below is kept as history.

## Summary

A successful GitHub issue claim keeps the configured claim label. Native issue status mirroring is opt-in per repository; when enabled and supported, the claim sets the status to `In progress`. Claim retries repair a missing native status without overwriting `In review` or later statuses. Local providers retain their local claim writes, while dry runs perform no writes.

## Behavior

GitHub claim eligibility, label choice and approval remain unchanged. Native status mirroring is opt-in through `[routines] mirror_claim_status = true`; absent or false settings make no status-mirroring reads or writes. When enabled, a successful claim requests native `In progress` only when a fresh read finds the issue open and its status unset, `Backlog`, or `Todo`. A 200 response with a null status is a non-fatal unsupported-preview skip; a failed write reports that the label succeeded and leaves status repair available. Existing `In review` and later statuses are preserved.

An already-claimed retry verifies routine ownership independently of the claim label. Without approval, it remains a successful no-op and explains that repair requires `--approve`. A closed issue is never newly claimed, status-mirrored, or attributed when the fresh status read finds it closed. When GitHub Actions provides a matching `GITHUB_REPOSITORY`, canonical `GITHUB_SERVER_URL=https://github.com`, ASCII decimal run ID, and a loaded issue URL that verifies the GitHub.com provider target, a concise claim comment links to that run independently of status API failures; attribution requests explicitly bind to that verified host. Serial retries deduplicate by run and authenticated GitHub user only when the exact managed marker line and generated standalone run URL line remain intact; added notes elsewhere in the comment are allowed. Reformatting or replacing either managed line, including replacing the generated URL line with Markdown, is an edit to the managed portion and is outside the retry deduplication guarantee. Concurrent invocations of the same run may both read history before either posts and create duplicate comments; no lock or external coordination is used. Malformed or mismatched Actions context is skipped silently. If comment history is truncated or the authenticated author cannot be verified after context validation, attribution is skipped with a warning and the claim succeeds.

## Inputs

The existing claim command, optional `[routines] mirror_claim_status` boolean, and optional standard GitHub Actions environment variables.

## Outputs

The existing claim result always reports the configured label write. Native status results appear only when opted in. A partial status failure identifies the successful label write; optional attribution outcomes remain independent.

## Edge Cases

- An issue already in `In review`, `Done`, or another status beyond `Backlog`/`Todo` keeps that status.
- A successful label write followed by a status read or write failure is reported as partial success; an eligible Actions attribution is still attempted, and retry can set status without duplicating the label or run comment.
- A status failure does not suppress independently eligible run attribution; repairing status on retry does not duplicate its comment.
- A status update ignored by a repository outside the preview is a non-fatal unsupported-status skip; an HTTP error remains a partial failure repairable by retry.
- An issue found closed during the initial read is refused before a fresh label write. If the fresh status read finds it closed after the initial claim read, status and attribution writes are skipped; a status API error does not suppress otherwise eligible attribution.
- An absent or false `mirror_claim_status` setting skips all status-mirror reads and writes while leaving claim labels and optional attribution unchanged.
- A comment lookup over its safe page cap or without authenticated-user identity skips the optional comment without failing the claim.
- A failed label write does not attempt status or comment writes.
- Missing, malformed, or mismatched runtime URL inputs produce no comment; only the exact canonical GitHub.com server URL and ASCII decimal run IDs are accepted.
- Serial retries deduplicate comments by run and authenticated author while the exact managed marker and generated standalone run URL lines remain intact; added notes elsewhere are allowed. Reformatting or replacing a managed line is outside the retry guarantee. Concurrent invocations can race between history lookup and comment creation and may duplicate a comment.
- Local providers and dry runs make no GitHub writes.

## Decisions

| # | Question | Decision | Source | Why |
|---|---|---|---|---|
| 1 | Which API expresses native issue status? | REST `PATCH /issues/{number}` with `status: In progress`; verify the returned status. | user + current GitHub docs | The endpoint documents statuses in public preview and says unsupported repositories may ignore the field. |
| 2 | Which runtime URL is shareable? | Only a matching GitHub.com Actions repository/run URL when the loaded issue URL verifies the provider host and repository; bind comment API calls to that verified host. | user | Orca IDs, foreign HTTPS origins and unverified attribution are prohibited. |
| 3 | Which statuses may be changed on retry? | Only missing, `Backlog`, or `Todo`. | assumed | This repairs partial status writes while preserving review and later progress. |
| 4 | Can the status write be made conditional on the fresh issue state? | No; read immediately before `PATCH`, skip closed issues, and document the residual race. | assumed | GitHub documents conditional headers for safe reads and says unsafe-method conditionals are unsupported. |
| 5 | When is an Actions comment safe to post or deduplicate? | Matching GitHub.com repository/run URL and verified provider target, complete comment lookup, and authenticated GitHub user identity; otherwise skip. Dedupe only when the exact marker line and generated standalone run URL line remain intact; added notes elsewhere are allowed. | user | This prevents foreign-origin links, spoofed markers, and duplicate comments while limiting retry dedupe to the managed comment content. |
| 6 | Is native status mirroring enabled by default? | No; a repository must set `[routines] mirror_claim_status = true`. | user | The owner chose per-repository opt-in; absent and false settings leave native status untouched. |

## Risks

| ID | Risk | Likelihood | Impact | Mitigation | Slice |
|---|---|---|---|---|---|
| R1 | A concurrent close or later-status change lands after the fresh GET but before `PATCH`. | L | M | Skip already-closed/non-queue states and report that GitHub REST does not support conditional PATCH. | 1 |
| R2 | An Actions `GITHUB_TOKEN` may not be authorized for `GET /user`, preventing verification of the authenticated comment author. | M | L | Skip optional attribution with a warning while allowing the claim; track a follow-up to assess a trustworthy Actions identity path. | 1 |
| R3 | Concurrent invocations for the same Actions run can both read comment history before either posts. | M | L | Keep serial retry dedupe; document that the API flow is not atomic and does not prevent concurrent duplicate comments. | 1 |

## Acceptance Criteria

- AC1: A new eligible GitHub claim always writes the configured label; it requests native `In progress` only when `mirror_claim_status` is true.
- AC2: Existing `In review` and later statuses are not reset, including on an idempotent retry.
- AC3: A failed status read or write after a successful label write reports partial success; eligible attribution is still attempted and retry can repair status.
- AC4: A valid matching Actions run URL with canonical GitHub.com server and ASCII decimal run ID creates one concise comment; serial retries deduplicate when the exact managed marker and standalone generated run URL line remain intact, including when notes are added elsewhere; private or malformed runtime values create no comment.
- AC5: Dry runs and local-provider claims perform no GitHub writes, and existing eligibility and approval gates remain intact.
- AC6: Focused fake-CLI regression evidence exercises the actual CLI without mutating a real issue.
- AC7: Unsupported status responses are non-fatal; status request failures preserve the successful label, report partial failure, and do not block eligible attribution or retry repair.
- AC8: Closed issues and retries owned by another routine trigger no status or attribution writes; a fresh status read that finds a closed issue skips attribution; an unapproved already-claimed retry remains a successful no-op.
- AC9: Serial comment dedupe is run-scoped and authenticated-author-scoped while the exact managed marker and standalone generated run URL line remain intact; another run by the same author may comment; truncated history and foreign HTTPS origins skip attribution without failing the claim. Reformatting or replacing a managed line with arbitrary Markdown is outside the retry guarantee. Concurrent invocations may race and duplicate a comment as documented in Risks.
- AC10: Missing and explicit false settings cause no native status-mirror API reads or writes; run attribution remains separately available; explicit true retains guarded mirroring behavior.

## Implementation Paths

- `.agents/skills/task-registry/scripts/task-registry.py` — claim orchestration, safe retries and runtime URL selection.
- `.agents/skills/task-registry/scripts/registry/config.py` — load the per-repository, opt-in mirror setting with a false default.
- `.agents/skills/task-registry/scripts/registry/providers/github.py` — GitHub status and deduplicated comment operations through REST.
- `.agents/skills/task-registry/templates/task-tracking.md` — document the opt-in configuration switch.
- `tests/test-routine-selectors.sh` — actual CLI regression coverage against its fake `gh` provider.
- `docs/task-tracking.md` — document configured claim label behavior and native status preview limitation.

## Build Order

Sizing: 1 slice. Ceiling: per `slice/references/sizing.md`. Over: none.

| # | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size |
|---|-------|----------|---------|------------|-----|--------|------|
| 1 | GitHub claim write | Opt-in native status, safe retry, optional Actions comment, focused fake-CLI evidence and contract note | `.agents/skills/task-registry/scripts/task-registry.py`, `.agents/skills/task-registry/scripts/registry/config.py`, `.agents/skills/task-registry/scripts/registry/providers/github.py`, `.agents/skills/task-registry/templates/task-tracking.md`, `tests/test-routine-selectors.sh`, `tests/fixtures/task-registry/gh`, `docs/task-tracking.md` | — | 1–10 | `bash tests/test-routine-selectors.sh` | 7 files · 1 system · 10 ACs |

## Plan

Invoke `/build` for `specs/github-claim-status.md`.
Plan: `## Plan: GitHub claim status` in `tasks/plans/github-claim-status.md`, 1 slice, ready set 1.
Files: `.agents/skills/task-registry/scripts/task-registry.py`, `.agents/skills/task-registry/scripts/registry/config.py`, `.agents/skills/task-registry/scripts/registry/providers/github.py`, `.agents/skills/task-registry/templates/task-tracking.md`, `tests/test-routine-selectors.sh`, `tests/fixtures/task-registry/gh`, `docs/task-tracking.md`.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: use PATCH issue status only when lower or absent and verify API response; comment only with validated matching Actions run URL; label success remains retryable on status failure.
