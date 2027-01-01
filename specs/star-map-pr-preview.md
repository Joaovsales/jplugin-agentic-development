---
implementation_paths:
  - .github/workflows/map-preview.yml
  - .github/workflows/map.yml
  - scripts/map_preview.py
  - tests/test-map-preview.sh
  - specs/star-map.md
  - tasks/e2e-log.md
---

# Spec: Star Map PR previews

> Origin: owner request
> Review: run 1 · 8 findings — 8 applied, 0 declined, 0 open · spec 11b2e31a49eb · star-map-pr-preview.review.md

## Summary

Each eligible PR receives a browsable preview and a readable map diff built with the existing Star Map generator. This delivery precedes any planned viewer redesign and uses the current skills and lane inventory. Trusted Pages publication remains a fresh build from master.

## Behavior

Generate base and candidate Star Map snapshots and compare their inventories. The [existing Star Map spec](star-map.md) defines the 3D map, Tour, Simplify and List. A canonical group is one inventory placement declared by the generator: Core, one of its ordered workflow phases, or a companion ring such as Toolkit. Lanes are ordered command chains read from the lane catalog. The offline List is a separate static preview organized by those groups, with lanes shown as ordered chains. The full artifact includes the existing 3D map and List. A separate future viewer specification may define optional visual hosts, named moons and reviewed claims (an accepted association between a stable skill ID and a real moon).

## Inputs

- Exact pull request event base, head and merge-result commit SHAs and their tracked input trees.
- Generated `map-data.json` using the legacy inventory contract or the explicit enriched schema below.
- The trusted `master` checkout and the existing Pages workflow configuration.

## Outputs

A workflow job summary and a single seven-day artifact provide commit provenance, an inventory diff, a standalone offline List and a separately labeled full site. Generated outputs live in the job workspace and artifact. Trusted Pages regenerates its own site.

## System design

`scripts/build-map.py` owns snapshot generation, canonical groups and placement. The task registry owns lane definitions. `scripts/map_preview.py` validates and compares snapshots, and renders isolated review artifacts. The PR and Pages jobs have separate permissions and concurrency groups.

## Component contracts

### Snapshot input and validation

`version` remains the package version. A snapshot with no `snapshot_schema` (or integer `snapshot_schema: 1`) uses the existing schema: top-level `skills` by slug with `name`, `description`, `files`, `calls` and `calledBy`; `core.skills`, `phases[]` and `rings[]` with the latter two carrying `id`, `name`, `skills[]`; and `lanes[]` with `name`, `kind`, `chain[]`, `ends` and `file`. Keep the existing generator output in this delivery. Return nonzero for invalid types, duplicate JSON keys, duplicate group IDs, a skill with anything other than one placement, unknown placement or skill-call targets, or a lane command without an active skill. Report source and offending value. Legacy stale entries that the generator has already dropped from the published inventory remain generator warnings. They cannot appear as active placements in a valid snapshot.

A future producer may emit integer `snapshot_schema: 2`, retaining the legacy fields and adding `inventory` with the following required fields:

| Field | Shape and meaning |
|---|---|
| `skills` | Object keyed by stable skill ID. Each value is `{slug, group, role, host, moon, status, source}`. `slug` resolves to one legacy skill, `group` matches that skill's canonical placement, `role` is its canonical function, `host` is its visual host ID and `source` is its tracked SKILL.md path. `status` is `named` or `provisional`. `moon` is a real catalog ID for `named` and null for `provisional`. |
| `aliases` | Object from inactive command slugs to active stable skill IDs. No alias shadows an active command. |
| `claims` | Object from moon catalog ID to owning stable skill ID. Exactly one claim per named skill, agreeing with `skills`. |
| `warnings` | Array of `{code, skill_id, source, message}`, where `skill_id` may be null and any non-null ID is active. |

Require a one-to-one match between legacy skills and enriched skills and reject dangling aliases, mismatched groups, reused moons, claim/status disagreement, and missing required fields. Unknown major versions and an `inventory` object without schema 2 fail with the supported versions in the diagnostic. Additional fields in a supported schema can be ignored. Producer-specific validation of host IDs, astronomical facts, source files and the moon catalog remains with the viewer generator.

### Comparator and artifact

`python3 scripts/map_preview.py --base-site BASE --candidate-site CANDIDATE --base-sha BASE_SHA --head-sha HEAD_SHA --candidate-sha MERGE_SHA --out OUT` consumes each site's `map-data.json` and requires `index.html` alongside it. Require three full lowercase Git SHAs and verify the base and candidate SHAs agree with their snapshots' embedded commit prefixes. `python3 scripts/map_preview.py --validate-site SITE` runs the same single-snapshot and `index.html` validation without writing files. Errors exit nonzero and identify the source or path.

A successful comparison writes `OUT/summary.md`, `OUT/diff.json`, `OUT/index.html` and `OUT/site/**` (the candidate site). The first summary line gives base, head and candidate SHAs. The root HTML uses one heading, provenance, counts, semantic sections by canonical group with skill command and description, a section of lane chains, and a local link to `diff.json`. It opens via `file://` and contains no scripts, event handlers, remote resources or HTML from snapshot fields. Label the entire PR preview artifact (`index.html`, `diff.json` and `site/`) as untrusted PR content in the workflow summary, `summary.md` and static List, for optional use only in an isolated local viewer or server: on `pull_request`, the comparator and workflow run from the PR candidate checkout, so the artifact does not carry trusted-host isolation guarantees. Treat generator stdout and diagnostics as untrusted as well.

`diff.json` v1 contains exactly `schema_version: 1`, `provenance: {base_sha, head_sha, candidate_sha}`, `snapshot_schemas: {base, candidate}`, `counts: {skills: {base, candidate}, lanes: {base, candidate}, changes}` and `changes`. Each change is `{entity, key, kind, before, after, fields}`. `entity` is `skill`, `group`, `lane`, `alias`, `claim` or `warning`. `kind` is `added`, `removed` or `updated`; unavailable sides are null and `fields` lists changed normalized keys for updates, otherwise empty. Skill records include slug, group, description, source, files, and enriched ID, role, host, moon and status where available. Group records include id, name, kind and phase index where applicable. Lane records include name, chain, kind, ends and source. Alias and claim values are owning stable IDs. Warning records use the v2 shape keyed by the serialized tuple `[code, skill_id, source, message]`. Pair skills by stable ID when both sides have it, otherwise by matching slug. A stable-ID match with a changed slug is an update to `slug`; an unmatched legacy slug is an addition or deletion. On a schema transition, report new fields and claims as enrichment rather than inferring renames or releases. Sort changes by entity, key and kind, fields lexically and preserve semantic lane and phase order. Omit generated timestamps. A no-change diff has `changes: []`.

Escape snapshot-derived data for HTML or Markdown and never interpolate it into executable markup or URLs. Static links use fixed relative artifact paths. Reject traversal, symlinks and non-regular files in the generated candidate tree before copying to a fresh output directory outside either input. Ensure every output resolves inside that directory. The 15 MiB cap applies to all uncompressed output files combined and is checked before upload. A failed build or validation produces a safe summary with a diagnostic and no preview upload.

### PR execution and trusted publication

- Use `pull_request` opened, synchronize, reopened and ready_for_review, without path filters. One GitHub-hosted Ubuntu job, five-minute timeout, `contents: read`, no secrets, privileged handoff or environment. Set `persist-credentials: false` in both checkouts, with paths `base` and `candidate` and refs from the event base SHA and `github.sha`, respectively. Use depth 1 for base and depth 2 for candidate. Require the candidate to be exactly the event merge SHA with exactly two parents in order: event base SHA then PR head SHA. A missing or stale merge ref fails with the expected SHAs and an instruction to refresh the candidate. Cancel obsolete runs by PR number. Keep candidate execution and artifacts in that run only.
- From the workspace, run `python3 base/scripts/build-map.py "$RUNNER_TEMP/base-site" --repo base` and `python3 candidate/scripts/build-map.py "$RUNNER_TEMP/candidate-site" --repo candidate` under a per-run random `::stop-commands::` guard with `::` command lines neutralized in logs. Use candidate `scripts/map_preview.py` and `tests/test-map-preview.sh --fixtures`; the base lacks these on the introducing PR. `--fixtures` runs the snapshot, static preview and trust-wiring cases with no browser or network. Then run the comparator command above (which validates both actual snapshots), independently verify the 15 MiB cap and absence of symlinks in the output directory, prepend workflow provenance and the untrusted-artifact banner before `summary.md` in `GITHUB_STEP_SUMMARY` on success, and upload only the bounded output directory once. Use an explicit failed-validation summary step on failure. No browser setup, map downloads, pushes, comments, or follow-on privileged workflows.
- Keep `.github/workflows/map.yml` as the only Pages route. Run its job only for `github.ref == 'refs/heads/master' && (github.event_name == 'workflow_dispatch' || github.event.repository.has_pages)`. This preserves Pages-disabled push skip and the existing master-only manual setup path even when `has_pages` is false. Keep concurrency. Build with `python3 scripts/build-map.py _site`, then run `python3 scripts/map_preview.py --validate-site _site` before Pages upload. Build or validation failure, including duplicate placements, missing active references or conflicting enriched claims, prevents upload and deploy. No PR artifacts are read.
- An up-to-date required check or merge queue remains a separate owner decision. The trusted build always validates the merged inventory, including claims combined by concurrent PRs.

[GitHub pull request events and fork permissions](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request) · [GitHub deployment controls](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/control-deployments) · [GitHub concurrency](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency)

## Edge Cases

- A fork without secrets uses the same read-only job when Actions policy permits it. A blocked fork workflow follows GitHub’s approval policy.
- Concurrent PRs have separate concurrency keys. Updating a PR cancels its obsolete run. Verify merge-result parents and do not report an older event comparison as current.
- An invalid input or unresolved merge produces a useful check failure and leaves trusted deployment unchanged. A commit with no semantic map change still gets its comparison and preview.
- Pages-disabled pushes skip. A manual dispatch is eligible only on master and can bootstrap Pages. A merged candidate is generated anew before publishing. Generated output and previews cause no commits or comments.

## Decisions

| ID | Question | Decision | Why | Source | ADR |
|---|---|---|---|---|---|
| D1 | When to deliver | Ship the preview on the existing viewer first, independently of visual redesign. | Owner requested earlier visibility. | user | no |
| D2 | Where previews appear | Read-only PR summary and expiring artifact. Keep Pages on trusted master. | Supports fork-shaped PRs with separate deployment authority. | assumed | yes |
| D3 | Repository merge settings | Ship the advisory preview first and use the existing trusted deployment validation. A required fresh check or merge queue is a follow-up owner choice after verifying support. | Repository settings are outside the delivery surface. | assumed | yes |

## Acceptance Criteria

- AC1: Fixtures cover changed, unchanged and repeated legacy output, the v1-to-v2 transition, stable-ID rename, claim conflict, unknown schema and malformed snapshots. Outputs validate SHA provenance and exact diff keys. The standalone List opens offline. Injection fixtures verify escaping and absence of executable markup or remote resources. Traversal, symlinks, non-regular files and oversized outputs fail before upload.
- AC2: Workflow checks cover fork-shaped events, read-only permissions, candidate-script provenance, both checkouts and parent mismatch, per-PR cancellation and artifact bounds. Both build failures and validation failure leave an actionable summary and skip the upload. A successful run labels the full site as PR content. No privileged PR handoff exists.
- AC3: Trusted master independently builds and validates before Pages upload. Test master push with Pages enabled and disabled, manual dispatch on master even before Pages is enabled, non-master manual dispatch, and validator failure preventing upload. Record user-facing evidence for the PR summary, offline preview and trusted route in a safe test context.

## Implementation Paths

```tree
.github/workflows/
  map-preview.yml  + Read-only PR preview jobs
  map.yml  ~ Keep deployment on trusted master
scripts/
  map_preview.py  + Normalize, diff and render snapshots
tests/
  test-map-preview.sh  + Reproduce snapshot and workflow cases
specs/
  star-map.md  ~ Record the independent preview route
tasks/
  e2e-log.md  ~ Record preview and publication evidence
```

## Build Order

Sizing: 3 slices. Ceiling: per `slice/references/sizing.md`. Over: slice 3 pairs the trusted workflow with its test, living spec and evidence. The single-site validator lands in slice 1.

| # | Slice | Delivers | Surface | Blocked by | ACs | Test first | Verify | Size |
|---|-------|----------|---------|------------|-----|------------|--------|------|
| 1 | Snapshot comparison | Deterministic comparison and offline artifact views for legacy and enriched map data. | `scripts/map_preview.py`, `tests/test-map-preview.sh` | — | 1 | 1 | `bash tests/test-map-preview.sh` | 2 files · 2 systems · 1 AC |
| 2 | PR artifact workflow | Isolated PR generation, bounded runtime and review output, with tested trust boundaries. | `.github/workflows/map-preview.yml`, `tests/test-map-preview.sh` | 1 | 2 | 2 | `bash tests/test-map-preview.sh` | 2 files · 2 systems · 1 AC |
| 3 | Trusted publication | Validate Pages inputs independently and document preview/deployment evidence. | `.github/workflows/map.yml`, `specs/star-map.md`, `tasks/e2e-log.md`, `tests/test-map-preview.sh` | 2 | 3 | — | `bash tests/test-map-preview.sh` | 4 files · 4 systems · 1 AC |

```
Invoke `/build` for `specs/star-map-pr-preview.md`.
Plan: `## Plan: Star Map PR previews` in `tasks/plans/star-map-pr-preview.md`, 3 slices, ready set 1.
Files: .github/workflows/map-preview.yml, .github/workflows/map.yml, scripts/map_preview.py, tests/test-map-preview.sh, specs/star-map.md, tasks/e2e-log.md.
Instructions:
1. `/build`'s pre-flight links the feature issue: one upsert, only when `slice.py link` prints `unlinked <id>`. The planning session filed nothing.
2. Build the ready set, then each slice its blockers release. A slice edits only its Surface in § Build Order.
3. Follow § Decisions: every row is settled. A gap the spec leaves is an `[AMBIGUITY]` line, never a question to the user.
4. Close every slice with a `> Handover:` line; after the last one run `/wrap-up-session`.
Constraints: Start in a clean preview-only worktree in a fresh Antigravity Gemini session. Transfer only the preview spec, its plan and approved public planning artifacts. Keep viewer work and private evidence out of the PR.
Keep PR previews advisory and keep Pages authority on trusted master.
```
