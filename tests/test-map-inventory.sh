#!/usr/bin/env bash
# Slice 6 lifecycle and PR inventory evolution contract (specs/solar-system-viewer.md AC9):
# deterministic v2 snapshot, role fallback, suggest/warning alignment, catalog
# exhaustion, rename preservation, retirement & release, replacements, collisions,
# legacy-to-v2 bootstrap, and preview workflow wiring.
set -u

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$(under_test scripts/build-map.py)"
INV="$(under_test scripts/map_inventory.py)"
PREVIEW="$(under_test scripts/map_preview.py)"
PREVIEW_WF="$(under_test .github/workflows/map-preview.yml)"
TMP="$(fixture_dir)"

begin_case "inventory: workflow wiring"
WF_TXT="$(cat "$PREVIEW_WF")"
assert_contains "$WF_TXT" "validate-transition" "map-preview workflow invokes validate-transition"
assert_contains "$WF_TXT" "--base-repo base" "map-preview workflow passes base repo"
assert_contains "$WF_TXT" "--candidate-repo candidate" "map-preview workflow passes candidate repo"

begin_case "inventory: determinism and v2 baseline"
run "$TEST_PYTHON" "$BUILD" "$TMP/site-a" --repo "$REPO_ROOT"
assert_exit 0 "repo build A exits 0"
run "$TEST_PYTHON" "$BUILD" "$TMP/site-b" --repo "$REPO_ROOT"
assert_exit 0 "repo build B exits 0"
assert_eq "$(cmp -s "$TMP/site-a/map-data.json" "$TMP/site-b/map-data.json" && echo equal || echo diff)" "equal" \
  "repeated builds produce byte-identical map-data.json"
run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/site-a"
assert_exit 0 "v2 site passes preview validator"
assert_eq "(2, 45, 45, 0)" "$("$TEST_PYTHON" -c 'import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
inv = d["inventory"]
print((d["snapshot_schema"], len(inv["skills"]), len(inv["claims"]), len(inv["warnings"])))' "$TMP/site-a/map-data.json")" \
  "baseline emits snapshot_schema 2 with 45 skills, 45 claims and 0 warnings"

# Build an enriched self-contained fixture repo with 2 baseline skills + 2 unclaimed candidate moons
FX_BASE="$(fixture_repo)"
mkdir -p "$FX_BASE/docs/map" "$FX_BASE/.agents/skills/task-registry/scripts/registry" "$FX_BASE/.agents/skills/task-registry/lanes" "$FX_BASE/.agents/skills/verifier" "$FX_BASE/.claude-plugin"
cp "$REPO_ROOT/docs/map/celestial.json" "$FX_BASE/docs/map/celestial.json"
cp "$REPO_ROOT/docs/map/index.html" "$FX_BASE/docs/map/index.html"
cp "$REPO_ROOT/docs/map/map.css" "$FX_BASE/docs/map/map.css"
cp "$REPO_ROOT/docs/map/map.js" "$FX_BASE/docs/map/map.js"
cp "$REPO_ROOT/.claude-plugin/plugin.json" "$FX_BASE/.claude-plugin/plugin.json"
cp -R "$REPO_ROOT/.agents/skills/task-registry/scripts" "$FX_BASE/.agents/skills/task-registry/"
printf '# Agent Instructions\n' > "$FX_BASE/AGENTS.md"
cat > "$FX_BASE/.agents/skills/task-registry/SKILL.md" <<'EOF'
---
name: task-registry
description: Registry
---
EOF
cat > "$FX_BASE/.agents/skills/verifier/SKILL.md" <<'EOF'
---
name: verifier
description: Verify work
---
EOF
cat > "$FX_BASE/.agents/skills/task-registry/lanes/check.md" <<'EOF'
---
cues: check
ends: verified
---
# Lane: check
1. `/verifier` — check it
## Reply
Verified.
EOF
"$TEST_PYTHON" -c 'import json, pathlib, sys
src = json.loads((pathlib.Path(sys.argv[1]) / "docs/map/moon-catalog.json").read_text(encoding="utf-8"))
out = {
  "schema_version": 1,
  "roles": src["roles"],
  "parents": src["parents"],
  "moons": {
    "pan": src["moons"]["pan"],
    "titan": src["moons"]["titan"],
    "janus": src["moons"]["janus"],
    "phoebe": {
      "name": "Phoebe",
      "parent": "saturn",
      "source_url": "https://science.nasa.gov/saturn/moons/phoebe/",
      "fact": "Outer irregular moon of Saturn.",
      "priority": 1,
      "analogies": {"verification": "Distant capture checks edge cases."}
    },
    "hyperion": {
      "name": "Hyperion",
      "parent": "saturn",
      "source_url": "https://science.nasa.gov/saturn/moons/hyperion/",
      "fact": "Chaotic porous moon of Saturn.",
      "priority": 2,
      "analogies": {"verification": "Porous sponge catches subtle gaps."}
    },
    "rhea": {
      "name": "Rhea",
      "parent": "saturn",
      "source_url": "https://science.nasa.gov/saturn/moons/rhea/",
      "fact": "Second largest Saturnian moon.",
      "priority": 3,
      "analogies": {"test": "Wide icy field supports test runs."}
    },
  },
  "seed": {
    "task-registry": src["seed"]["task-registry"],
    "verifier": {"role": "verification", "moon": "titan", "rationale": "Seed verifier"},
  },
  "retired": {},
  "replacements": {},
  "command_aliases": {},
}
(pathlib.Path(sys.argv[2]) / "docs/map/moon-catalog.json").write_text(json.dumps(out, indent=2), encoding="utf-8")' "$REPO_ROOT" "$FX_BASE"
git -C "$FX_BASE" add -A
git -C "$FX_BASE" commit -qm "base fixture"
"$TEST_PYTHON" "$BUILD" "$TMP/fx-base-site" --repo "$FX_BASE" >/dev/null
BASE_HEAD="$(git -C "$FX_BASE" rev-parse HEAD)"

clone_fx() {
  local dst
  dst="$(fixture_repo)"
  rm -rf "$dst"
  git clone -q "$FX_BASE" "$dst"
  git -C "$dst" config user.email "test@example.com"
  git -C "$dst" config user.name "Test"
  printf '%s\n' "$dst"
}

begin_case "inventory: seeded frontmatter claim and suggestion alignment"
# Conflicting seeded map_moon fails
FX_CONF="$(clone_fx)"
sed -i 's/description: Verify work/description: Verify work\nmap_moon: phoebe/' "$FX_CONF/.agents/skills/verifier/SKILL.md"
git -C "$FX_CONF" add -A && git -C "$FX_CONF" commit -qm conflict
run "$TEST_PYTHON" "$BUILD" "$TMP/site-conf" --repo "$FX_CONF"
assert_exit 1 "conflicting seeded map_moon fails nonzero"

# Matching seeded map_moon succeeds
FX_MATCH="$(clone_fx)"
sed -i 's/description: Verify work/description: Verify work\nmap_moon: titan/' "$FX_MATCH/.agents/skills/verifier/SKILL.md"
git -C "$FX_MATCH" add -A && git -C "$FX_MATCH" commit -qm match
run "$TEST_PYTHON" "$BUILD" "$TMP/site-match" --repo "$FX_MATCH"
assert_exit 0 "matching seeded map_moon succeeds"

# Addition with map_role: verification emits provisional + suggest == top moon-suggestion
FX_ADD="$(clone_fx)"
mkdir -p "$FX_ADD/.agents/skills/smoke-api"
cat > "$FX_ADD/.agents/skills/smoke-api/SKILL.md" <<'EOF'
---
name: smoke-api
map_role: verification
description: Smoke API endpoints
---
EOF
git -C "$FX_ADD" add -A && git -C "$FX_ADD" commit -qm "add smoke-api"
CAND_ADD_HEAD="$(git -C "$FX_ADD" rev-parse HEAD)"
run "$TEST_PYTHON" "$INV" suggest --repo "$FX_ADD" --skill smoke-api
assert_exit 0 "suggest exits 0 on valid unclaimed skill"
TOP_MOON="$("$TEST_PYTHON" -c 'import json, sys; arr = json.loads(sys.argv[1]); print(arr[0]["moon"] if arr else "")' "$output")"
assert_eq "phoebe" "$TOP_MOON" "suggest ranks natural priority-1 phoebe first over hyperion"

run "$TEST_PYTHON" "$BUILD" "$TMP/site-add" --repo "$FX_ADD"
assert_exit 0 "build with provisional smoke-api succeeds"
assert_eq "('provisional', None, 'saturn', 'gate', 'verifier-titan-kept')" "$("$TEST_PYTHON" -c 'import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
s = d["inventory"]["skills"]["smoke-api"]
v = "verifier-titan-kept" if d["inventory"]["skills"]["verifier"]["moon"] == "titan" else "changed"
print((s["status"], s["moon"], s["host"], s["group"], v))' "$TMP/site-add/map-data.json")" \
  "provisional skill lands at saturn/gate while existing IDs and claims stay untouched"

# Preview comparator exposes moon-suggestion warning in diff.json, summary.md and index.html
run "$TEST_PYTHON" "$PREVIEW" --base-site "$TMP/fx-base-site" --candidate-site "$TMP/site-add" \
  --base-sha "$BASE_HEAD" --head-sha "$CAND_ADD_HEAD" --candidate-sha "$CAND_ADD_HEAD" --out "$TMP/prev-add"
assert_exit 0 "preview diff with suggestion succeeds"
assert_contains "$(cat "$TMP/prev-add/diff.json")" '"moon-suggestion"' "diff.json contains moon-suggestion warning"
assert_eq "phoebe · Phoebe · https://science.nasa.gov/saturn/moons/phoebe/ · Distant capture checks edge cases." \
  "$("$TEST_PYTHON" -c 'import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
print(next(c["after"]["message"] for c in d["changes"] if c["entity"] == "warning" and c["after"]["code"] == "moon-suggestion"))' "$TMP/prev-add/diff.json")" \
  "warning message matches suggest output"
assert_contains "$(cat "$TMP/prev-add/summary.md")" "moon-suggestion" "summary.md lists moon-suggestion warning row"
assert_contains "$(cat "$TMP/prev-add/index.html")" "moon-suggestion" "preview index.html lists moon-suggestion warning row"

# Adding reviewed map_moon: phoebe removes suggestion warning and registers claim
FX_CLAIM="$(clone_fx)"
mkdir -p "$FX_CLAIM/.agents/skills/smoke-api"
cat > "$FX_CLAIM/.agents/skills/smoke-api/SKILL.md" <<'EOF'
---
name: smoke-api
map_role: verification
map_moon: phoebe
description: Smoke API endpoints
---
EOF
git -C "$FX_CLAIM" add -A && git -C "$FX_CLAIM" commit -qm "claim phoebe"
run "$TEST_PYTHON" "$BUILD" "$TMP/site-claim" --repo "$FX_CLAIM"
assert_exit 0 "build with reviewed map_moon succeeds"
assert_eq "('named', 'phoebe', [])" "$("$TEST_PYTHON" -c 'import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
s = d["inventory"]["skills"]["smoke-api"]
print((s["status"], s["moon"], d["inventory"]["warnings"]))' "$TMP/site-claim/map-data.json")" \
  "reviewed claim removes moon-suggestion warning and binds phoebe"

# Depleted catalog emits moon-catalog-exhausted + unresolved role emits map-role-unresolved
FX_EXH="$(clone_fx)"
mkdir -p "$FX_EXH/.agents/skills/s1" "$FX_EXH/.agents/skills/s2" "$FX_EXH/.agents/skills/s3" "$FX_EXH/.agents/skills/s4"
cat > "$FX_EXH/.agents/skills/s1/SKILL.md" <<'EOF'
---
name: s1
map_role: verification
map_moon: phoebe
description: S1
---
EOF
cat > "$FX_EXH/.agents/skills/s2/SKILL.md" <<'EOF'
---
name: s2
map_role: verification
map_moon: hyperion
description: S2
---
EOF
cat > "$FX_EXH/.agents/skills/s3/SKILL.md" <<'EOF'
---
name: s3
map_role: verification
description: S3
---
EOF
cat > "$FX_EXH/.agents/skills/s4/SKILL.md" <<'EOF'
---
name: s4
map_role: unknown-role
description: S4
---
EOF
git -C "$FX_EXH" add -A && git -C "$FX_EXH" commit -qm "exhaust and unresolved"
CAND_EXH_HEAD="$(git -C "$FX_EXH" rev-parse HEAD)"
run "$TEST_PYTHON" "$INV" suggest --repo "$FX_EXH" --skill s3
assert_exit 0 "suggest exits 0 when catalog exhausted"
assert_eq "[]" "$(printf '%s' "$output" | tr -d ' \n')" "suggest returns empty array when exhausted"
run "$TEST_PYTHON" "$BUILD" "$TMP/site-exh" --repo "$FX_EXH"
assert_exit 0 "exhausted and unresolved role still build cleanly"
run "$TEST_PYTHON" "$PREVIEW" --base-site "$TMP/fx-base-site" --candidate-site "$TMP/site-exh" \
  --base-sha "$BASE_HEAD" --head-sha "$CAND_EXH_HEAD" --candidate-sha "$CAND_EXH_HEAD" --out "$TMP/prev-exh"
assert_exit 0 "preview diff with exhaustion & unresolved exits 0"
assert_contains "$(cat "$TMP/prev-exh/diff.json")" '"moon-catalog-exhausted"' "diff.json includes moon-catalog-exhausted"
assert_contains "$(cat "$TMP/prev-exh/diff.json")" '"map-role-unresolved"' "diff.json includes map-role-unresolved"
assert_contains "$(cat "$TMP/prev-exh/summary.md")" "moon-catalog-exhausted" "summary.md lists moon-catalog-exhausted"

begin_case "inventory: rename, role move, retirement, replacement and collisions"
# Rename without preserving map_id fails validate-transition; preserving map_id succeeds
FX_REN_BASE="$(clone_fx)"
mkdir -p "$FX_REN_BASE/.agents/skills/smoke-api"
cat > "$FX_REN_BASE/.agents/skills/smoke-api/SKILL.md" <<'EOF'
---
name: smoke-api
map_role: verification
map_moon: phoebe
description: Smoke API endpoints that validate contracts and routes in CI
---
EOF
git -C "$FX_REN_BASE" add -A && git -C "$FX_REN_BASE" commit -qm "add smoke-api"
"$TEST_PYTHON" "$BUILD" "$TMP/ren-base-site" --repo "$FX_REN_BASE" >/dev/null

FX_REN_BAD="$(fixture_repo)"
rm -rf "$FX_REN_BAD" && git clone -q "$FX_REN_BASE" "$FX_REN_BAD"
git -C "$FX_REN_BAD" config user.email "t@e.com" && git -C "$FX_REN_BAD" config user.name "T"
git -C "$FX_REN_BAD" mv .agents/skills/smoke-api .agents/skills/api-smoke
sed -i 's/name: smoke-api/name: api-smoke/' "$FX_REN_BAD/.agents/skills/api-smoke/SKILL.md"
git -C "$FX_REN_BAD" add -A && git -C "$FX_REN_BAD" commit -qm "bad rename"
"$TEST_PYTHON" "$BUILD" "$TMP/ren-bad-site" --repo "$FX_REN_BAD" >/dev/null
run "$TEST_PYTHON" "$INV" validate-transition --base-repo "$FX_REN_BASE" --candidate-repo "$FX_REN_BAD" --base-site "$TMP/ren-base-site" --candidate-site "$TMP/ren-bad-site"
assert_exit 1 "rename that changes stable ID fails validate-transition"

FX_REN_OK="$(fixture_repo)"
rm -rf "$FX_REN_OK" && git clone -q "$FX_REN_BASE" "$FX_REN_OK"
git -C "$FX_REN_OK" config user.email "t@e.com" && git -C "$FX_REN_OK" config user.name "T"
git -C "$FX_REN_OK" mv .agents/skills/smoke-api .agents/skills/api-smoke
sed -i 's/name: smoke-api/name: api-smoke\nmap_id: smoke-api/' "$FX_REN_OK/.agents/skills/api-smoke/SKILL.md"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/moon-catalog.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["command_aliases"]["smoke-api"] = "smoke-api"
p.write_text(json.dumps(d, indent=2), encoding="utf-8")' "$FX_REN_OK"
git -C "$FX_REN_OK" add -A && git -C "$FX_REN_OK" commit -qm "good rename"
"$TEST_PYTHON" "$BUILD" "$TMP/ren-ok-site" --repo "$FX_REN_OK" >/dev/null
run "$TEST_PYTHON" "$INV" validate-transition --base-repo "$FX_REN_BASE" --candidate-repo "$FX_REN_OK" --base-site "$TMP/ren-base-site" --candidate-site "$TMP/ren-ok-site"
assert_exit 0 "rename preserving map_id passes validate-transition"

# Role move retains already-reviewed moon claim and derives borrowed status
FX_MOVE="$(fixture_repo)"
rm -rf "$FX_MOVE" && git clone -q "$FX_REN_BASE" "$FX_MOVE"
git -C "$FX_MOVE" config user.email "t@e.com" && git -C "$FX_MOVE" config user.name "T"
sed -i 's/map_role: verification/map_role: test/' "$FX_MOVE/.agents/skills/smoke-api/SKILL.md"
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/moon-catalog.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["moons"]["phoebe"]["analogies"]["test"] = "Distant capture checks edge tests."
p.write_text(json.dumps(d, indent=2), encoding="utf-8")' "$FX_MOVE"
git -C "$FX_MOVE" add -A && git -C "$FX_MOVE" commit -qm "move to test"
"$TEST_PYTHON" "$BUILD" "$TMP/move-site" --repo "$FX_MOVE" >/dev/null
run "$TEST_PYTHON" "$INV" validate-transition --base-repo "$FX_REN_BASE" --candidate-repo "$FX_MOVE" --base-site "$TMP/ren-base-site" --candidate-site "$TMP/move-site"
assert_exit 0 "role move preserving moon succeeds"
assert_eq "('jupiter', 'build', 'saturn', 'phoebe')" "$("$TEST_PYTHON" -c 'import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
s = d["inventory"]["skills"]["smoke-api"]
m = d["celestial"]["moons"]["smoke-api"]
print((s["host"], s["group"], m["parent"]["id"], m["catalog_id"]))' "$TMP/move-site/map-data.json")" \
  "role move updates host/group and keeps original parent for borrowed check"

# Deletion without retirement passes reduced single build but fails validate-transition
FX_DEL="$(fixture_repo)"
rm -rf "$FX_DEL" && git clone -q "$FX_REN_BASE" "$FX_DEL"
git -C "$FX_DEL" config user.email "t@e.com" && git -C "$FX_DEL" config user.name "T"
git -C "$FX_DEL" rm -rq .agents/skills/smoke-api
git -C "$FX_DEL" commit -qm "unrecorded delete"
run "$TEST_PYTHON" "$BUILD" "$TMP/del-site" --repo "$FX_DEL"
assert_exit 0 "reduced single build does not require transition history"
run "$TEST_PYTHON" "$INV" validate-transition --base-repo "$FX_REN_BASE" --candidate-repo "$FX_DEL" --base-site "$TMP/ren-base-site" --candidate-site "$TMP/del-site"
assert_exit 1 "missing retirement fails validate-transition"

# Ambiguous delete + add without replacements fails, with replacements passes
FX_AMBIG="$(fixture_repo)"
rm -rf "$FX_AMBIG" && git clone -q "$FX_REN_BASE" "$FX_AMBIG"
git -C "$FX_AMBIG" config user.email "t@e.com" && git -C "$FX_AMBIG" config user.name "T"
git -C "$FX_AMBIG" rm -rq .agents/skills/smoke-api
mkdir -p "$FX_AMBIG/.agents/skills/fresh-probe"
cat > "$FX_AMBIG/.agents/skills/fresh-probe/SKILL.md" <<'EOF'
---
name: fresh-probe
map_role: test
description: Fresh probe unrelated to smoke api
---
EOF
"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/moon-catalog.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["retired"]["smoke-api"] = {"moon": "phoebe", "released": False, "reason": "Removed endpoint"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")' "$FX_AMBIG"
git -C "$FX_AMBIG" add -A && git -C "$FX_AMBIG" commit -qm "ambig del+add"
"$TEST_PYTHON" "$BUILD" "$TMP/ambig-site" --repo "$FX_AMBIG" >/dev/null
run "$TEST_PYTHON" "$INV" validate-transition --base-repo "$FX_REN_BASE" --candidate-repo "$FX_AMBIG" --base-site "$TMP/ren-base-site" --candidate-site "$TMP/ambig-site"
assert_exit 1 "ambiguous delete+add without replacement record fails"

"$TEST_PYTHON" -c 'import json, pathlib, sys
p = pathlib.Path(sys.argv[1]) / "docs/map/moon-catalog.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["replacements"]["smoke-api"] = {"new_id": "fresh-probe", "reason": "Independent probe replaces old API smoke"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")' "$FX_AMBIG"
git -C "$FX_AMBIG" add -A && git -C "$FX_AMBIG" commit -qm "add replacement"
"$TEST_PYTHON" "$BUILD" "$TMP/ambig-ok-site" --repo "$FX_AMBIG" >/dev/null
run "$TEST_PYTHON" "$INV" validate-transition --base-repo "$FX_REN_BASE" --candidate-repo "$FX_AMBIG" --base-site "$TMP/ren-base-site" --candidate-site "$TMP/ambig-ok-site"
assert_exit 0 "ambiguous delete+add with replacement record passes"

# Two skills claiming same moon fails
FX_COL="$(clone_fx)"
mkdir -p "$FX_COL/.agents/skills/s1" "$FX_COL/.agents/skills/s2"
printf -- '---\nname: s1\nmap_role: verification\nmap_moon: phoebe\ndescription: S1\n---\n' > "$FX_COL/.agents/skills/s1/SKILL.md"
printf -- '---\nname: s2\nmap_role: verification\nmap_moon: phoebe\ndescription: S2\n---\n' > "$FX_COL/.agents/skills/s2/SKILL.md"
git -C "$FX_COL" add -A && git -C "$FX_COL" commit -qm collision
run "$TEST_PYTHON" "$BUILD" "$TMP/col-site" --repo "$FX_COL"
assert_exit 1 "concurrent duplicate moon claim fails nonzero"

# Legacy v1 base -> enriched v2 candidate transition passes bootstrap check
mkdir -p "$TMP/legacy-base-site"
printf '<!doctype html><html><body>legacy</body></html>\n' > "$TMP/legacy-base-site/index.html"
"$TEST_PYTHON" -c 'import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
d.pop("snapshot_schema", None)
d.pop("inventory", None)
d.pop("celestial", None)
open(sys.argv[2], "w", encoding="utf-8").write(json.dumps(d))' "$TMP/ren-base-site/map-data.json" "$TMP/legacy-base-site/map-data.json"
run "$TEST_PYTHON" "$INV" validate-transition --base-repo "$FX_REN_BASE" --candidate-repo "$FX_REN_BASE" --base-site "$TMP/legacy-base-site" --candidate-site "$TMP/ren-base-site"
assert_exit 0 "legacy v1 base to enriched v2 candidate transition succeeds"

# Missing checkout fails cleanly with checkout diagnostic
run "$TEST_PYTHON" "$INV" validate-transition --base-repo "$TMP/nonexistent" --candidate-repo "$FX_REN_BASE" --base-site "$TMP/ren-base-site" --candidate-site "$TMP/ren-base-site"
assert_exit 1 "missing checkout exits nonzero"
finish
