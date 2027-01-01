---
implementation_paths:
  - docs/map/**
  - scripts/build-map.py
  - scripts/map_assets.py
  - scripts/map_inventory.py
  - scripts/map_preview.py
  - .github/workflows/map.yml
  - .github/workflows/map-preview.yml
  - tests/test-map.sh
  - tests/test-map-assets.sh
  - tests/test-map-inventory.sh
  - tests/test-map-preview.sh
  - tests/fixtures/map/**
---

# Spec: The star map

## Behavior

`docs/map/` is an interactive map of the harness, drawn as a Solar System transit
map: the Core sits at the Sun, workflow phases occupy named planets across
eight distinct planetary orbits (Mercury and Venus for Ideation, Earth and Mars
for Plan and spec, Jupiter for Build, Saturn and its radial rings for Quality
gate, Uranus and Neptune for Wrap up), the Main Asteroid Belt (Ceres and the
Vesta shortcut to `/task-registry`) hosts Routines, and an outer auxiliary track
carries Pluto (Investigate) and Haumea (Toolkit). Skills appear as 45 natural
or borrowed moons with explicit astronomical parentage alongside provisional
satellites for unseeded skills resolved via `map_role`, `map_id`, and `map_moon`.
All eight planets load credited equirectangular globe color maps progressively,
while Jupiter, Europa (`/tdd`), and Saturn load on-demand 2K inspection color
and linear detail channels plus lazy credited mission photo cards and keyboard
accessible high-resolution inspection. Clicking a world, moon, shortcut, or file
zooms in to its details, filtered call links (`Main route` or `All connections`),
or file console; an 8-stop Guided Tour (pausing at Dysnomia 4/8 with a
full-width Elephant/Goldfish workflow card and Return to planning), an Improve
tour on the `improve` lane, Simplify overlay, pauseable orbits, and an offline
accessible List view (default below 600 px or when WebGL/CDN is unavailable)
are built in.

`scripts/build-map.py OUT_DIR` validates authoring manifests
(`docs/map/celestial.json`, `docs/map/moon-catalog.json`,
`docs/map/assets/manifest.json`) and tracked repository inputs, emits
`snapshot_schema: 2` (`celestial`, `pilotAssets`, `inventory`, canonical groups,
skills, lanes, files), and publishes only the runtime allowlist and validated
media derivatives (`docs/map/assets/**`). `scripts/map_inventory.py` supports
`suggest` and transition lifecycle checks (`validate-transition`).

The `map` workflow builds, validates (`scripts/map_preview.py --validate-site _site`), and deploys the site to GitHub Pages on every push to `master` (and master-only `workflow_dispatch`). While Pages is off for the repository, pushes skip and manual dispatch from `master` still runs to bootstrap Pages. An independent read-only PR preview route (`map-preview.yml`, `scripts/map_inventory.py validate-transition`, and `scripts/map_preview.py`, specified in [star-map-pr-preview.md](star-map-pr-preview.md) and [solar-system-viewer.md](solar-system-viewer.md)) compares base and candidate snapshots into a job summary and expiring artifact without sharing deployment authority or feeding Pages.

## Inputs

- The repository's tracked files: skills (`map_id`, `map_role`, `map_moon`), shared references, hooks, lanes,
  workflows, `docs/map/celestial.json`, `docs/map/moon-catalog.json`, `docs/map/assets/manifest.json`, approved `docs/map/assets/**` media derivatives, and the documents in `EXTRA`.

## Outputs

- `OUT_DIR`: `index.html`, `map.css`, `map.js`, `pilot-materials.js`, validated `assets/**`, `map-data.json`, and
  `map-files.json`. Raw authoring manifests (`celestial.json`, `moon-catalog.json`, `assets/manifest.json`) and private sources stay excluded, and nothing generated is committed.

## Edge Cases

- A skill nobody placed lands in the Toolkit; a placed skill that was removed is
  dropped with a line on stderr. Neither fails the build, so a skill change never
  has to touch the map.
- Only tracked files are read or copied, so a local build cannot publish a private one.
- A file over 120 KB is listed without its text, and the page links to GitHub.
- Without WebGL or three.js (a blocked CDN), the page opens its list view.
- A Pages site of a public, personally owned repository is public. Private Pages
  need an Enterprise Cloud organization.

## Decisions

| ID | Question | Decision | Why | Source | ADR |
|----|----------|----------|-----|--------|-----|
| D1 | What data may it show? | Repository content only: no usage, cost or token figures, and no `tasks/` text. | The page may become public. | user | no |
| D2 | When does the data refresh? | At deploy, on every push to `master`; never committed. | A committed copy would go stale and conflict. | user | no |
| D3 | Which stack? | Plain three.js 0.147 from a CDN, pinned with integrity hashes; no build step. | One page with no toolchain to maintain. | user | no |
| D4 | What sets the gap before an orbit? | The words in the phase's skill folders. | It shows where the bulk to simplify is. | user | no |
| D5 | Where does a file's text come from? | Generated beside the page, not fetched live from GitHub. | The text then matches the commit the map was built from. | assumed | no |

## Acceptance Criteria

- AC1: building this repository puts every skill in exactly one place and every lane on the map, and embeds nothing from `tasks/`.
- AC2: an unplaced skill lands in the Toolkit, a removed one is named on stderr, and both builds exit 0.
- AC3: an untracked file is never copied, embedded or named, wherever it sits.
- AC4: with every other host blocked, the page lists every skill and lane, opens a skill, the tour and a file, and raises no page error, at desktop, tablet and phone width; a file over the size limit says so.
