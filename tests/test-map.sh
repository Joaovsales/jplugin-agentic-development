#!/usr/bin/env bash
# The star map (specs/star-map.md): scripts/build-map.py builds a complete site
# from this repository, an unplaced or removed skill never breaks the build, and
# the page shows what was generated.
#
# The page check needs the `playwright` Python package; without it that part
# prints a loud SKIP, unless REQUIRE_BROWSER=1. PLAN_PAGE_PYTHON and
# PLAN_PAGE_EXECUTABLE pick the interpreter and browser, as in test-plan-page.sh.
set -u

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$(under_test scripts/build-map.py)"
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
for name in index.html map.css map.js; do assert_file_exists "$TMP/site/$name" "build: the site has $name"; done

begin_case "build: skills come and go"
mkdir -p "$TMP/repo/docs" "$TMP/repo/.agents/skills/newcomer" "$TMP/repo/.claude-plugin"
cp -R "$REPO_ROOT/docs/map" "$TMP/repo/docs/map"
cp -R "$REPO_ROOT/.agents/skills/task-registry" "$TMP/repo/.agents/skills/task-registry"
cp "$REPO_ROOT/.claude-plugin/plugin.json" "$TMP/repo/.claude-plugin/plugin.json"
printf -- '---\nname: newcomer\ndescription: "New \\"here\\" in <place>."\n---\nRun /task-registry.\n' > "$TMP/repo/.agents/skills/newcomer/SKILL.md"
printf '# Agent Instructions\n' > "$TMP/repo/AGENTS.md"
"$TEST_PYTHON" -c 'print("big " * 40000)' > "$TMP/repo/.agents/skills/newcomer/big.md"
git -C "$TMP/repo" init -q
git -C "$TMP/repo" add -A
git -C "$TMP/repo" -c user.name=t -c user.email=t@example.com commit -qm fixture
for private in .agents/skills/newcomer docs/map .agents/skills/task-registry/lanes; do
  printf 'private-notes\n' > "$TMP/repo/$private/private-notes.md"
done
run "$TEST_PYTHON" "$BUILD" "$TMP/small" --repo "$TMP/repo"
assert_exit 0 "small: a repository without the placed skills still builds"
assert_contains "$output" "/build is placed in scripts/build-map.py but no longer exists" "small: a removed skill is named"
assert_eq "['newcomer']" "$(ask "$TMP/small" 'd["rings"][-1]["skills"]')" "small: an unplaced skill lands in the Toolkit"
assert_eq 'New "here" in <place>.' "$(ask "$TMP/small" 'd["skills"]["newcomer"]["description"]')" "small: a quoted description is unescaped"
assert_eq "['task-registry']" "$(ask "$TMP/small" 'd["skills"]["newcomer"]["calls"]')" "small: a /skill mention becomes a link"
assert_eq "" "$(grep -rl 'private-notes' "$TMP/small"; find "$TMP/small" -name 'private-notes*')" \
  "small: an untracked file is never copied, embedded or named"
assert_eq "(True, False)" "$(ask "$TMP/small" 'tuple(".agents/skills/newcomer/big.md" in x for x in (d["skills"]["newcomer"]["files"], f))')" \
  "small: a file over the size limit is listed without its text"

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
finish
