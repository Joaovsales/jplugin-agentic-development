## Plan: Star Map PR previews
> Spec: specs/star-map-pr-preview.md
- [x] Star Map PR previews <!-- task-id: plan.specs-star-map-pr-preview-md --> ([#700](https://github.com/Joaovsales/jplugin-agentic-development/issues/700))

### Slice 1/3 — Snapshot comparison
- [x] Snapshot comparison — Validate versioned snapshots and render deterministic, bounded offline output with commit provenance.
> Dispatched: attempt 1 · gate base a50bd05c6865bfe6960bc2623c01b20a526c6b23 · 2027-01-01T15:35:10Z · returned 2027-01-01T15:38:21Z
> Handover: landed ac79b027..02e2122c — scripts/map_preview.py validates v1/v2 snapshots, compares inventories deterministically, renders summary.md, diff.json, and script-free index.html, and enforces traversal/symlink/15 MiB caps.
> Do not re-derive: map_preview.py requires 40-char lowercase SHAs matching commit[0] prefixes and rejects candidate trees with symlinks, non-regular files, or >15 MiB uncompressed output before writing OUT.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: clean (undeclared: none, untouched: none); gate integrity: clean; diff-stat: +1205 -0 | prod +748 -0 | test +457 -0

### Slice 2/3 — PR artifact workflow
- [x] PR artifact workflow — Verify merge parents and generate both snapshots in an isolated read-only PR job.
> Dispatched: attempt 1 · gate base 51a6c462eb2903a518b28c7e700eed161bc8f7c3 · 2027-01-01T15:38:40Z · returned 2027-01-01T15:40:49Z
> Handover: landed 02e2122c..9926c6cc — .github/workflows/map-preview.yml runs read-only on PR events with 5-minute timeout, per-PR concurrency cancellation, dual checkouts (depth 1 base, depth 2 candidate, persist-credentials: false), exact merge-parent verification, candidate-script provenance, failure summary, and success-only 7-day bounded upload.
> Do not re-derive: candidate/tests/test-map-preview.sh --fixtures runs inside the PR workflow with no browser or network and verifies both snapshot contracts and workflow trust boundaries.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: clean (undeclared: none, untouched: none); gate integrity: GATE_CHANGED .github/workflows/map-preview.yml (declared in surface); diff-stat: +210 -0 | prod +102 -0 | test +108 -0

### Slice 3/3 — Trusted publication
- [x] Trusted publication — Rebuild and validate trusted master before Pages upload and record safe walkthroughs.
> Dispatched: attempt 1 · gate base c9065743804f5a575efda69861d1bfa5ed0f2b9b · 2027-01-01T15:41:33Z · returned 2027-01-01T15:44:06Z
> Handover: landed 9926c6cc..5b7a2e20 — .github/workflows/map.yml guards master-only Pages upload and manual dispatch, validates _site with map_preview.py --validate-site before upload, specs/star-map.md records the independent preview route, and tasks/e2e-log.md records verified CLI and Chromium walkthroughs.
> Do not re-derive: map.yml keeps has_pages push skip and master-only workflow_dispatch bootstrap and fails closed on any validation error before actions/upload-pages-artifact@v3.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: clean (undeclared: none, untouched: none); gate integrity: GATE_CHANGED .github/workflows/map.yml (declared in surface); diff-stat: +103 -9 | prod +54 -9 | test +49 -0
