## Plan: Jplugin Star Map Solar System Viewer
> Spec: specs/solar-system-viewer.md
- [x] Jplugin Star Map Solar System Viewer <!-- task-id: plan.specs-solar-system-viewer-md --> ([#702](https://github.com/Joaovsales/jplugin-agentic-development/issues/702))

### Slice 1/7 — Public release media
- [x] Public release media — Acquire and credit all eight planet maps and the advanced pilot media, then validate the committed derivatives offline.
> Dispatched: attempt 1 · gate base 2878f29c02b462dde5d1e8041480552826c5fb3a · 2027-01-01T17:29:01Z · returned 2027-01-01T17:37:00Z
> Handover: landed 9dd0bd57..a55ff2b1 — Added 24 budgeted media derivatives (`1,461,143` B total) and `docs/map/assets/manifest.json`, `scripts/map_assets.py` offline validator/projector, and `tests/test-map-assets.sh` (17 passed).
> Do not re-derive: All 8 planet globes (Mercury/Venus/Earth/Mars/Uranus/Neptune 1K + Jupiter/Europa/Saturn 1K/2K/detail + Saturn rings + 4 photo pairs) are verified and tracked; `validate_map_assets(repo, tracked)` and `build_pilot_assets(validated)` and `copy_asset_files(repo, out, validated)` are the public entry points in `scripts/map_assets.py`.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: none | untouched: none | gate-integrity: clean | diff-stat: +1232 -0 | prod +1051 -0 | test +181 -0 — as expected

### Slice 2/7 — Celestial data
- [x] Celestial data — Resolve placements from roles and named worlds, validate disjoint astronomical parent records and cover both miniature build paths with an Improve Tour fixture. Publish only runtime data and approved media.
> Dispatched: attempt 1 · gate base 325b19d9d4a880167792e3b5bf0bd5222f2b8e10 · 2027-01-01T17:35:28Z · returned 2027-01-01T17:45:00Z
> Handover: landed a55ff2b1..5b33b1f4 — Added `docs/map/celestial.json` (12 worlds, 10 distinct orbits, Vesta shortcut), `docs/map/moon-catalog.json` (16 roles, 5 non-world parents, 54 moons, 45 seeded), `scripts/map_inventory.py`, updated `scripts/build-map.py` (manifest-backed resolution + allowlisted `copy_page` + legacy fallback), and `tests/test-map.sh` (35 passed, 1 browser skip without `PLAN_PAGE_PYTHON`).
> Do not re-derive: `map_inventory.resolve_inventory` emits `celestial` schema 1 and drives `phases`/`rings`/`core` from role->world->group; `copy_page(repo, out, assets)` copies only `RUNTIME_ALLOWLIST` + validated assets. Note for Slice 3: in `docs/map/map.css`, `body.list.detail #list` currently applies `margin-right` only at `min-width:901px`, so at `720px` tablet `#panel` covers `#list` col 3 (`newcomer` in `$SMALL`) when `#tour` is open — fix in Slice 3 (`docs/map/map.css`).
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: none | untouched: none | gate-integrity: findings (2) ASSERTION_DELETED tests/test-map.sh:58,59 (replaced by manifest-backed & legacy assertions per AC2) | diff-stat: +1845 -15 | prod +1746 -13 | test +99 -2 — prod-heavy

### Slice 3/7 — Named navigation
- [x] Named navigation — Show natural moons, borrowed moons and shortcut targets in 3D and the mobile List, including the guided Tour, full-width Dysnomia blocks, orbit pause, filtered connections and contextual return. Provision verified WebGL fixtures on both CI runners.
> Dispatched: attempt 1 · gate base 7e0fadf127127350da6821958b33322192152aba · 2027-01-01T17:39:39Z · returned 2027-01-01T17:56:18Z
> Handover: landed 5b33b1f4..6a0813a3 — Rewrote `docs/map/index.html`, `docs/map/map.css` (fixing the 720px tablet list margin overlap), and `docs/map/map.js` with named worlds, distinct orbits, orbit pause/resume without jump, filtered route diagram (`main`/`all`), natural/borrowed/provisional badges, Vesta shortcut, Dysnomia 4-block card (`>= 85%` block width), Guided Tour 8 stops, and mobile 390px List default. Updated `tests/fixtures/map/check_page.py`, added `tests/fixtures/map/check_webgl.py` (`--provision-vendor` SHA-384 verification + offline WebGL2 smoke), wired vendor provisioning into `.github/workflows/tests.yml` & `tests-windows.yml`, and updated `tests/test-map.sh` (42 passed, 0 failed).
> Do not re-derive: `window.pilotEvidence()` (enabled via `?test`) exposes `worldCount`, `tracks`, `positions`, `camera`, `savedCamera`, `skills`, `lanes`, `revision`, `renderer`, `mode`, `paused`, `flying`, `links`, and `guide`; `STAR_MAP_VENDOR_DIR=/tmp/star-map-vendor` holds the 9 SHA-384-verified vendor scripts locally; `model()` filters by `core`/`phases`/`rings` placement so `check_page.py`'s sabotage fixture continues failing on missing phase skills.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: none | untouched: none | gate-integrity: findings (3) GATE_CHANGED .github/workflows/tests.yml,.github/workflows/tests-windows.yml (in surface), SKIP_ADDED tests/test-map.sh:199 (when STAR_MAP_VENDOR_DIR unset without REQUIRE_BROWSER=1) | diff-stat: +1230 -257 | prod +752 -257 | test +478 -0 — balanced

### Slice 4/7 — Planet maps and pilot materials
- [x] Planet maps and pilot materials — Bind eight credited globe maps progressively, preserve distinct tracks, and verify the advanced three-body tiers and fallbacks.
> Dispatched: attempt 1 · gate base bf3530c08c2665aad9d642478bc00a723a3b48da · 2027-01-01T17:56:41Z · returned 2027-01-01T18:08:13Z
> Handover: landed 6a0813a3..2a062cbf — Added `docs/map/pilot-materials.js` (`loadPilotMaterial`, `configureTexture`, `createBodyMaterial`, `applyRadialRing`, `updatePilotShaders`), added `<link rel="modulepreload" href="pilot-materials.js">` in `docs/map/index.html`, wired progressive first-group + 1-per-frame deferred overview queue, priority promotion, List/background pause, max-1 2K inspection eviction, `reset3D()` cleanup, surface credits, and telemetry into `docs/map/map.js`, and added startup gzip-9 budget + full cold/deferred/eviction/failure/reduced-motion tests in `tests/test-map.sh` & `tests/fixtures/map/check_webgl.py` (44 passed, 0 failed).
> Do not re-derive: `D.pilotAssets.bodies` drives generic `standard_globe`/`gas_giant`/`icy_rock` profiles without body-ID special cases in `pilot-materials.js`; `bodyTargets` maps `europa` to `nodes.tdd.core`; `window.pilotEvidence()` exposes `startup`, `requests`, `slots`, `meshes`, `residentInspection`, and `ring`; startup gzip-9 payload is within the 75,204 B cap.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: none | untouched: none | gate-integrity: findings (1) ASSERTION_DELETED tests/test-map.sh:41 (expanded allowlist assertion to include pilot-materials.js) | diff-stat: +785 -4 | prod +494 -3 | test +291 -1 — balanced

### Slice 5/7 — Photo inspection
- [x] Photo inspection — Show lazy, attributed photos and accessible high-resolution inspection.
> Dispatched: attempt 1 · gate base b9a843f96d987223e01095e02d61e9c9571a8b11 · 2027-01-01T18:08:13Z · returned 2027-01-01T18:14:48Z
> Handover: landed 2a062cbf..fde0dccc — Added accessible `#lightbox` modal (`docs/map/index.html`, `docs/map/map.css`), `renderPhoto(card, intent, { document, loadImage, signal })`, lazy visible-only panel photo mounting, keyboard focus restore on Escape, and 404/decode fallback (`docs/map/map.js`); added `tests/fixtures/map/check_photos.py` on a `/star-map/` prefixed origin and wired into `tests/test-map.sh` (46 passed, 0 failed).
> Do not re-derive: `window.pilotRenderPhoto` exposes `renderPhoto` under `?test`; `#lightbox` focuses `#lb-close` on open and restores focus to the triggering `[data-inspect-photo]` button on Escape; preview/inspection photos load via `fetch` + `Blob` object URL so abort cancels network & revokes URLs cleanly.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: none | untouched: none | gate-integrity: clean | diff-stat: +447 -6 | prod +198 -6 | test +249 -0 — balanced

### Slice 6/7 — Inventory evolution
- [x] Inventory evolution — Resolve stable identities, functional roles and sourced moon choices with preview-compatible warnings for suggestions and exhaustion, PR lifecycle validation and renderer parity.
> Dispatched: attempt 1 · gate base 862b3bdbe040a3ec9f0470fb3b29967d64744676 · 2027-01-01T18:15:15Z · returned 2027-01-01T18:24:39Z
> Handover: landed fde0dccc..21c0badc — Extended `scripts/map_inventory.py` with `suggest` CLI, `validate-transition` CLI, deterministic v2 `inventory` projection (`snapshot_schema: 2`), and `moon-suggestion` / `moon-catalog-exhausted` / `map-role-unresolved` warnings; emitted `snapshot_schema: 2` and `inventory` in `scripts/build-map.py`; updated `docs/map/map.js` (`stableIdOf`/`slugOfId` lookup, `data-stable-id`/`data-moon-status`/`data-target` parity, `inventoryParity` telemetry) and wired `validate-transition` into `.github/workflows/map-preview.yml`; wrote TDD suite `tests/test-map-inventory.sh` (39 passed), updated `check_page.py` & `check_webgl.py`, and fixed PR #701's `tests/test-map-preview.sh` workflow fixture to copy `map_assets.py` & `map_inventory.py` alongside `build-map.py` (97 passed in `test-map-preview.sh`, 46 passed in `test-map.sh`).
> Do not re-derive: `build-map.py` emits `snapshot_schema: 2` and `inventory` whenever `celestial.json` & `moon-catalog.json` are tracked; `_load_site_snapshot` in `map_inventory.py` intentionally checks `map-data.json` only so `map_preview.py`'s `bad_val` missing-`index.html` gate fires at `snapshot-compare`; `moon-catalog.json` & `celestial.json` required no further changes from Slice 2.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: tests/test-map-preview.sh | untouched: docs/map/moon-catalog.json, docs/map/celestial.json | gate-integrity: findings (1) GATE_CHANGED .github/workflows/map-preview.yml (in surface) | diff-stat: +794 -18 | prod +371 -18 | test +423 -0 — balanced
> [SURFACE] +tests/test-map-preview.sh | reason: PR #701's wf-sim fixture in tests/test-map-preview.sh copied scripts/build-map.py without sibling modules scripts/map_assets.py and scripts/map_inventory.py needed by Slices 1, 2, and 6.

### Slice 7/7 — Release evidence
- [x] Release evidence — Reconcile the Star Map spec and record browser and WebGL verification evidence.
> Dispatched: attempt 1 · gate base 2210828247eccf800d831afe843b662bc61cf7c6 · 2027-01-01T18:25:11Z · returned 2027-01-01T18:31:16Z
> Handover: landed 21c0badc..b3be4fa5 — Reconciled `specs/star-map.md` with the shipped 8-planet Solar System Map, progressive/pilot materials, lazy photo cards, `snapshot_schema: 2` inventory, and `validate-transition` PR preview; captured Playwright Chromium WebGL2 screenshots (`tasks/e2e-artifacts/21c0badc/*.png`) across all 8 planet inspections, Europa, Dysnomia desktop & 390px, lightbox, mobile offline List, and v3 reference (`solar-system-webgl-v3.html`), and recorded measured startup/load/fallback metrics in `tasks/e2e-log.md`; `e2e_evidence.py check` exited 0 and `tests/test-map.sh` passed (46 passed, 0 failed).
> Do not re-derive: All 7 slices are closed (`[x]`); `tasks/e2e-artifacts/` stays gitignored per repository policy while `tasks/e2e-log.md` carries the append-only release verification walkthrough.
> Outcome: agent_result=True verification_result=True slice_result=True SUCCEEDED
> Surface: undeclared: none | untouched: none | gate-integrity: clean | diff-stat: +102 -17 | prod +102 -17 | test +0 -0 — balanced
