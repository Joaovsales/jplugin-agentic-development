#!/usr/bin/env bash
# Offline WebGL2 cold-startup material budgets, asset order, and orientation
# negative regressions for the star map (split from tests/test-map.sh so each
# CI test file runs one Chromium process per section within the 300 s limit).
set -u

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

BUILD="$(under_test scripts/build-map.py)"
FIX="$(under_test tests/fixtures/map)"
under_test docs/map >/dev/null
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
finish
