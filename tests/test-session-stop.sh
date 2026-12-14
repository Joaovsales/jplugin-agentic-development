# tests/test-session-stop.sh — the SessionEnd hook: it warns when the session
# ends with commits not pushed, and writes nothing.
#
# Every run happens inside a fixture repo.
. "$(dirname "$0")/lib.sh"

HOOK="$(under_test .agents/hooks/session-stop.sh)"

# stop_hook <repo> [ENV=VAL...] — run the hook with <repo> as cwd.
stop_hook() {
  local repo="$1"; shift
  run env "$@" \
    bash -c 'cd "$1" && exec bash "$2"' _ "$repo" "$HOOK"
}

# commit <repo> <name> — one commit touching <name>.
commit() {
  echo "$2" > "$1/$2"
  git -C "$1" add -A
  git -C "$1" commit -qm "add $2"
}

# repo_with_origin — a fixture repo with one commit, pushed to a bare origin.
repo_with_origin() {
  local repo bare
  repo="$(fixture_repo)" || exit 143
  bare="$(fixture_dir)" || exit 143
  git -C "$bare" init -q --bare
  commit "$repo" a.txt
  git -C "$repo" remote add origin "$bare"
  git -C "$repo" push -q -u origin HEAD >/dev/null 2>&1
  printf '%s\n' "$repo"
}

REPO="$(repo_with_origin)"
BRANCH="$(git -C "$REPO" branch --show-current)"

# ── § unpushed: the documented warning, only when commits are ahead ──────────
stop_hook "$REPO"
assert_not_contains "ok:$output" "unpushed" "Everything pushed: no warning"
assert_eq "" "$output" "Everything pushed: silent"

commit "$REPO" b.txt
stop_hook "$REPO"
assert_exit 0 "Unpushed commit: the hook still exits 0"
assert_contains "$output" "SESSION END: 1 unpushed commit(s) on $BRANCH" \
  "Unpushed commit: the warning counts the commit and names the branch"
assert_contains "$output" "origin/$BRANCH" "Unpushed commit: the warning names the upstream"
assert_contains "$output" "Run: git push -u origin $BRANCH" "Unpushed commit: the warning names the fix"

commit "$REPO" c.txt
stop_hook "$REPO"
assert_contains "$output" "SESSION END: 2 unpushed commit(s)" "Two commits ahead: the count is 2"

# ── No upstream: warns only for a clean tree with commits ────────────────────
LOCAL="$(fixture_repo)"
stop_hook "$LOCAL"
assert_eq "" "$output" "No upstream, no commits: silent"

commit "$LOCAL" a.txt
stop_hook "$LOCAL"
assert_contains "$output" "has no upstream" "No upstream, clean tree with commits: warns"
assert_contains "$output" "Run: git push -u origin" "No upstream: names the fix"

echo dirty > "$LOCAL/dirty.txt"
stop_hook "$LOCAL"
assert_eq "" "$output" "No upstream, dirty tree: silent"

# ── Not a repository: nothing is printed ────────────────────────────────────
stop_hook "$(fixture_dir)"
assert_exit 0 "Outside a repository: exits 0"
assert_eq "" "$output" "Outside a repository: silent"

# ── Kill switch ──────────────────────────────────────────────────────────────
stop_hook "$REPO" SKIP_SESSION_STOP=1
assert_exit 0 "SKIP_SESSION_STOP=1: exits 0"
assert_eq "" "$output" "SKIP_SESSION_STOP=1: no warning although commits are unpushed"

# ── No session sentinel (#564): no hook writes or reads one ──────────────────
for hook in .agents/hooks/*.sh; do
  assert_file_not_matches "$(under_test "$hook")" 'claude-code-session-active|CLAUDE_SESSION_SENTINEL' \
    "No sentinel: $hook neither writes nor reads the session-active sentinel"
done

finish
