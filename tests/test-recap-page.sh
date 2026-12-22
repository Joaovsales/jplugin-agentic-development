#!/usr/bin/env bash
# Browser proof for the visual recap page (#283): a rendered recap is driven at
# 1440, 390 and 375 px in light and dark by tests/fixtures/visual-recap/check_page.py
# (shared theme paper, no overflow, keyboard tabs, deep links, disclosure, skip
# link, reference links, no console errors).
#
# Like test-plan-page.sh: without the `playwright` Python package it prints a
# loud SKIP and passes, unless REQUIRE_BROWSER=1. PLAN_PAGE_PYTHON picks the
# interpreter, PLAN_PAGE_CHANNEL a browser channel, PLAN_PAGE_EXECUTABLE a
# Chromium binary, and PLAN_PAGE_SHOTS keeps the screenshots.
set -u

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

RENDER="$(under_test .agents/skills/visual-recap/scripts)/visual-render.py"
FIX="$(under_test tests/fixtures/visual-recap)"
# the shared page shell the recap is built from: a change there re-runs this check
under_test .agents/references/jplugin-theme.css >/dev/null
under_test .agents/skills/visual-plan/scripts/plan_page.py >/dev/null
under_test .agents/skills/visual-plan/scripts/plan_page.js >/dev/null
PY="${PLAN_PAGE_PYTHON:-$TEST_PYTHON}"
BROWSER=()
[ -n "${PLAN_PAGE_CHANNEL:-}" ] && BROWSER+=(--channel "$PLAN_PAGE_CHANNEL")
[ -n "${PLAN_PAGE_EXECUTABLE:-}" ] && BROWSER+=(--executable "$PLAN_PAGE_EXECUTABLE")

TMP="$(fixture_dir)"
SHOTS="${PLAN_PAGE_SHOTS:-$TMP/shots}"

if ! "$PY" -c 'import playwright' >/dev/null 2>&1; then
  if [ "${REQUIRE_BROWSER:-0}" = "1" ]; then
    assert_eq "playwright importable" "missing" "browser: REQUIRE_BROWSER=1 but $PY cannot import playwright"
  else
    skip "browser: $PY cannot import playwright — the recap is NOT browser-checked (set PLAN_PAGE_PYTHON, or REQUIRE_BROWSER=1 to fail)"
  fi
  finish
  exit $?
fi

assert_exit 0 "page: the fixture recap renders" -- "$TEST_PYTHON" "$RENDER" --input "$FIX/model.json" -o "$TMP/recap.html"
run "$PY" "$FIX/check_page.py" "$TMP/recap.html" --shots "$SHOTS" "${BROWSER[@]}"
assert_exit 0 "browser: every view passes"
assert_contains "$output" "checked 6 views, 0 problems" "browser: six views checked"

# sabotage: the checker fails a page that overflows, logs an error or drops the shared theme
sed -e 's#</main>#<div style="width:3000px">wide</div><script>console.error("boom")</script></main>#' \
    -e 's#--paper: \#f7f7f4#--paper: \#000000#' "$TMP/recap.html" > "$TMP/broken.html"
run "$PY" "$FIX/check_page.py" "$TMP/broken.html" "${BROWSER[@]}"
assert_exit 1 "sabotage: a broken recap fails the check"
assert_contains "$output" "390px light: page overflows" "sabotage: overflow is named with its view"
assert_contains "$output" "console error: boom" "sabotage: console errors are named"
assert_contains "$output" "expected the shared theme's paper" "sabotage: a page off the shared theme is caught"
finish
