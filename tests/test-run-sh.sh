#!/bin/bash
# tests/test-run-sh.sh — the runner's contract and the interpreter resolution
# in tests/lib.sh (#136): per-file timing, stdin closed for every file,
# `--jobs N` with the same RESULT and exit status as a serial run, and
# TEST_PYTHON resolved once, away from the Windows Store launcher.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
BOX="$(fixture_dir)"
# run_box [VAR=value]... <command>... — run a fixture suite with the library's CI
# knobs (REQUIRE_ALL, REQUIRE_BROWSER) unset; CI exports them, and a run that
# wants one sets it back through a leading VAR=value. TEST_IN_DOCKER=0 keeps a
# Windows host with Docker up from handing the box to the container.
run_box() { env -u REQUIRE_ALL -u REQUIRE_BROWSER TEST_IN_DOCKER=0 "$@"; }

# A miniature repo: the real runner and library plus three one-line test files.
mkdir -p "$BOX/tests"
cp "$REPO/tests/run.sh" "$REPO/tests/lib.sh" "$BOX/tests/"
printf '%s\n' '. "$(dirname "$0")/lib.sh"' 'assert_eq a a "alpha holds"' 'finish' > "$BOX/tests/test-alpha.sh"
printf '%s\n' '. "$(dirname "$0")/lib.sh"' 'assert_eq a b "beta breaks"' 'finish' > "$BOX/tests/test-beta.sh"
printf '%s\n' '. "$(dirname "$0")/lib.sh"' 'payload="$(cat)"' \
  'assert_eq "" "$payload" "stdin is closed for the file [$payload]"' 'finish' > "$BOX/tests/test-stdin.sh"

# --- serial run: streaming output, a trailer per file, one summary ------------
# stdin is a pipe that stays open for a while and then delivers a token: a
# runner that leaks its stdin into the files lets test-stdin.sh read the token.
OUT="$(run_box TEST_JOBS=1 bash "$BOX/tests/run.sh" < <(sleep 2; echo leaked) 2>&1)"; STATUS=$?
assert_eq "1" "$STATUS" "serial: exit 1 when a file fails"
assert_contains "$OUT" "RESULT: 1/3 test files FAILED" "serial: RESULT line unchanged"
assert_contains "$OUT" "=== tests/test-alpha.sh ===" "serial: header per file is kept"
assert_eq "3" "$(printf '%s\n' "$OUT" | grep -c -E '^--- tests/test-[a-z]+\.sh: [0-9]+ s ---$')" \
  "serial: an elapsed-seconds trailer follows every file"
assert_contains "$OUT" "TOTAL: 3 files, wall " "serial: total wall time is summarised"
assert_contains "$OUT" "(jobs=1)" "serial: summary names the job count"
assert_contains "$OUT" "SLOWEST:" "serial: the slowest files are listed"
assert_contains "$OUT" "ok   stdin is closed for the file []" "serial: each file runs with stdin closed"
assert_eq "tests/test-alpha.sh" "$(printf '%s\n' "$OUT" | grep -m1 '^=== ' | cut -d' ' -f2)" \
  "serial: files run in discovery order"
# The summary sums every file's trailer: two passing assertions (alpha, stdin),
# one failing (beta), nothing expected to fail or skipped.
assert_contains "$OUT" "ASSERTIONS: 2 passed, 1 failed, 0 xfail, 0 skipped" \
  "serial: the summary sums passed, failed, xfail and skipped across files"

# --- --jobs N: same verdict, whole blocks, no interleaving -------------------
POUT="$(run_box bash "$BOX/tests/run.sh" --jobs 3 < <(sleep 2; echo leaked) 2>&1)"; PSTATUS=$?
assert_eq "1" "$PSTATUS" "jobs: exit 1 when a file fails"
assert_contains "$POUT" "RESULT: 1/3 test files FAILED" "jobs: RESULT line identical to serial"
assert_contains "$POUT" "(jobs=3)" "jobs: summary names the job count"
assert_eq "3" "$(printf '%s\n' "$POUT" | grep -c '^=== tests/test-')" "jobs: every file gets one header"
assert_eq "3" "$(printf '%s\n' "$POUT" | grep -c -E '^--- tests/test-[a-z]+\.sh: [0-9]+ s ---$')" \
  "jobs: every file gets one trailer"
# A block is header, body, trailer for the same file; a header inside another
# file's block would mean two files' output interleaved.
BLOCKS_OK="$(printf '%s\n' "$POUT" | awk '
  /^=== tests\// { if (open != "") bad = 1; open = $2; next }
  /^--- tests\// { name = $2; sub(/:$/, "", name); if (name != open) bad = 1; open = ""; next }
  END { print (bad ? "interleaved" : "whole") }')"
assert_eq "whole" "$BLOCKS_OK" "jobs: each file's output is printed as one block"
assert_contains "$POUT" "ok   stdin is closed for the file []" "jobs: files still run with stdin closed"
assert_contains "$POUT" "ASSERTIONS: 2 passed, 1 failed, 0 xfail, 0 skipped" \
  "jobs: the summary sums the trailers the same way"

# A skipped file reaches the sum. The trailer has one grammar, the library's: a
# file that exits 0 without it (the legacy `N assertions passed` form, or no
# trailer at all) is counted as failed and named, never silently left out of the sum.
printf '%s\n' '. "$(dirname "$0")/lib.sh"' 'skip "nothing to run here"' 'finish' > "$BOX/tests/test-skipper.sh"
printf '%s\n' 'printf "  ok   old style\n  -> 4 assertions passed\n"' > "$BOX/tests/test-old.sh"
SKOUT="$(run_box TEST_JOBS=1 bash "$BOX/tests/run.sh" </dev/null 2>&1)"
assert_contains "$SKOUT" "ASSERTIONS: 2 passed, 1 failed, 0 xfail, 1 skipped" \
  "summary: a skip is summed and a legacy-trailer file adds nothing"
assert_contains "$SKOUT" "FAIL tests/test-old.sh: no assertion trailer" \
  "summary: a file whose trailer is not the library's is named as a failure"
assert_contains "$SKOUT" "RESULT: 2/5 test files FAILED" \
  "summary: the file without a trailer is counted as a failed file"
POUT_OLD="$(run_box bash "$BOX/tests/run.sh" --jobs 3 </dev/null 2>&1)"
assert_contains "$POUT_OLD" "FAIL tests/test-old.sh: no assertion trailer" \
  "jobs: a file without the library's trailer is named as a failure too"
assert_contains "$POUT_OLD" "RESULT: 2/5 test files FAILED" \
  "jobs: the file without a trailer is counted as a failed file"
rm -f "$BOX/tests/test-skipper.sh" "$BOX/tests/test-old.sh"
printf '%s\n' 'printf "  ok   says nothing\n"' > "$BOX/tests/test-silent.sh"
SIOUT="$(run_box TEST_JOBS=1 bash "$BOX/tests/run.sh" tests/test-silent.sh </dev/null 2>&1)"; SISTATUS=$?
assert_eq "1" "$SISTATUS" "summary: a file that exits 0 with no trailer fails the run"
assert_contains "$SIOUT" "FAIL tests/test-silent.sh: no assertion trailer" "summary: the silent file is named"
rm -f "$BOX/tests/test-silent.sh"

ENV_OUT="$(run_box TEST_JOBS=2 bash "$BOX/tests/run.sh" </dev/null 2>&1)"
assert_contains "$ENV_OUT" "(jobs=2)" "TEST_JOBS: the environment sets the job count"
CPUS="$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN)"
DEFAULT_OUT="$(run_box env -u TEST_JOBS bash "$BOX/tests/run.sh" </dev/null 2>&1)"
assert_contains "$DEFAULT_OUT" "(jobs=$CPUS)" "default: one job per CPU when nothing sets the count"

# --- Docker hand-off: Windows with a daemon, or TEST_IN_DOCKER=1 -------------
# tests/docker.sh is a stub that shows what it was handed; uname and docker are
# stubs too, so the Windows branch runs on any host.
mkdir -p "$BOX/winbin"
printf '#!/bin/sh\necho MINGW64_NT-10.0\n' > "$BOX/winbin/uname"
printf '#!/bin/sh\n[ "$1" = info ] && exit "${DOCKER_INFO_EXIT:-0}"\nexit 9\n' > "$BOX/winbin/docker"
chmod +x "$BOX/winbin/uname" "$BOX/winbin/docker"
printf '%s\n' 'printf "docker.sh got: %s\n" "$*"' > "$BOX/tests/docker.sh"
HANDOFF="$(run_box TEST_IN_DOCKER= PATH="$BOX/winbin:$PATH" bash "$BOX/tests/run.sh" --jobs 2 tests/test-alpha.sh </dev/null 2>&1)"
assert_eq "docker.sh got: --jobs 2 tests/test-alpha.sh" "$HANDOFF" \
  "docker: on Windows with a daemon, the run and its arguments go to tests/docker.sh"
NATIVE="$(run_box TEST_IN_DOCKER= DOCKER_INFO_EXIT=1 PATH="$BOX/winbin:$PATH" bash "$BOX/tests/run.sh" tests/test-alpha.sh </dev/null 2>&1)"
assert_contains "$NATIVE" "RESULT: all 1 test files passed" "docker: on Windows with no daemon, the run stays native"
NATIVE="$(run_box TEST_IN_DOCKER=0 PATH="$BOX/winbin:$PATH" bash "$BOX/tests/run.sh" tests/test-alpha.sh </dev/null 2>&1)"
assert_contains "$NATIVE" "RESULT: all 1 test files passed" "docker: TEST_IN_DOCKER=0 keeps a Windows run native"
FORCED="$(run_box TEST_IN_DOCKER=1 bash "$BOX/tests/run.sh" tests/test-alpha.sh </dev/null 2>&1)"
assert_eq "docker.sh got: tests/test-alpha.sh" "$FORCED" "docker: TEST_IN_DOCKER=1 hands any host's run to tests/docker.sh"
rm -f "$BOX/tests/docker.sh"

rm -f "$BOX/tests/test-beta.sh"
GREEN="$(run_box bash "$BOX/tests/run.sh" --jobs 2 </dev/null 2>&1)"; GSTATUS=$?
assert_eq "0" "$GSTATUS" "jobs: exit 0 when every file passes"
assert_contains "$GREEN" "RESULT: all 2 test files passed" "jobs: green RESULT line unchanged"

for bad_jobs in 0 abc ""; do
  run_box bash "$BOX/tests/run.sh" --jobs "$bad_jobs" </dev/null >"$BOX/bad.out" 2>&1; BAD=$?
  assert_eq "2" "$BAD" "usage: --jobs '$bad_jobs' is refused with exit 2"
  assert_file_contains "$BOX/bad.out" "positive integer" "usage: --jobs '$bad_jobs' names the rule"
done
run_box TEST_JOBS=1 bash "$BOX/tests/run.sh" --frobnicate </dev/null >"$BOX/bad.out" 2>&1
assert_eq "2" "$?" "usage: an unknown flag exits 2"

# --- named files: only those run; a missing one is a usage error --------------
NAMED="$(run_box bash "$BOX/tests/run.sh" tests/test-alpha.sh </dev/null 2>&1)"; NSTATUS=$?
assert_eq "0" "$NSTATUS" "named: exit 0 when the named file passes"
assert_contains "$NAMED" "=== tests/test-alpha.sh ===" "named: the named file runs"
assert_not_contains "$NAMED" "test-stdin.sh" "named: an unnamed file does not run"
assert_contains "$NAMED" "RESULT: all 1 test files passed" "named: the RESULT counts only named files"
NAMED="$(run_box bash "$BOX/tests/run.sh" --jobs 2 tests/test-alpha.sh tests/test-stdin.sh </dev/null 2>&1)"
assert_contains "$NAMED" "RESULT: all 2 test files passed" "named: --jobs combines with named files"
run_box bash "$BOX/tests/run.sh" tests/test-missing.sh </dev/null >"$BOX/bad.out" 2>&1
assert_eq "2" "$?" "named: a missing named path exits 2"
assert_file_contains "$BOX/bad.out" "tests/test-missing.sh" "named: the missing path is named"

# --- timeout: a hung file is failed, named and bounded (AC 7) -----------------
# A file that outlives TEST_FILE_TIMEOUT is killed and reported as a failure,
# serial and --jobs alike, instead of consuming the CI job (PR #177).
TBOX="$BOX/timeout"
mkdir -p "$TBOX/tests"
cp "$REPO/tests/run.sh" "$REPO/tests/lib.sh" "$TBOX/tests/"
# The limit is generous for the quick file: a spawn costs seconds on Windows.
printf '%s\n' 'sleep 60' 'printf "  ok   never reached\n"' > "$TBOX/tests/test-hang.sh"
printf '%s\n' 'printf "  ok   quick file holds\n  -> 1 passed, 0 failed, 0 xfail, 0 skipped\n"' > "$TBOX/tests/test-quick.sh"
TOUT="$(run_box TEST_FILE_TIMEOUT=4 TEST_JOBS=1 bash "$TBOX/tests/run.sh" </dev/null 2>&1)"; TSTATUS=$?
assert_eq "1" "$TSTATUS" "timeout: serial run exits 1 when a file times out"
assert_contains "$TOUT" "FAIL tests/test-hang.sh timed out after 4 s" "timeout: serial run names the file and the limit"
assert_contains "$TOUT" "RESULT: 1/2 test files FAILED" "timeout: the timed-out file is counted as failed"
assert_contains "$TOUT" "ok   quick file holds" "timeout: the other file still runs"
assert_not_contains "$TOUT" "never reached" "timeout: the hung file stops where it hung"
HUNG_S="$(printf '%s\n' "$TOUT" | sed -n 's/^--- tests\/test-hang\.sh: \([0-9]*\) s ---$/\1/p')"
assert_true "timeout: the file is stopped at the limit, not after its 60 s sleep (took ${HUNG_S:-?} s)" -- test "${HUNG_S:-99}" -lt 60
TPOUT="$(run_box TEST_FILE_TIMEOUT=4 bash "$TBOX/tests/run.sh" --jobs 2 </dev/null 2>&1)"; TPSTATUS=$?
assert_eq "1" "$TPSTATUS" "timeout: --jobs run exits 1 when a file times out"
assert_contains "$TPOUT" "FAIL tests/test-hang.sh timed out after 4 s" "timeout: --jobs run names the file and the limit"
assert_contains "$TPOUT" "RESULT: 1/2 test files FAILED" "timeout: --jobs run counts the timed-out file as failed"
for bad_timeout in 0 abc; do
  run_box TEST_FILE_TIMEOUT="$bad_timeout" bash "$TBOX/tests/run.sh" </dev/null >"$BOX/bad.out" 2>&1
  assert_eq "2" "$?" "timeout: TEST_FILE_TIMEOUT='$bad_timeout' is refused with exit 2"
  assert_file_contains "$BOX/bad.out" "TEST_FILE_TIMEOUT wants a positive integer" "timeout: TEST_FILE_TIMEOUT='$bad_timeout' names the rule"
done
rm -f "$TBOX/tests/test-hang.sh"
assert_eq "0" "$(run_box TEST_FILE_TIMEOUT=4 bash "$TBOX/tests/run.sh" </dev/null >/dev/null 2>&1; echo $?)" \
  "timeout: a file inside the limit is untouched"

# --- skip protocol and CI settings (AC 7, AC 8, D6, D9) -----------------------
# tests/test-plan-page.sh under a Python without playwright prints SKIP and
# passes; with REQUIRE_ALL=1 the skip is a failure, so CI can never go green
# without the browser check.
printf '#!/bin/sh\nexit 1\n' > "$BOX/py-no-playwright"
chmod +x "$BOX/py-no-playwright"
PP_OUT="$(run_box PLAN_PAGE_PYTHON="$BOX/py-no-playwright" bash "$REPO/tests/test-plan-page.sh" </dev/null 2>&1)"; PP_STATUS=$?
assert_eq "0" "$PP_STATUS" "skip: the plan-page file passes when playwright is missing"
assert_contains "$PP_OUT" "SKIP browser: " "skip: the missing browser is announced as a SKIP"
assert_contains "$PP_OUT" "1 skipped" "skip: the trailer counts the skip"
PP_OUT="$(run_box REQUIRE_ALL=1 PLAN_PAGE_PYTHON="$BOX/py-no-playwright" bash "$REPO/tests/test-plan-page.sh" </dev/null 2>&1)"; PP_STATUS=$?
assert_eq "1" "$PP_STATUS" "skip: REQUIRE_ALL=1 turns the missing-browser skip into a failure"
assert_contains "$PP_OUT" "REQUIRE_ALL=1 and 1 skipped" "skip: the failure names REQUIRE_ALL"
WORKFLOW="$REPO/.github/workflows/tests.yml"
assert_file_contains "$WORKFLOW" 'REQUIRE_ALL: "1"' "ci: tests.yml sets REQUIRE_ALL=1"
assert_file_contains "$WORKFLOW" 'REQUIRE_BROWSER: "1"' "ci: tests.yml sets REQUIRE_BROWSER=1 (D9)"
assert_file_contains "$WORKFLOW" 'TEST_JOBS: "4"' "ci: tests.yml runs with TEST_JOBS=4 (D6)"
assert_file_contains "$WORKFLOW" 'pip install playwright' "ci: tests.yml installs the playwright package"
assert_file_contains "$WORKFLOW" 'playwright install --with-deps chromium' "ci: tests.yml installs chromium"
assert_file_contains "$WORKFLOW" '~/.cache/ms-playwright' "ci: tests.yml caches the chromium download"
assert_file_contains "$WORKFLOW" 'run: bash tests/run.sh' "ci: the suite command is verbatim, parallelism comes from the environment"
WIN="$REPO/.github/workflows/tests-windows.yml"
assert_file_contains "$WIN" 'runs-on: windows-latest' "ci: tests-windows.yml runs on a Windows runner (#130)"
assert_file_contains "$WIN" 'shell: bash' "ci: tests-windows.yml runs the suite under Git Bash"
assert_file_contains "$WIN" 'actions/setup-python' "ci: tests-windows.yml uses a native Python"
assert_file_contains "$WIN" 'TEST_PLATFORM: msys-ci' "ci: tests-windows.yml selects the CI rows of expected-failures.txt"
assert_file_contains "$WIN" 'REQUIRE_BROWSER: "1"' "ci: tests-windows.yml sets REQUIRE_BROWSER=1"
assert_file_contains "$WIN" 'tzdata' "ci: tests-windows.yml installs the time zone database Windows Python lacks (#129)"
assert_file_contains "$WIN" 'TEMP: ${{ runner.temp }}' "ci: tests-windows.yml gives the suite a long-form temp directory (#129)"
assert_file_contains "$WIN" 'run: bash tests/run.sh 2>&1 | tee windows-suite.log' "ci: tests-windows.yml runs the suite command verbatim, its log teed"
assert_file_not_matches "$WIN" 'shell: bash \{0\}' "ci: tests-windows.yml keeps the default bash shell, whose pipefail carries the suite's exit through tee"
assert_file_contains "$WIN" 'if: always()' "ci: tests-windows.yml uploads the log on a red run too"
assert_file_contains "$WIN" 'path: windows-suite.log' "ci: tests-windows.yml uploads the suite log"
assert_file_contains "$WIN" 'retention-days: 30' "ci: tests-windows.yml keeps the log 30 days"
# The docs-only skip is AGENTS.md's `Docs only:` line, on both triggers:
# the workflow ignores exactly the paths that line declares, and none while it
# declares none (#684).
DOCS_ONLY_LINE="$(sed -n 's/^Docs only: //p' "$REPO/AGENTS.md")"
if [ -n "$DOCS_ONLY_LINE" ]; then
  read -ra DOCS_ONLY <<<"$DOCS_ONLY_LINE"
  WANT_IGNORE="paths-ignore: [$(printf '"%s", ' "${DOCS_ONLY[@]}")"; WANT_IGNORE="${WANT_IGNORE%, }]"
  assert_eq "2" "$(grep -cxF "    $WANT_IGNORE" "$WIN")" "ci: tests-windows.yml skips AGENTS.md's Docs only paths on pull requests and pushes"
else
  assert_eq "0" "$(grep -cE '^[[:space:]]*paths-ignore:' "$WIN" || true)" \
    "ci: tests-windows.yml ignores no path while AGENTS.md declares no Docs only line"
fi
assert_file_contains "$WIN" 'TEST_IN_DOCKER: "0"' "ci: tests-windows.yml runs natively, never in a Linux container"
assert_file_contains "$WIN" 'cancel-in-progress: true' "ci: tests-windows.yml cancels superseded runs"
assert_file_not_matches "$WIN" "continue-on-error" "ci: tests-windows.yml never hides a red run"

# --- TEST_PYTHON resolution ---------------------------------------------------
LIB="$REPO/tests/lib.sh"
assert_eq "/preset/python" "$(TEST_PYTHON=/preset/python "$BASH" -c '. "$1"; printf %s "$TEST_PYTHON"' _ "$LIB")" \
  "TEST_PYTHON: a preset value wins"
assert_eq "42" "$(env -u TEST_PYTHON "$BASH" -c '. "$1"; "$TEST_PYTHON" -c "print(42)"' _ "$LIB" 2>&1)" \
  "TEST_PYTHON: resolves to a working interpreter on this machine"
assert_eq "yes" "$(env -u TEST_PYTHON "$BASH" -c 'set -eu; . "$1"; [ -n "$TEST_PYTHON" ] && echo yes' _ "$LIB")" \
  "TEST_PYTHON: the library loads under set -eu"

# A fake Windows layout: the Store alias first on PATH, two real CPython builds
# under LOCALAPPDATA, handed over with backslashes as Git Bash does.
FAKE="$BOX/fake"
mkdir -p "$FAKE/WindowsApps" "$FAKE/local/Programs/Python/Python39" "$FAKE/local/Programs/Python/Python312" "$FAKE/bin"
printf '#!/bin/sh\nexit 99\n' > "$FAKE/WindowsApps/python3"
printf '#!/bin/sh\necho 3.9\n' > "$FAKE/local/Programs/Python/Python39/python.exe"
printf '#!/bin/sh\necho 3.12\n' > "$FAKE/local/Programs/Python/Python312/python.exe"
printf '#!/bin/sh\necho on-path\n' > "$FAKE/bin/python3"
chmod +x "$FAKE/WindowsApps/python3" "$FAKE/local/Programs/Python/Python39/python.exe" \
  "$FAKE/local/Programs/Python/Python312/python.exe" "$FAKE/bin/python3"
BACKSLASHED="$FAKE/local"; BACKSLASHED=${BACKSLASHED//\//\\}

resolve_with() {  # <PATH> <LOCALAPPDATA>; the all-users install root is pointed nowhere
  env -u TEST_PYTHON PATH="$1" LOCALAPPDATA="$2" TEST_PYTHON_SYSTEM_ROOT="$BOX/nowhere" \
    "$BASH" -c '. "$1"; printf %s "$TEST_PYTHON"' _ "$LIB"
}
assert_eq "$FAKE/local/Programs/Python/Python312/python.exe" "$(resolve_with "$FAKE/WindowsApps" "$BACKSLASHED")" \
  "TEST_PYTHON: skips the Store launcher and picks the newest real CPython"
assert_eq "python3" "$(resolve_with "$FAKE/bin:$FAKE/WindowsApps" "$BACKSLASHED")" \
  "TEST_PYTHON: a python3 that is not the Store launcher wins over the install scan"
assert_eq "python3" "$(resolve_with "$FAKE/WindowsApps" "$BOX/nowhere")" \
  "TEST_PYTHON: with only the launcher available, the name stays python3 as before"
printf '#!/bin/sh
echo py
' > "$FAKE/bin/py"; chmod +x "$FAKE/bin/py"; rm -f "$FAKE/bin/python3"
assert_eq "py" "$(resolve_with "$FAKE/bin:$FAKE/WindowsApps" "$BOX/nowhere")" \
  "TEST_PYTHON: the py launcher is the last resort before the plain name"
case "$(now_ms)" in ''|*[!0-9]*) fail "now_ms: returns milliseconds as digits" "$(now_ms)" ;;
  *) pass "now_ms: returns milliseconds as digits" ;; esac

finish
