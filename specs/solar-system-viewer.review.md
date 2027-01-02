# Review record: specs/solar-system-viewer.md
> Run: 3 · general-purpose · dispatch ctx_b4f4a840ac3f · spec 41181c53455b

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | comprehension | SHOULD-FIX | 95 | gated_auto | agent | applied | — |
| 2 | zoom-out | SHOULD-FIX | 95 | gated_auto | agent | applied | — |
| 3 | readiness | MUST-FIX | 100 | gated_auto | agent | applied | — |
| 4 | readiness | SHOULD-FIX | 95 | gated_auto | agent | applied | — |
| 5 | readiness | SHOULD-FIX | 95 | gated_auto | agent | applied | — |
| 6 | readiness | SHOULD-FIX | 90 | gated_auto | agent | applied | — |
| 7 | readiness | NITPICK | 100 | gated_auto | agent | applied | — |
| 8 | design | MUST-FIX | 100 | gated_auto | agent | applied | — |
| 9 | design | MUST-FIX | 100 | gated_auto | agent | applied | — |

## Report

~~~
review-nonce: 74efa504254a6ba05e04e753375e9a1d

What this proposes: This spec upgrades Jplugin's Star Map into a Solar System viewer by replacing unnamed phase planets and generic skill beads with named astronomical worlds (the Sun, eight distinct-orbit planets, Ceres and Vesta in the Main Asteroid Belt, and Pluto/Haumea on an auxiliary track), 45 named skill moons across 12 lanes, and Vesta as a belt shortcut to `/task-registry` (Pan). It adds three tracked authoring manifests (`docs/map/celestial.json`, `docs/map/moon-catalog.json`, `docs/map/assets/manifest.json`), asset-validation and allowlisted-copy machinery (`scripts/map_assets.py`), and stable-ID/role-based inventory resolution and PR transition checks (`scripts/map_inventory.py`), while retaining the existing legacy placement fallback for manifest-free test fixtures. All eight planets receive equirectangular 1K globe color maps (loading the pilot group of Jupiter, Europa, and Saturn plus its ring first, followed by the other six one per frame under strict startup and cumulative byte caps), while Jupiter, Europa, and Saturn also get 2K inspection maps, linear detail shaders, and four on-demand credited photo cards. The browser UI adds an Explore/Inspect/8-stop Guided Tour model (pausing at stop 4 Dysnomia with a 4-block Elephant/Goldfish card and a non-advancing return to Earth), filtered call-graph links, orbital drift pause/resume, and full mobile/offline List parity, and reconciles `specs/star-map.md` and `tasks/e2e-log.md`.

How the existing system works, per this spec: Today `scripts/build-map.py` reads tracked `.agents/skills/<command>/SKILL.md` files (45 baseline skills), the task-registry lane catalog (12 baseline lanes), and tracked source files, using hardcoded `PHASES`, `RINGS`, and `CORE_SKILLS` tables to map skills onto unnamed phase planets whose `orbitRadii()` radii start at 24 based on word counts, and places unlisted skills in Toolkit. It outputs a static site (`index.html`, `map.css`, `map.js`, `map-data.json`, and `map-files.json`) deployed to GitHub Pages via `.github/workflows/map.yml`, while `tests/test-map.sh` checks inventory, placement, privacy, a `$SMALL` miniature fixture, and an offline List browser check. In the browser (`docs/map/map.js` with pinned Three.js 0.147 and Marked 4.3.0), the 3D scene renders unnamed phase planets, glowing skill beads, temporary file moons (keeping paths past the 3D limit or over 120,000 bytes in the file list), an outer decorative asteroid belt, an Improve Tour, lane trails, a Simplify full-call-graph overlay, breadcrumbs, and scenic station/black-hole/comet destinations, automatically switching to List below 600 px or when WebGL2/Three.js is unavailable. A separate `Star Map PR previews` feature (`specs/star-map-pr-preview.md` and `.github/workflows/map-preview.yml`) handles PR preview diffs independently.

comprehension: 1 finding
zoom-out: 1 finding
readiness: 5 findings
design: 2 findings

1. [SHOULD-FIX | confidence: 95 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:327 — D9 references undefined `should_run_three`, unlocated "approved brief", and "both detector branches" (lens: comprehension)
  evidence: `When calling should_run_three, classify the task as “No 3D generation. Update existing sphere and ring materials.” and use the approved brief’s 3D Intent. This explicitly opts out of both detector branches` (`specs/solar-system-viewer.md:327`) and `The planning artifacts provide a draft brief and a concept` (`specs/solar-system-viewer.md:146`); none of these terms is defined in `specs/solar-system-viewer.md`, `AGENTS.md`, or `tasks/concepts.md`.
  failure: a fresh reader or `/build` session reading only the spec, `AGENTS.md`, and `tasks/concepts.md` cannot locate the module that defines `should_run_three`, its argument signature, what "both detector branches" check, or that "the approved brief" refers to root `DESIGN.md`.

2. [SHOULD-FIX | confidence: 95 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:131-132 — `moon-catalog.json` duplicates world parent records already defined in `celestial.json` (lens: zoom-out)
  evidence: `celestial.json` defines `worlds[id] = {name, kind, group, orbit, rationale, source_url}` (`specs/solar-system-viewer.md:131`), while `moon-catalog.json` duplicates `parents[id] = {name, kind, source_url}` `for astronomical parents, using the same ID and kind as a matching world` (`specs/solar-system-viewer.md:132`).
  failure: changing any of the 12 world-parents (`sun` through `haumea`) requires editing `{name, kind, source_url}` in two manifests instead of inheriting world records from `celestial.json` and storing only non-world asteroid/dwarf-planet parents in `moon-catalog.json`.

3. [MUST-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:120,399 — Slice 2 drops `improve.md` from `$SMALL`, crashing `tests/fixtures/map/check_page.py:66` during Slice 2's Verify outside Slice 2's Surface (lens: readiness)
  evidence: `Adapt this miniature fixture to keep the registry implementation but retain only investigate.md from the lane catalog` (`specs/solar-system-viewer.md:120`) and Slice 2's `Verify` runs `bash tests/test-map.sh` with `Surface` excluding `tests/fixtures/map/check_page.py` (`specs/solar-system-viewer.md:399`); `tests/test-map.sh:88` executes `check_page.py "$TMP/small"` and `tests/fixtures/map/check_page.py:66` executes `improve = next(lane for lane in data["lanes"] if lane["name"] == "improve")`.
  failure: when Slice 2 removes `improve.md` from `$SMALL` and runs `bash tests/test-map.sh` with Playwright available, `check_page.py:66` raises `StopIteration`, failing Slice 2's verify without `check_page.py` in Slice 2's declared Surface.

4. [SHOULD-FIX | confidence: 95 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:120,138 — Slice 2 leaves the `$SMALL` stale-placement warning wording and `tests/test-map.sh:59` update unspecified (lens: readiness)
  evidence: `With the new manifests present, replace legacy placement tables for that path` (`specs/solar-system-viewer.md:138`) and `A well-formed moon reference to a skill missing from the tracked inventory is omitted with a stale-placement warning and exit 0, including in $SMALL` (`specs/solar-system-viewer.md:120`); meanwhile `tests/test-map.sh:59` asserts `assert_contains "$output" "/build is placed in scripts/build-map.py but no longer exists"` from `scripts/build-map.py:169`.
  failure: because `$SMALL` copies the new manifests, `build-map.py` bypasses `PHASES` and no longer emits `/build is placed in scripts/build-map.py`, forcing the Slice 2 builder to invent the new warning text and decide how to split legacy vs manifest-backed fixture checks in `tests/test-map.sh`.

5. [SHOULD-FIX | confidence: 95 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:122-123,402 — `loadPilotMaterial` and `renderPhoto` do not name their owning JS file, and `pilot-materials.js` is omitted from Slice 5's Surface (lens: readiness)
  evidence: `loadPilotMaterial(...)` (`specs/solar-system-viewer.md:122`) and `renderPhoto(...)` (`specs/solar-system-viewer.md:123`) specify signatures without naming a module (`docs/map/pilot-materials.js` vs `docs/map/map.js`), and Slice 5 (`Photo inspection`, AC7) omits `docs/map/pilot-materials.js` from its `Surface` (`specs/solar-system-viewer.md:402`).
  failure: the Slice 4/5 builder must guess which JS module exports each contract, and placing `renderPhoto` in `pilot-materials.js` violates Slice 5's Surface.

6. [SHOULD-FIX | confidence: 90 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:131-132,281-282 — `celestial.json` `orbits` key granularity, `roles[].tags` vocabulary, and `SKILL.md` `map_moon` vs `seed` precedence are left to the builder (lens: readiness)
  evidence: `orbits[id] = {name, kind, phase, rationale}` (`specs/solar-system-viewer.md:131`) does not specify whether `orbits` uses 7 keys (5 phases + `belt` + `auxiliary`) or per-track keys (nor how worlds sharing a phase like Mercury and Venus reference `orbits`); `Proposed vocabulary: routing → Mercury...` (`specs/solar-system-viewer.md:281`) omits the eligible `tags` set per role; and `Optional map_moon takes a free catalog ID compatible with the role when first claimed` (`specs/solar-system-viewer.md:282`) does not state whether changing `map_moon` in `SKILL.md` on a seeded skill overrides `seed` or fails validation.
  failure: the Slice 2/6 builder has to invent the `orbits` key scheme, the `roles[].tags` taxonomy, and `map_moon` conflict handling for seeded skills.

7. [NITPICK | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:275 — Cited line range `.github/workflows/tests.yml:16–54` overruns the file (lens: readiness)
  evidence: `.github/workflows/tests.yml:16–54 runs the Bash test suite on PRs and master pushes` (`specs/solar-system-viewer.md:275`), whereas `.github/workflows/tests.yml` ends at line 50 (`run: bash tests/run.sh`).
  failure: a fresh reader checking lines 51–54 of `.github/workflows/tests.yml` wastes a read looking for nonexistent lines.

8. [MUST-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:85,131-132 — `§ System design` ownership table contradicts `§ Data models` for `celestial.json` and leaves world parents without a single source of truth (lens: design)
  evidence: `§ System design` assigns `Body display, symbolic host, source parent and rationale, phase anchors and orbit encoding text` to `Presentation manifest (new)` (`specs/solar-system-viewer.md:85`), whereas `§ Data models` restricts `celestial.json` to `{schema_version, worlds, orbits, aliases}` and mandates `Reject ... unlisted authoring fields` (`specs/solar-system-viewer.md:127,131`), placing `host` and `parent` in `moon-catalog.json` (`specs/solar-system-viewer.md:132`) and providing no field for `orbit encoding text` or `phase anchors`; meanwhile `worlds[id]` and `parents[id]` overlap on `{name, kind, source_url}` with no stated equality check or winner.
  failure: a builder enforcing `§ Data models`'s unlisted-field check cannot put `orbit encoding text`, `phase anchors`, `symbolic host`, or `source parent` in `celestial.json` as `§ System design` states, and mismatched `worlds[id]` vs `parents[id]` records have undefined precedence.

9. [MUST-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:143-144,282 — PR-diff moon suggestion behaviour contradicts `star-map-pr-preview.md` and Slice 6 wiring, and has no acceptance criterion (lens: design)
  evidence: `§ Inventory evolution` states `The PR diff shows a compatible suggestion or catalog exhaustion` (`specs/solar-system-viewer.md:282`) and defines `scripts/map_inventory.py suggest` (`specs/solar-system-viewer.md:143`), whereas `validate-transition` exits 0 with no output on success (`specs/solar-system-viewer.md:144`), `snapshot_schema: 2` (`specs/solar-system-viewer.md:136`) only carries `{skills, aliases, claims, warnings}`, `scripts/map_preview.py` is excluded from `Implementation Paths` and Slice 6 `Surface` (`specs/solar-system-viewer.md:363-387,403`), and `AC1`–`AC10` never mention `suggest` or PR-diff moon suggestions.
  failure: adding a new skill without `map_moon` in a PR succeeds silently in `validate-transition` while `map_preview.py` cannot read `moon-catalog.json` or call `suggest`, so the promised suggestion never reaches the PR diff and no test checks it.

## Not verified

- `.github/workflows/map-preview.yml` and `scripts/map_preview.py` do not exist in this workspace yet (they belong to `specs/star-map-pr-preview.md`, which lands first per `§ Independent preview delivery`), so Slice 6's workflow hook was checked against `specs/star-map-pr-preview.md` rather than live files.
- Git history commit `af54ab012c753e5d04716e9adabaaaf55f3217d8` and the `map-data.json` baseline (`19,199` bytes gzip-9) could not be queried in the terminal sandbox because the worktree's parent `.git/worktrees` path lies outside the workspace (`index.html` 1,884, `map.css` 3,029, and `map.js` 22,420 bytes gzip-9 matched on the current working tree).
- External release URLs, CDN SRI hashes in `docs/map/index.html`, local `$HOME/AssetsLibrary/references/solar_system/` photos/`CREDITS.md`, and live browser/WebGL rendering of `design/concepts/solar-system-webgl-v3.html` were not checked (no network, out-of-workspace files, or live WebGL session in this review).
~~~

## Review history · runs 2 and 1

# Review record: specs/solar-system-viewer.md
> Run: 2 · general-purpose · dispatch ctx_7a7d011c8032 · spec bf5bda533393

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | comprehension | SHOULD-FIX | 100 | gated_auto | agent | applied | — |
| 2 | zoom-out | SHOULD-FIX | 100 | manual | agent | applied | — |
| 3 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 4 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 5 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 6 | readiness | SHOULD-FIX | 100 | manual | agent | applied | — |
| 7 | design | MUST-FIX | 100 | manual | agent | applied | — |
| 8 | design | SHOULD-FIX | 100 | manual | agent | applied | — |
| 9 | design | SHOULD-FIX | 100 | manual | agent | applied | — |

## Report

~~~
review-nonce: 24f6dfcfb8b19e34a0aa8f5e4dddd0ed
What this proposes: This spec upgrades Jplugin's Star Map static site into a Solar System viewer with named planetary worlds, 45 named skill moons, the Main Asteroid Belt (Ceres and Vesta as a shortcut to Pan), and outer dwarf worlds Pluto and Haumea so the workflow from routing to upkeep is mapped onto memorable bodies while preserving all existing skills, lanes, file links, and List fallback. Jupiter, Europa, and Saturn receive a manifest-validated, 18-file same-origin raster and photo pack loaded lazily within 320 KiB cold-startup and 2,800 KiB total media budgets, while all other bodies use procedural materials. It also adds a guided tour pausing at Dysnomia's review card, filtered connection views, orbital drift/pause, and an inventory-evolution layer (`map_id`, `map_role`, `moon-catalog.json`) that places future unlisted skills on neutral provisional satellites.
How the existing system works, per this spec: Currently, `scripts/build-map.py` reads tracked skill folders, the 12 lanes from the task-registry catalog, and core files, placing known commands via hardcoded `PHASES`, `RINGS`, and `CORE_SKILLS` tables (with unplaced skills in Toolkit and stale placements warned on stderr) to emit `map-data.json` and `map-files.json` alongside `docs/map/` for GitHub Pages deployment. The frontend (`docs/map/map.js` with pinned Three.js 0.147 and Marked 4.3.0) renders unnamed phase planets, glowing skill beads, temporary file moons (linking files over 120,000 bytes to GitHub), an outer decorative asteroid belt, Improve Tour, Simplify overlay, and breadcrumbs. When WebGL2 or Three.js is unavailable or the viewport is under 600 px, it falls back to a keyboard-accessible List view, verified offline by `tests/test-map.sh` and `tests/fixtures/map/check_page.py`.
comprehension: 1 finding
zoom-out: 1 finding
readiness: 4 findings
design: 3 findings

1. [SHOULD-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:109 — Undefined project-specific terms `$SMALL` and `Both set-piece modes` (lens: comprehension)
  evidence: `The existing $SMALL fixture copies the map tree, including the manifests.` (`specs/solar-system-viewer.md:109`); `Both set-piece modes use that shared belt between Mars and Jupiter.` (`specs/solar-system-viewer.md:54`)
  failure: A fresh reader who has only read the spec, `AGENTS.md`, and `tasks/concepts.md` cannot tell what `$SMALL` builds or which two UI modes "Both set-piece modes" refers to (`tests/test-map.sh:44` fixture and `#decoSeg` `Simple`/`Detailed` in `docs/map/map.js:686`).

2. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/solar-system-viewer.md:73 — Overlapping placement sources of truth across `build-map.py`, `celestial.json`, and `moon-catalog.json` (lens: zoom-out)
  evidence: `| Skill folders and lane catalog | Skills, canonical group assignments, lane order and allowed files | scripts/build-map.py:29-42, :144-202 |` and `| Presentation manifest (new) | Body display, symbolic host, source parent and rationale... |` (`specs/solar-system-viewer.md:73-74`); `One role registry owns group and host selection for additions and intentional moves. A conflicting curated host fails the build unless an explicit role migration selects the new host` (`specs/solar-system-viewer.md:116`); `PHASES`, `RINGS`, `CORE_SKILLS` already define skill placement (`scripts/build-map.py:30-42`)
  failure: Moving or adding a skill's group or host requires editing and reconciling `scripts/build-map.py:30-42`, `docs/map/celestial.json`, `docs/map/moon-catalog.json`, and skill frontmatter instead of deriving placement from one canonical registry.

3. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/solar-system-viewer.md:367 — `REQUIRE_BROWSER=1` fails on unprovisioned `STAR_MAP_VENDOR_DIR` in CI workflows (lens: readiness)
  evidence: `Provision the external fixture directory with STAR_MAP_VENDOR_DIR=/absolute/path before Slice 3. ... With REQUIRE_BROWSER=1, missing Playwright, Chromium, WebGL2, the fixture directory, an expected file or an SRI match fails nonzero.` (`specs/solar-system-viewer.md:367`); CI runs `REQUIRE_BROWSER: "1"` and `run: bash tests/run.sh` without setting `STAR_MAP_VENDOR_DIR` or provisioning vendor scripts (`.github/workflows/tests.yml:47-50`, `.github/workflows/tests-windows.yml:77-78`), and neither workflow is in `implementation_paths` (`specs/solar-system-viewer.md:2-18`)
  failure: Implementing Slice 3's `REQUIRE_BROWSER=1` gate causes `tests/test-map.sh` to fail on every PR and push in `.github/workflows/tests.yml` and `.github/workflows/tests-windows.yml` because `STAR_MAP_VENDOR_DIR` is missing on CI runners.

4. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/solar-system-viewer.md:107 — Missing contracts/CLI for `scripts/map_inventory.py` and missing JSON schemas for manifests and `map-data.json` extensions (lens: readiness)
  evidence: `scripts/map_inventory.py` is listed in `implementation_paths` (`specs/solar-system-viewer.md:17`), `Implementation Paths` (`specs/solar-system-viewer.md:336`), and Slice 6 (`specs/solar-system-viewer.md:364`) with a validator and suggestion command described in prose (`specs/solar-system-viewer.md:247-250`), yet `System design` (`specs/solar-system-viewer.md:71-76`) and `Component contracts` (`specs/solar-system-viewer.md:107-112`) omit `map_inventory.py` entirely and define no field names or JSON schemas for `celestial.json`, `moon-catalog.json`, `assets/manifest.json`, `map-data.json`'s `celestial`/`pilotAssets`, `loadPilotMaterial`'s `descriptor`, or `renderPhoto`'s `card`
  failure: Builders across Slices 1, 2, 4, 5, and 6 must invent CLI subcommands/flags for `scripts/map_inventory.py` and JSON key names across manifests and runtime contracts, causing cross-slice interface mismatches and tests pinning arbitrary schemas.

5. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/solar-system-viewer.md:52 — Unspecified Guided tour stops/return target, filtered route rules, orbital drift/pause, and Phase 1 midpoint (lens: readiness)
  evidence: `For a split phase, use the midpoint and outer boundary of its band for the two worlds, in workflow order.` and `The guided Tour covers idea to delivery and offers pause, next, previous and exit. At Dysnomia it pauses for review and can return to Earth without consuming the next step.` (`specs/solar-system-viewer.md:52`), while `AC3` asserts `Guided tour 4/8` (`specs/solar-system-viewer.md:303`) and `AC10` asserts `a low-density principal route, focused incoming/outgoing links, the all-connections comparison, the active tour step and uninterrupted orbital positions across manual and focus-based pause` (`specs/solar-system-viewer.md:311`); only the prototype specifies `guidedStops` and `13000` ms (`design/concepts/solar-system-webgl-v3.html:3134, 3137`), `#return-plan` going to `skill:plan` (`design/concepts/solar-system-webgl-v3.html:3175`), and `r[0]*.68` / `.52` splits (`design/concepts/solar-system-webgl-v3.html:3216`) vs `let r = 24` (`docs/map/map.js:293`)
  failure: A Slice 3 builder must guess or reverse-engineer from the prototype the 8 Guided tour stop IDs and timer, whether "return to Earth" targets `hub:plan` or `skill:plan`, which edges form the principal route and filtered links, which states pause orbital drift, and what inner radius anchors Phase 1's midpoint.

6. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/solar-system-viewer.md:250 — Ambiguity between single-revision exit-0 omission in `$SMALL` and retirement validation failure in Slice 6 (lens: readiness)
  evidence: `An absent historical placement is an explained removal, and the validator requires an explicit retirement of its ID and moon claim in tracked catalog history. ... The original reduced $SMALL fixture retains exit-0 omission of absent seed skills. Lifecycle diff checks apply when base and candidate revisions are provided.` (`specs/solar-system-viewer.md:250`); `$SMALL` copies all of `docs/map` (`cp -R "$REPO_ROOT/docs/map" "$SMALL/docs/map"`, `tests/test-map.sh:46`) and expects exit 0 when 44 skills are absent (`tests/test-map.sh:57-59`)
  failure: Because `$SMALL` receives `celestial.json` and `moon-catalog.json` via `cp -R`, a builder who enforces explicit retirement in single-revision `build-map.py` will fail `tests/test-map.sh` unless the spec states that retirement checks run only in base-vs-candidate lifecycle diffs.

7. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/solar-system-viewer.md:199 — Five-step Dysnomia card in spec and AC3 contradicts four-block card in D10-approved prototype (lens: design)
  evidence: `### Dysnomia · /spec-review` lists 5 numbered steps (`specs/solar-system-viewer.md:199-205`) and `AC3` requires `the five-step card` (`specs/solar-system-viewer.md:303`), while `D10` approves `design/concepts/solar-system-webgl-v3.html` at SHA-256 `74427f49500e0883cda6bbd230c877972b49a6b8c615b5b8ca7e52b40b7a92c4` (`specs/solar-system-viewer.md:295`), whose `moonPanel` renders only 4 `<li>` review blocks (`design/concepts/solar-system-webgl-v3.html:3112`)
  failure: Following the D10-approved prototype yields a 4-block Dysnomia card that fails AC3's five-step assertion, while building 5 blocks deviates from the approved prototype without stating that the spec's table overrides the prototype.

8. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/solar-system-viewer.md:110 — `copy_page` exclusion list omits `moon-catalog.json`, and manifest exclusion and host-conflict failures lack acceptance criteria (lens: design)
  evidence: `It excludes celestial.json, assets/manifest.json, unrelated tracked files and unlisted media.` (`specs/solar-system-viewer.md:110`) omits `docs/map/moon-catalog.json` (`specs/solar-system-viewer.md:16, 317`), and neither `AC2` (`specs/solar-system-viewer.md:302`) nor `AC9` (`specs/solar-system-viewer.md:310`) pins exclusion of `celestial.json`/`assets/manifest.json`/`moon-catalog.json` from `OUT_DIR` or the `Data models:116` conflicting-curated-host build failure
  failure: A build could leak `moon-catalog.json` or `celestial.json` into the published site or silently accept conflicting host edits without failing any acceptance test.

9. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/solar-system-viewer.md:311 — AC10's eight-planet prototype raster assertion is assigned to Slice 3 whose Surface excludes the prototype (lens: design)
  evidence: `The approval prototype independently verifies globe rasters for all eight planets without expanding the production pilot.` (`specs/solar-system-viewer.md:311`), carried by Slice 3 (`ACs: 3, 4, 10`, `specs/solar-system-viewer.md:361`), whose `Surface` (`docs/map/index.html`, `docs/map/map.css`, `docs/map/map.js`, `tests/test-map.sh`, `tests/fixtures/map/check_page.py`, `tests/fixtures/map/check_webgl.py`) does not include `design/concepts/solar-system-webgl-v3.html`
  failure: Slice 3's builder cannot tell whether `check_webgl.py` must also launch and assert against `design/concepts/solar-system-webgl-v3.html` or whether that clause is a non-testable commentary statement misplaced inside AC10.

## Not verified

- Master commit `af54ab012c753e5d04716e9adabaaaf55f3217d8` and its per-file gzip-9 baseline sizes (`46,532` bytes total) were not run in the sandbox because `.git` points to a worktree gitdir outside the workspace sandbox.
- Live WebGL2 rendering of `design/concepts/solar-system-webgl-v3.html`, `docs/map/`, `$HOME/AssetsLibrary/references/solar_system/`, external publisher URLs, and GitHub Pages enablement for `.github/workflows/map.yml` were not verified in this read-only offline pass.
~~~

## Review history · run 1

# Review record: specs/solar-system-viewer.md
> Run: 1 · antigravity · dispatch ctx_ec878bddfc9f · spec 43d43030f46f

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | comprehension | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | comprehension | SHOULD-FIX | 100 | manual | user | applied | — |
| 3 | zoom-out | MUST-FIX | 100 | manual | user | applied | — |
| 4 | readiness | MUST-FIX | 100 | manual | user | applied | — |
| 5 | readiness | MUST-FIX | 100 | gated_auto | agent | applied | — |
| 6 | readiness | MUST-FIX | 100 | gated_auto | agent | applied | — |
| 7 | readiness | MUST-FIX | 100 | gated_auto | agent | applied | — |
| 8 | readiness | MUST-FIX | 100 | gated_auto | agent | applied | — |
| 9 | readiness | SHOULD-FIX | 75 | gated_auto | agent | applied | — |
| 10 | design | MUST-FIX | 100 | manual | user | applied | — |
| 11 | design | MUST-FIX | 100 | gated_auto | agent | applied | — |
| 12 | design | SHOULD-FIX | 100 | gated_auto | agent | applied | — |
| 13 | design | SHOULD-FIX | 100 | gated_auto | agent | applied | — |

## Report

~~~
review-nonce: fd311abcb34678786611a78997e8dbd1
What this proposes: This spec evolves the existing Star Map into a Solar System viewer where named planets, dwarf planets, and the Main Asteroid Belt represent Jplugin workflow phases and hubs, and 45 named moons represent the canonical skills (including check skills). It adds a presentation manifest (`docs/map/celestial.json`) with astronomical rationales, borrowed-parent disclosures, and science source links, plus a pilot pack of 18 audited public assets for Jupiter, Europa, and Saturn (1K overview maps, 2K inspection maps with packed detail channels, Saturn's radial ring strip, and four credited photo preview/high-res pairs). The 3D viewer renders procedural materials first, loads overview maps lazily after initial navigation is ready, fetches 2K inspection maps and 2K–4K photos only on explicit selection or inspection within strict byte and cache budgets, and preserves List, offline, keyboard, reduced-motion, and file-console navigation.
How the existing system works, per this spec: Today, `scripts/build-map.py` reads tracked skill folders, the lane catalog, source files, and allowed core metadata to generate `map-data.json` and `map-files.json` for a static Three.js 0.147 and 2D List viewer in `docs/map/` (`index.html`, `map.css`, `map.js`). It currently renders five canonical phase orbits with word-count gaps, an outer ring, 45 baseline skills, 12 lanes, decorative scenery (a station, black hole, and comets with fly-to controls), file markers up to the 3D limit after skill selection, an Improve Tour, a Simplify overlay, and breadcrumbs, while automatically falling back to the List view below 600 px or when WebGL2 or Three.js is unavailable.
comprehension: 2 finding(s)
zoom-out: 1 finding(s)
readiness: 6 finding(s)
design: 4 finding(s)

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/solar-system-viewer.md:106 — Undefined project-specific 3D gate and test-runner terms ("strict sculpt-spec", "forge evidence", "build 3D gate", "design-stack 3D guard", "PLAN_PAGE_PYTHON", "PLAN_PAGE_EXECUTABLE") (lens: comprehension)
  evidence: `"the 3D guard determines production status after strict spec and forge evidence."` (specs/solar-system-viewer.md:106); `"including the strict sculpt-spec and forge evidence required by the build 3D gate"` (specs/solar-system-viewer.md:249); `"Use the existing PLAN_PAGE_PYTHON and PLAN_PAGE_EXECUTABLE knobs... The design-stack 3D guard reports any incomplete strict-spec or forge gate as a prototype."` (specs/solar-system-viewer.md:301)
  failure: a fresh reader who only has the spec, `AGENTS.md`, and `tasks/concepts.md` cannot tell what the sculpt-spec and forge gates check, what artifacts prove them, or what `PLAN_PAGE_PYTHON` and `PLAN_PAGE_EXECUTABLE` configure.

2. [SHOULD-FIX | confidence: 100 | autofix_class: manual | owner: user] specs/solar-system-viewer.md:50 — Undefined external prerequisite ("the local asset library" / "authoring library") (lens: comprehension)
  evidence: `"The local asset library and public publishers supply build-time authoring references."` (specs/solar-system-viewer.md:50); `"Local planets/jupiter_io_juno_PIA25726.jpg"` (specs/solar-system-viewer.md:197); `"publishes a complete site without the authoring library."` (specs/solar-system-viewer.md:243)
  failure: a new reader cannot locate where the referenced `Local` source images live or what setup populates the build-time authoring library.

3. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: user] specs/solar-system-viewer.md:249 — Requires img2threejs sculpt-spec and forge gates for raster-textured Three.js spheres and rings (lens: zoom-out)
  evidence: `"including the strict sculpt-spec and forge evidence required by the build 3D gate"` (specs/solar-system-viewer.md:249) vs `".agents/skills/design-stack/SKILL.md:110,118: Use img2threejs only when the task explicitly requests a 3D model or the approved brief's 3D Intent calls for one... Start with forge/next.py --state .img2threejs/state.json... run forge/stage2_spec/validate_sculpt_spec.py"` and `"docs/map/map.js:315-323"` (existing `THREE.SphereGeometry` and `THREE.RingGeometry` planets)
  failure: applying the `img2threejs` multi-part sculpting pipeline (Code Economy Rung 1: YAGNI) to equirectangular and radial raster textures on existing Three.js sphere and ring meshes forces unrequested sculpting machinery or leaves the release permanently labeled `prototype`.

4. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: user] specs/solar-system-viewer.md:294 — Slice 1 gives no filesystem path or acquisition path for unlocated `Local` source photos and offline external sources (lens: readiness)
  evidence: `"1 | Public pilot media | Rights-checked sources, projection proof, reproducible derivatives and checked byte caps... | docs/map/assets/**, scripts/map_assets.py, tests/test-map-assets.sh | —"` (specs/solar-system-viewer.md:294); `"Local planets/jupiter_io_juno_PIA25726.jpg"`, `"Local moons/europa_galileo_surface_PIA19048.jpg"`, `"Local planets/saturn_cassini_portrait_PIA06193.jpg"` (specs/solar-system-viewer.md:197-199); `"Verify rights against each release before the first commit."` (specs/solar-system-viewer.md:208)
  failure: `docs/map/assets` and the three `Local` JPEGs do not exist in the repository, no path or environment variable locates the local asset library, and an offline build sandbox cannot fetch Solar System Scope, USGS, or ESA/Webb rasters or verify live release pages, blocking Slice 1 on entry.

5. [MUST-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:98 — Generator copy boundary, `validate_map_assets` signature, and credits output conflict with `scripts/build-map.py:206-212` (lens: readiness)
  evidence: `"It adds normalized presentation data to map-data.json and copies only the explicitly listed pilot assets and their credits."` (specs/solar-system-viewer.md:55); `"validate_map_assets(repo: Path, tracked: set[str]) -> dict... copies only regular allowlisted media under docs/map/assets/."` (specs/solar-system-viewer.md:98) vs `"scripts/build-map.py:208-212: for path in tracked_files(repo): if path.startswith('docs/map/'): ... shutil.copy(repo / path, target)"`
  failure: `copy_page` currently copies every tracked file under `docs/map/` (including raw `celestial.json`, `assets/manifest.json`, and any un-allowlisted file in `docs/map/assets/`), `validate_map_assets(repo, tracked)` takes no `out` path to copy into, and the builder must guess whether published credits belong in `map-data.json` or a separate generated file.

6. [MUST-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:301 — Slice 3 WebGL verification requires local Three.js r147 fixtures with no defined path, env var, or surface allowance (lens: readiness)
  evidence: `"3 | Named navigation | ... | docs/map/index.html, docs/map/map.css, docs/map/map.js, tests/test-map.sh, tests/fixtures/map/check_page.py, tests/fixtures/map/check_webgl.py | 2 | 3, 4 | — | REQUIRE_BROWSER=1 bash tests/test-map.sh"` (specs/solar-system-viewer.md:296); `"The WebGL test intercepts the pinned Three.js r147 CDN requests with byte-identical local fixtures and verifies their integrity. ... Document how the build environment supplies the pinned browser fixture, and fail the required run under REQUIRE_BROWSER=1 if a required dependency or fixture is unavailable."` (specs/solar-system-viewer.md:301)
  failure: no local Three.js r147 or `marked` JS fixtures exist in the repository (`docs/map/index.html:33-41` points only to `cdn.jsdelivr.net` and `cdnjs.cloudflare.com`), Slice 3's `Surface` excludes adding fixture files under `tests/fixtures/map/`, and without a named path or env var the builder must invent how `check_webgl.py` locates them.

7. [MUST-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:42 — Leaves unresolved whether the existing outer decorative `belt` fly-to control stays separate or is replaced by the Mars–Jupiter Main Asteroid Belt (lens: readiness)
  evidence: `"The belt sits between Mars and Jupiter, using the gap between their tracks without moving either phase boundary."` (specs/solar-system-viewer.md:40); `"Generic decorative scenery and its existing fly-to controls remain separate from the workflow selection."` (specs/solar-system-viewer.md:42); `"Outer scenic trajectories | Two decorative comet paths, plus the existing station and black-hole fly-to destinations"` (specs/solar-system-viewer.md:128) vs `"docs/map/index.html:22: Look closer: ... <button class=\"lk\" data-visit=\"belt\">asteroids</button>"` and `"docs/map/map.js:443,511,717"` (decorative belt at radius 212)
  failure: the builder must choose between keeping a second decorative outer belt at radius 212 for `data-visit="belt"`, removing the `asteroids` button from `#dock` (as line 128 implies), or pointing `data-visit="belt"` at the Mars–Jupiter workflow hub (violating line 42).

8. [MUST-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:97 — Miniature-repo test compatibility in `tests/test-map.sh:46-66` conflicts with strict `Referenced IDs exist` validation when `docs/map/celestial.json` is present (lens: readiness)
  evidence: `"Existing miniature fixtures may omit the presentation/media manifests and keep legacy placement. A present but invalid manifest raises a diagnostic naming its path and reason before copying."` (specs/solar-system-viewer.md:97); `"Referenced IDs exist, chosen placements are unique and all current skills appear once."` (specs/solar-system-viewer.md:104); `"Removed skills and missing referenced placements are omitted with the existing stale mapping diagnostic."` (specs/solar-system-viewer.md:106) vs `"tests/test-map.sh:48: cp -R \"$REPO_ROOT/docs/map\" \"$SMALL/docs/map\""`
  failure: `tests/test-map.sh` copies `docs/map/` verbatim into `$SMALL` (which only has `newcomer` and `task-registry`), so `celestial.json` is present with 44 missing skill IDs; treating missing skill IDs as an invalid manifest fails the `small` test case instead of emitting the exit-0 stale-mapping diagnostic.

9. [SHOULD-FIX | confidence: 75 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:33 — No test plan or baseline byte count specifies how the 28 KiB gzip-9 startup delta and 320 KiB cold-load increment are verified (lens: readiness)
  evidence: `"Image load budget | ... At most 320 KiB of new startup data including 292 KiB of overview media at the per-file ceilings and up to 28 KiB combined for the gzip-9 size increase of same-origin startup code, markup, CSS and metadata against the preceding Star Map"` (specs/solar-system-viewer.md:33); `"A cold load keeps navigation interactive and requests only allowed overview assets within the 320 KiB increment."` (specs/solar-system-viewer.md:247)
  failure: neither `Build Order` (`Slice 3`/`4` notes at line 301) nor any named test records the preceding Star Map's gzip-9 baseline size or specifies how `test-map.sh` or `check_webgl.py` asserts the 28 KiB delta and 320 KiB cold-load ceiling.

10. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: user] specs/solar-system-viewer.md:299 — `Slice 6` Surface and `Verify` cannot produce or check the `strict sculpt-spec and forge evidence` required by `AC8` (lens: design)
    evidence: `"AC8: End-to-end evidence covers the named-map, offline, pilot and artifact journeys, including the strict sculpt-spec and forge evidence required by the build 3D gate"` (specs/solar-system-viewer.md:249); `"6 | Release evidence | ... | specs/star-map.md, tasks/e2e-log.md | 5 | 8 | — | REQUIRE_BROWSER=1 bash tests/test-map.sh"` (specs/solar-system-viewer.md:299); `"The design-stack 3D guard reports any incomplete strict-spec or forge gate as a prototype."` (specs/solar-system-viewer.md:301)
    failure: `Implementation Paths` and all slice surfaces omit `.img2threejs/` and sculpt-spec paths, and `REQUIRE_BROWSER=1 bash tests/test-map.sh` executes neither `validate_sculpt_spec.py`, `forge/next.py`, nor `design-stack`'s 3D guard (`review-card.md` B5), leaving AC8 unverifiable and forcing a `prototype` status.

11. [MUST-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:99 — JS component contracts `loadPilotMaterial` and `renderPhoto` omit descriptor/dependency inputs, return types, and `renderPhoto` error outcome (lens: design)
    evidence: `"loadPilotMaterial(bodyId, tier) resolves {status: 'ready', textures} or {status: 'unavailable', reason}."` (specs/solar-system-viewer.md:99); `"renderPhoto(card, intent) consumes the same published relative asset metadata for List and 3D."` (specs/solar-system-viewer.md:100); `"The material descriptor can opt another body in with data and authorized assets alone."` (specs/solar-system-viewer.md:246)
    failure: under `review-card.md` K1/K2, omitting how `loadPilotMaterial` receives the material descriptor and `THREE` loader (and omitting `renderPhoto`'s return value and failure outcome) prevents opting in another body via data alone without changing signatures and leaves card failure handling to ad-hoc DOM mutation.

12. [SHOULD-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:106 — Transient image state machine omits in-flight cancellation/reset transitions and manifest schemas lack illegal-state enforcement constructs (lens: design)
    evidence: `"Referenced IDs exist, chosen placements are unique and all current skills appear once."` (specs/solar-system-viewer.md:104); `"For transient images, a slot transitions from idle to loading, then ready or unavailable. Timeout is unavailable. Explicit re-entry resets unavailable to loading. A 2K eviction returns a ready slot to idle."` (specs/solar-system-viewer.md:106)
    failure: under `review-card.md` D1/D2, the spec does not define how an in-flight `loading` slot transitions on body deselection or `reset3D()`, nor what schema constructs forbid partial inspection pairs or malformed `celestial.json`/`manifest.json` states.

13. [SHOULD-FIX | confidence: 100 | autofix_class: gated_auto | owner: agent] specs/solar-system-viewer.md:61 — Skill-to-group ownership is split between `scripts/build-map.py` and `docs/map/celestial.json` without a reconciliation rule (lens: design)
    evidence: `"Skill folders and lane catalog | Skills, canonical group assignments, lane order and allowed files | scripts/build-map.py:29-42, :144-202"` (specs/solar-system-viewer.md:61); `"Presentation manifest (new) | Body display, symbolic host, source parent and rationale, phase anchors and orbit encoding text | Used by scripts/build-map.py:177"` (specs/solar-system-viewer.md:62)
    failure: under `review-card.md` S1, two sources declare skill group membership (`PHASES`/`RINGS` in `build-map.py` and `symbolic host` in `celestial.json`), so updating one without the other can place a skill moon on a world whose workflow phase disagrees with its canonical group unless `build-map.py` validates consistency.

## Not verified
- Live external URLs in `Pilot asset inventory` (Solar System Scope, Wikimedia Commons, USGS Astrogeology, NASA/JPL, ESA/Webb) and `Celestial inventory` (NASA Science) could not be fetched or checked for current license/redistribution text or projection grids in this offline workspace.
- The three `Local` source photographs (`planets/jupiter_io_juno_PIA25726.jpg`, `moons/europa_galileo_surface_PIA19048.jpg`, `planets/saturn_cassini_portrait_PIA06193.jpg`) and `scripts/build-map.py`'s current `map-data.json` output size could not be read (`git ls-files` is unavailable in this sandboxed worktree and the local asset library is outside the repository).
- Host-side installation of `PLAN_PAGE_PYTHON`, `PLAN_PAGE_EXECUTABLE`, local Three.js r147 browser fixtures, and `~/.local/share/jplugin/design-stack` was not checked.
~~~
