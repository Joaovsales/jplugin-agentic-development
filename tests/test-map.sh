#!/usr/bin/env bash
# The star map (specs/star-map.md): scripts/build-map.py builds a complete site
# from this repository, an unplaced or removed skill never breaks the build, and
# the page shows what was generated.
#
# The page check needs the `playwright` Python package; without it that part
# prints a loud SKIP, unless REQUIRE_BROWSER=1. PLAN_PAGE_PYTHON and
# PLAN_PAGE_EXECUTABLE pick the interpreter and browser, as in test-recap-page.sh.
set -u

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$(under_test scripts/build-map.py)"
INV="$(under_test scripts/map_inventory.py)"
FIX="$(under_test tests/fixtures/map)"
under_test docs/map >/dev/null
under_test .github/workflows/map.yml >/dev/null
# the lane catalogue the generator imports
under_test .agents/skills/task-registry/scripts/registry/lanes.py >/dev/null
TMP="$(fixture_dir)"

# ask <site> <python expression over d (map-data) and f (map-files)>
ask() {
  "$TEST_PYTHON" -c 'import json, sys
d, f = (json.load(open(sys.argv[1] + "/" + n, encoding="utf-8")) for n in ("map-data.json", "map-files.json"))
print(eval(sys.argv[2]))' "$1" "$2" | tr -d '\r'
}

begin_case "build: this repository"
run "$TEST_PYTHON" "$BUILD" "$TMP/site"
assert_exit 0 "build: exits 0"
assert_eq "$(find "$REPO_ROOT/.agents/skills" -mindepth 2 -maxdepth 2 -name SKILL.md | wc -l | tr -d ' ')" \
  "$(ask "$TMP/site" 'len(d["skills"])')" "build: every skill is on the map"
assert_eq "True" "$(ask "$TMP/site" 'sorted(d["skills"]) == sorted(s for g in d["phases"] + d["rings"] + [d["core"]] for s in g["skills"])')" \
  "build: every skill sits in exactly one place"
assert_eq "$(find "$REPO_ROOT/.agents/skills/task-registry/lanes" -name '*.md' ! -name README.md | wc -l | tr -d ' ')" \
  "$(ask "$TMP/site" 'len(d["lanes"])')" "build: every lane is on the map"
assert_eq "[]" "$(ask "$TMP/site" '[p for p in f if p.startswith("tasks/")]')" "build: no task, run or usage record is embedded"
assert_not_contains "$output" "no longer exists" "build: no placed skill is stale"
for name in index.html map.css map.js pilot-materials.js; do assert_file_exists "$TMP/site/$name" "build: the site has $name"; done
for raw in celestial.json moon-catalog.json assets/manifest.json; do
  assert_file_absent "$TMP/site/$raw" "build: raw authoring manifest $raw is excluded"
done
assert_eq "True" "$("$TEST_PYTHON" -c 'import gzip, pathlib, sys
s = pathlib.Path(sys.argv[1])
tot = sum(len(gzip.compress((s / n).read_bytes(), compresslevel=9, mtime=0)) for n in ("index.html", "map.css", "map.js", "pilot-materials.js", "map-data.json"))
print(tot <= 75204)' "$TMP/site")" "build: startup gzip-9 payload within 75204 byte ceiling"
assert_eq "1" "$(ask "$TMP/site" 'd["celestial"]["schema_version"]')" "build: celestial schema_version 1 emitted"
assert_eq "1" "$(ask "$TMP/site" 'd["pilotAssets"]["schema_version"]')" "build: pilotAssets schema_version 1 emitted"
assert_eq "12" "$(ask "$TMP/site" 'len(d["celestial"]["worlds"])')" "build: 12 named celestial worlds"
assert_eq "10" "$(ask "$TMP/site" 'len(d["celestial"]["orbits"])')" "build: 10 distinct orbit track records"
assert_eq "True" "$(ask "$TMP/site" 'all(v["status"] == "named" for v in d["celestial"]["moons"].values()) and len(d["celestial"]["moons"]) == 45')" "build: all 45 baseline skills mapped to named moons"
assert_eq "task-registry" "$(ask "$TMP/site" 'd["celestial"]["aliases"]["vesta"]["target"]')" "build: vesta shortcut targets task-registry"
assert_file_exists "$TMP/site/assets/saturn/rings.png" "build: validated media copied to site"

begin_case "build: skills come and go"
SMALL="$(fixture_repo)"
mkdir -p "$SMALL/docs" "$SMALL/.agents/skills/newcomer" "$SMALL/.claude-plugin"
cp -R "$REPO_ROOT/docs/map" "$SMALL/docs/map"
cp -R "$REPO_ROOT/.agents/skills/task-registry" "$SMALL/.agents/skills/task-registry"
rm -f "$SMALL/.agents/skills/task-registry/lanes/"*.md
cat > "$SMALL/.agents/skills/task-registry/lanes/improve.md" <<'LANE'
---
cues: improve
ends: sample result
---
# Lane: improve

1. `/newcomer` — run the newcomer fixture step

## Reply

Sample result.
LANE
cp "$REPO_ROOT/.claude-plugin/plugin.json" "$SMALL/.claude-plugin/plugin.json"
printf -- '---\nname: newcomer\ndescription: "New \\"here\\" in <place>."\n---\nRun /task-registry.\n' > "$SMALL/.agents/skills/newcomer/SKILL.md"
printf '# Agent Instructions\n' > "$SMALL/AGENTS.md"
"$TEST_PYTHON" -c 'print("big " * 40000)' > "$SMALL/.agents/skills/newcomer/big.md"
git -C "$SMALL" add -A
git -C "$SMALL" commit -qm fixture

copy_small_repo() {
  local dst
  dst="$(fixture_repo)"
  cp -R "$SMALL/docs" "$dst/docs"
  cp -R "$SMALL/.agents" "$dst/.agents"
  cp -R "$SMALL/.claude-plugin" "$dst/.claude-plugin"
  cp "$SMALL/AGENTS.md" "$dst/AGENTS.md"
  git -C "$dst" add -A
  git -C "$dst" commit -qm "fixture copy"
  printf '%s\n' "$dst"
}

# Legacy manifest-free miniature retains PHASES/RINGS diagnostic (copy before adding untracked private notes)
SMALL_LEGACY="$(copy_small_repo)"
git -C "$SMALL_LEGACY" rm -qf docs/map/celestial.json docs/map/moon-catalog.json
git -C "$SMALL_LEGACY" rm -rqf docs/map/assets
git -C "$SMALL_LEGACY" commit -qm "legacy fixture"

for private in .agents/skills/newcomer docs/map .agents/skills/task-registry/lanes; do
  printf 'private-notes\n' > "$SMALL/$private/private-notes.md"
done
run "$TEST_PYTHON" "$BUILD" "$TMP/small" --repo "$SMALL"
assert_exit 0 "small: manifest-backed miniature builds"
assert_contains "$output" "build-map: /build is seeded in docs/map/moon-catalog.json but no longer exists" "small: seeded removed skill uses manifest diagnostic"
assert_eq "['newcomer']" "$(ask "$TMP/small" 'd["rings"][-1]["skills"]')" "small: an unplaced skill lands in the Toolkit"
assert_eq "provisional" "$(ask "$TMP/small" 'd["celestial"]["moons"]["newcomer"]["status"]')" "small: unseeded skill is provisional"
assert_eq 'New "here" in <place>.' "$(ask "$TMP/small" 'd["skills"]["newcomer"]["description"]')" "small: a quoted description is unescaped"
assert_eq "['task-registry']" "$(ask "$TMP/small" 'd["skills"]["newcomer"]["calls"]')" "small: a /skill mention becomes a link"
assert_eq "" "$(grep -rl 'private-notes' "$TMP/small"; find "$TMP/small" -name 'private-notes*')" \
  "small: an untracked file is never copied, embedded or named"
assert_eq "(True, False)" "$(ask "$TMP/small" 'tuple(".agents/skills/newcomer/big.md" in x for x in (d["skills"]["newcomer"]["files"], f))')" \
  "small: a file over the size limit is listed without its text"

run "$TEST_PYTHON" "$BUILD" "$TMP/small-legacy" --repo "$SMALL_LEGACY"
assert_exit 0 "legacy: manifest-free miniature builds"
assert_contains "$output" "/build is placed in scripts/build-map.py but no longer exists" "legacy: retains PHASES/RINGS stale-placement diagnostic"

begin_case "build: celestial and asset fail-closed validation"
# Orphaned lane command fails
FX_BAD_LANE="$(copy_small_repo)"
sed -i 's|/newcomer|/ghost-cmd|' "$FX_BAD_LANE/.agents/skills/task-registry/lanes/improve.md"
git -C "$FX_BAD_LANE" add -A
git -C "$FX_BAD_LANE" commit -qm "bad lane"
run "$TEST_PYTHON" "$BUILD" "$TMP/out-bad-lane" --repo "$FX_BAD_LANE"
assert_exit 1 "lane pointing at absent command fails nonzero"

# Duplicate parent ID across worlds and parents fails
FX_DUP_PARENT="$(copy_small_repo)"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/moon-catalog.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["parents"]["earth"] = {"name": "Earth", "kind": "planet", "source_url": "https://science.nasa.gov/earth/"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")' "$FX_DUP_PARENT"
git -C "$FX_DUP_PARENT" add -A
git -C "$FX_DUP_PARENT" commit -qm "dup parent"
run "$TEST_PYTHON" "$BUILD" "$TMP/out-dup-parent" --repo "$FX_DUP_PARENT"
assert_exit 1 "duplicate parent ID across worlds and parents fails nonzero"

# Dangling parent ID fails even if affected skill is absent
FX_DANGLE="$(copy_small_repo)"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/moon-catalog.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["moons"]["ganymede"]["parent"] = "narnia"
p.write_text(json.dumps(d, indent=2), encoding="utf-8")' "$FX_DANGLE"
git -C "$FX_DANGLE" add -A
git -C "$FX_DANGLE" commit -qm "dangling parent"
run "$TEST_PYTHON" "$BUILD" "$TMP/out-dangle" --repo "$FX_DANGLE"
assert_exit 1 "dangling parent ID fails nonzero"

# Missing companion manifest fails
FX_HALF="$(copy_small_repo)"
git -C "$FX_HALF" rm -q docs/map/moon-catalog.json
git -C "$FX_HALF" commit -qm "missing moon catalog"
run "$TEST_PYTHON" "$BUILD" "$TMP/out-half" --repo "$FX_HALF"
assert_exit 1 "partial manifest pair fails nonzero"

# Invalid asset fails before copy
FX_BAD_ASSET="$(copy_small_repo)"
rm "$FX_BAD_ASSET/docs/map/assets/mars/base-1k.webp"
git -C "$FX_BAD_ASSET" add -A
git -C "$FX_BAD_ASSET" commit -qm "missing asset"
run "$TEST_PYTHON" "$BUILD" "$TMP/out-bad-asset" --repo "$FX_BAD_ASSET"
assert_exit 1 "invalid media fails before copy"
assert_file_absent "$TMP/out-bad-asset/index.html" "failed media check copies nothing"

begin_case "browser: the page shows the generated data"
PY="${PLAN_PAGE_PYTHON:-$TEST_PYTHON}"
BROWSER=()
[ -n "${PLAN_PAGE_EXECUTABLE:-}" ] && BROWSER+=(--executable "$PLAN_PAGE_EXECUTABLE")
if ! "$PY" -c 'import playwright' >/dev/null 2>&1; then
  if [ "${REQUIRE_BROWSER:-0}" = "1" ]; then
    assert_eq "playwright importable" "missing" "browser: REQUIRE_BROWSER=1 but $PY cannot import playwright"
  else
    skip "browser: $PY cannot import playwright — the map is NOT browser-checked (set PLAN_PAGE_PYTHON, or REQUIRE_BROWSER=1 to fail)"
  fi
  finish
  exit $?
fi
run "$PY" "$FIX/check_page.py" "$TMP/site" ${BROWSER[@]+"${BROWSER[@]}"}
assert_exit 0 "browser: the page passes"
assert_contains "$output" " 0 problems" "browser: it was checked"

run "$PY" "$FIX/check_page.py" "$TMP/small" ${BROWSER[@]+"${BROWSER[@]}"}
assert_exit 0 "browser: a file over the size limit says so"

# sabotage: a page that drops a skill fails the check
cp -R "$TMP/site" "$TMP/broken"
"$TEST_PYTHON" -c 'import json, sys
p = sys.argv[1]; d = json.load(open(p, encoding="utf-8")); d["phases"][0]["skills"] = []
json.dump(d, open(p, "w", encoding="utf-8"))' "$TMP/broken/map-data.json"
run "$PY" "$FIX/check_page.py" "$TMP/broken" ${BROWSER[@]+"${BROWSER[@]}"}
assert_exit 1 "sabotage: a page missing a phase's skills fails"
assert_contains "$output" "skill not listed: grill-me" "sabotage: the missing skill is named"

begin_case "browser: offline WebGL2 symbolic navigation"
if [ -z "${STAR_MAP_VENDOR_DIR:-}" ] || [ ! -d "${STAR_MAP_VENDOR_DIR:-}" ]; then
  if [ "${REQUIRE_BROWSER:-0}" = "1" ]; then
    assert_eq "vendor dir exists" "missing" "webgl: REQUIRE_BROWSER=1 but STAR_MAP_VENDOR_DIR is unset or missing"
  else
    skip "webgl: STAR_MAP_VENDOR_DIR is unset or missing — WebGL2 navigation was NOT checked (provision with check_webgl.py --provision-vendor)"
  fi
  finish
  exit $?
fi
# Stream long-running WebGL diagnostics in real time so external test timeouts preserve already-emitted failures.
run_live() {
  local log="$TMP/webgl-live.log"
  "$@" </dev/null 2>&1 | tee "$log"
  status="${PIPESTATUS[0]}"
  output="$(cat "$log")"
}

run_live "$PY" "$FIX/check_webgl.py" "$TMP/site" --section core ${BROWSER[@]+"${BROWSER[@]}"}
assert_exit 0 "webgl: symbolic navigation smoke passes"
assert_contains "$output" " 0 problems" "webgl: WebGL2 navigation checked"

begin_case "browser: renamed spec-review preserves tour and Dysnomia card"
FX_SPEC_BASE="$(fixture_repo)"
cp -R "$REPO_ROOT/docs" "$FX_SPEC_BASE/docs"
cp -R "$REPO_ROOT/.agents" "$FX_SPEC_BASE/.agents"
cp -R "$REPO_ROOT/.claude-plugin" "$FX_SPEC_BASE/.claude-plugin"
cp "$REPO_ROOT/AGENTS.md" "$FX_SPEC_BASE/AGENTS.md"
git -C "$FX_SPEC_BASE" add -A
git -C "$FX_SPEC_BASE" commit -qm "base snapshot"

FX_SPEC_REN="$(fixture_repo)"
rm -rf "$FX_SPEC_REN" && git clone -q "$FX_SPEC_BASE" "$FX_SPEC_REN"
git -C "$FX_SPEC_REN" config user.email "t@e.com" && git -C "$FX_SPEC_REN" config user.name "T"
git -C "$FX_SPEC_REN" mv .agents/skills/spec-review .agents/skills/spec-audit
"$TEST_PYTHON" -c 'import json, pathlib, sys
ren = pathlib.Path(sys.argv[1])
sk = ren / ".agents/skills/spec-audit/SKILL.md"
sk.write_text(sk.read_text(encoding="utf-8").replace("name: spec-review", "name: spec-audit\nmap_id: spec-review", 1), encoding="utf-8")
cat_p = ren / "docs/map/moon-catalog.json"
cat = json.loads(cat_p.read_text(encoding="utf-8"))
cat.setdefault("command_aliases", {})["spec-review"] = "spec-review"
cat_p.write_text(json.dumps(cat, indent=2) + "\n", encoding="utf-8")' "$FX_SPEC_REN"
git -C "$FX_SPEC_REN" add -A
git -C "$FX_SPEC_REN" commit -qm "rename spec-review to spec-audit preserving map_id"
run "$TEST_PYTHON" "$BUILD" "$TMP/renamed-site" --repo "$FX_SPEC_REN"
assert_exit 0 "renamed spec-audit builds cleanly"
run "$TEST_PYTHON" "$INV" validate-transition --base-repo "$FX_SPEC_BASE" --candidate-repo "$FX_SPEC_REN" --base-site "$TMP/site" --candidate-site "$TMP/renamed-site"
assert_exit 0 "renamed spec-audit passes validate-transition"
run "$PY" "$FIX/check_page.py" "$TMP/renamed-site" ${BROWSER[@]+"${BROWSER[@]}"}
assert_exit 0 "list & guided tour pass after renaming spec-review to spec-audit"
assert_contains "$output" " 0 problems" "renamed spec-audit list & tour checked"
run_live "$PY" "$FIX/check_webgl.py" --tour-only "$TMP/renamed-site" ${BROWSER[@]+"${BROWSER[@]}"}
assert_exit 0 "webgl: desktop/mobile guided tour & Dysnomia card pass after renaming spec-review"
assert_contains "$output" " 0 problems" "webgl: renamed spec-audit tour checked"

begin_case "browser: prefixed photo cards, inspection and fallback"
run "$PY" "$FIX/check_photos.py" "$TMP/site" ${BROWSER[@]+"${BROWSER[@]}"}
assert_exit 0 "photos: credited cards, keyboard inspection and fallback pass"
assert_contains "$output" " 0 problems" "photos: all 4 photo cards checked"
finish
