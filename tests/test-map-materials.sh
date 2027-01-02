#!/usr/bin/env bash
# Offline WebGL2 cold-startup material budgets, asset order, and orientation
# negative regressions for the star map (split from tests/test-map.sh so each
# CI test file runs one Chromium process per section within the 300 s limit).
set -u

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$(under_test scripts/build-map.py)"
INV="$(under_test scripts/map_inventory.py)"
FIX="$(under_test tests/fixtures/map)"
under_test docs/map >/dev/null
under_test .agents/skills/task-registry/scripts/registry/lanes.py >/dev/null
TMP="$(fixture_dir)"

begin_case "browser: offline WebGL2 cold materials and orientation regressions"
PY="${PLAN_PAGE_PYTHON:-$TEST_PYTHON}"
BROWSER=()
[ -n "${PLAN_PAGE_EXECUTABLE:-}" ] && BROWSER+=(--executable "$PLAN_PAGE_EXECUTABLE")
if ! "$PY" -c 'import playwright' >/dev/null 2>&1; then
  if [ "${REQUIRE_BROWSER:-0}" = "1" ]; then
    assert_eq "playwright importable" "missing" "webgl-materials: REQUIRE_BROWSER=1 but $PY cannot import playwright"
  else
    skip "webgl-materials: $PY cannot import playwright — cold materials and orientation checks skipped (set PLAN_PAGE_PYTHON, or REQUIRE_BROWSER=1 to fail)"
  fi
  finish
  exit $?
fi
if [ -z "${STAR_MAP_VENDOR_DIR:-}" ] || [ ! -d "${STAR_MAP_VENDOR_DIR:-}" ]; then
  if [ "${REQUIRE_BROWSER:-0}" = "1" ]; then
    assert_eq "vendor dir exists" "missing" "webgl-materials: REQUIRE_BROWSER=1 but STAR_MAP_VENDOR_DIR is unset or missing"
  else
    skip "webgl-materials: STAR_MAP_VENDOR_DIR is unset or missing — cold materials and orientation checks skipped (provision with check_webgl.py --provision-vendor)"
  fi
  finish
  exit $?
fi

run "$TEST_PYTHON" "$BUILD" "$TMP/site"
assert_exit 0 "webgl-materials: map site builds cleanly"

run_live() {
  local log="$TMP/webgl-materials-live.log"
  "$@" </dev/null 2>&1 | tee "$log"
  status="${PIPESTATUS[0]}"
  output="$(cat "$log")"
}

run_live "$PY" "$FIX/check_webgl.py" "$TMP/site" --section cold ${BROWSER[@]+"${BROWSER[@]}"}
assert_exit 0 "webgl cold: materials startup, order, credits and 2K eviction pass"
assert_contains "$output" " 0 problems" "webgl cold: WebGL2 cold materials checked"

run_live "$PY" "$FIX/check_webgl.py" "$TMP/site" --section neg ${BROWSER[@]+"${BROWSER[@]}"}
assert_exit 0 "webgl neg: planet flip-X, flip-Y and Earth/Mars swap regressions rejected"
assert_contains "$output" " 0 problems" "webgl neg: orientation negative regressions checked"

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
finish
