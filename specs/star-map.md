---
implementation_paths:
  - docs/map/**
  - scripts/build-map.py
  - .github/workflows/map.yml
  - tests/test-map.sh
  - tests/fixtures/map/**
---

# Spec: The star map

## Behavior

`docs/map/` is an interactive map of the harness, drawn as a small solar
system: the core is the sun, the phases are planets on growing orbits, lanes are
light trails between skills, and three outer planets hold the skills outside the
phases. It opens in four levels: phases, then skills and lanes, then one skill's
calls and files, then the text of a file with its links in both directions. A
tour walks the `improve` lane, and a Simplify overlay ranks skills by size and
by how many others call them. A list view shows the same content without 3D.

`scripts/build-map.py OUT_DIR` copies the page and generates its data from the
repository, so the map cannot drift from the harness. Only two things are
written by hand, both in that script: which phase a skill sits in, and what each
store and folder is for.

The `map` workflow builds, validates (`scripts/map_preview.py --validate-site _site`), and deploys the site to GitHub Pages on every push to `master` (and master-only `workflow_dispatch`). While Pages is off for the repository, pushes skip and manual dispatch from `master` still runs to bootstrap Pages. An independent read-only PR preview route (`map-preview.yml` and `scripts/map_preview.py`, specified in [star-map-pr-preview.md](star-map-pr-preview.md)) compares base and candidate snapshots into a job summary and expiring artifact without sharing deployment authority or feeding Pages.

## Inputs

- The repository's tracked files: skills, shared references, hooks, lanes,
  workflows and the documents in `EXTRA`.

## Outputs

- `OUT_DIR`: `index.html`, `map.css`, `map.js`, `map-data.json` and
  `map-files.json`. Nothing generated is committed.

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
