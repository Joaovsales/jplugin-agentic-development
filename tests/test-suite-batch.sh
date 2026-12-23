#!/bin/bash
# specs/suite-batch.md — worker suite selection and coordinator close.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
BATCH="$REPO/.agents/skills/wrap-up-session/scripts/batch.py"
PY="$TEST_PYTHON"

assert_eq full "$(JPLUGIN_BATCH_ID= "$PY" "$BATCH" mode baseline 2>/dev/null)" "solo: build uses the full suite"
assert_eq full "$(JPLUGIN_BATCH_ID= "$PY" "$BATCH" mode wrap-up 2>/dev/null)" "solo: wrap-up uses the full suite"
assert_eq skip "$(JPLUGIN_BATCH_ID=sample "$PY" "$BATCH" mode baseline 2>/dev/null)" "batch: build omits its baseline"
assert_eq affected "$(JPLUGIN_BATCH_ID=sample "$PY" "$BATCH" mode wrap-up 2>/dev/null)" "batch: wrap-up selects affected tests"

# Run the documented close command with actual Git fetch/merge/push and cached-suite
# against an isolated origin. The existing gh fixture records all PR calls.
BOX="$(fixture_dir)"
WORK="$(fixture_repo)"
ORIGIN="$BOX/origin.git"
HERE="fixture-owner/fixture-repo"
URL="https://github.com/$HERE.git"
mkdir -p "$BOX/bin" "$BOX/ghdata"
gh_mock "$BOX/bin/gh"
export GH_MOCK_DIR="$BOX/ghdata" GH_MOCK_LOG="$BOX/gh.log" BATCH_RUN_LOG="$BOX/runs"
git -C "$WORK" checkout -q -B master
git -C "$WORK" commit -q --allow-empty -m base
BASE="$(git -C "$WORK" rev-parse HEAD)"
git clone -q --bare "$WORK" "$ORIGIN" || fail "batch fixture: clone origin"
git -C "$WORK" remote add origin "$URL"
git -C "$WORK" config "url.$ORIGIN.insteadOf" "$URL"
for pull in 7 8; do
  git -C "$WORK" switch -q -c "worker-$pull" "$BASE"
  printf '%s\n' "$pull" > "$WORK/worker-$pull.txt"
  git -C "$WORK" add "worker-$pull.txt"
  git -C "$WORK" commit -q -m "worker $pull"
  git -C "$WORK" push -q origin "HEAD:refs/pull/$pull/head" || fail "batch fixture: ship worker ref"
done
H7="$(git -C "$WORK" rev-parse worker-7)"
H8="$(git -C "$WORK" rev-parse worker-8)"
export BATCH_TEST_ORIGIN="$ORIGIN" BATCH_TEST_URL="$URL" BATCH_TEST_H7="$H7" BATCH_TEST_H8="$H8"
export BATCH_TEST_REAL_GIT="$(command -v git)" BATCH_TEST_GH="$BOX/gh-fixture"
mv "$BOX/bin/gh" "$BATCH_TEST_GH"
# Git Bash opens gh.exe for a missing gh, so the launcher goes before the script is rewritten.
rm -f "$BOX/bin/gh.exe"
cat > "$BOX/bin/gh" <<'EOF_GH'
#!/bin/bash
if [ "${BATCH_TEST_RACE:-}" = pull-advance ] && [[ "$*" == *'/pulls/7/ccr/ready_for_review' ]]; then
  sed -i "s/$BATCH_TEST_H7/$BATCH_TEST_H8/" "$GH_MOCK_DIR/pulls.json"
fi
if [ "${BATCH_TEST_RACE:-}" = promotion-error ] && [[ "$*" == *'/pulls/8/ccr/ready_for_review' ]]; then
  printf 'HTTP 502 readiness unavailable\n' >&2
  exit 1
fi
exec "$BATCH_TEST_GH" "$@"
EOF_GH
cat > "$BOX/bin/git" <<'EOF_GIT'
#!/bin/bash
if [ "$1 $2" = "remote get-url" ]; then
  # Represent the local origin URL as GitHub to the identity check only.
  # Under Git Bash the variable reaches this script through the native Python as
  # D:\..., while git prints the /tmp form it was configured with.
  origin="$BATCH_TEST_ORIGIN"
  if command -v cygpath >/dev/null; then origin="$(cygpath -u "$origin")"; fi
  "$BATCH_TEST_REAL_GIT" "$@" | while IFS= read -r url; do
    [ "$url" != "$origin" ] || url="$BATCH_TEST_URL"
    printf '%s\n' "$url"
  done
  exit "${PIPESTATUS[0]}"
fi
if [ "${BATCH_TEST_RACE:-}" = base-advance ] && [ "$1" = push ] && [[ "$*" == *':refs/heads/batch/base-race' ]]; then
  "$BATCH_TEST_REAL_GIT" --git-dir="$BATCH_TEST_ORIGIN" update-ref refs/heads/master "$BATCH_TEST_H7"
fi
exec "$BATCH_TEST_REAL_GIT" "$@"
EOF_GIT
chmod +x "$BOX/bin/"{git,gh}
exe_shim "$BOX/bin/git"
exe_shim "$BOX/bin/gh"
cat > "$BOX/pulls.json" <<EOF_PULLS
[
  {"number":7,"state":"open","draft":true,"base":{"ref":"master"},"head":{"sha":"$H7","ref":"worker-7","repo":{"full_name":"$HERE"}}},
  {"number":8,"state":"open","draft":true,"base":{"ref":"master"},"head":{"sha":"$H8","ref":"worker-8","repo":{"full_name":"$HERE"}}}
]
EOF_PULLS

cat > "$BOX/suite.sh" <<'EOF_SUITE'
printf '%s\n' "$1" >> "$BATCH_RUN_LOG"
if [ "$1" = probe-one ]; then
  test -f worker-7.txt && test ! -e worker-8.txt
  exit $?
fi
test -f worker-7.txt && test -f worker-8.txt || exit 4
case "$1" in
  red) exit 7 ;;
  stale) sed -i 's/"draft":true/"state":"closed","draft":true/' "$GH_MOCK_DIR/pulls.json" ;;
  dirty) printf 'dirty\n' > suite-modified.txt ;;
esac
EOF_SUITE

close_case() {
  local scenario="$1"
  shift
  cp "$BOX/pulls.json" "$GH_MOCK_DIR/pulls.json"
  if [ "$scenario" = fork ]; then
    sed -i "s|$HERE|fork-owner/fixture-repo|g" "$GH_MOCK_DIR/pulls.json"
  fi
  : > "$GH_MOCK_LOG"
  : > "$BATCH_RUN_LOG"
  (cd "$WORK" && PATH="$BOX/bin:$PATH" "$PY" "$BATCH" close "$@" master "batch/$scenario" 7 8 -- \
    bash "$BOX/suite.sh" "$scenario") >"$BOX/$scenario.log" 2>&1
}

assert_unpublished() {
  assert_eq "" "$(git -C "$WORK" ls-remote origin "refs/heads/batch/$1")" "$1: no integration push"
  assert_file_not_matches "$GH_MOCK_LOG" '/ccr/ready_for_review' "$1: no PR promotion"
}

git -C "$WORK" push -q origin "$BASE:refs/heads/batch/existing" || fail "batch fixture: create occupied remote ref"
close_case existing
assert_eq 2 "$?" "existing: the coordinator refuses an occupied integration branch"
assert_eq "$BASE" "$(git -C "$WORK" ls-remote origin refs/heads/batch/existing | cut -f1)" \
  "existing: leaves the unrelated branch untouched"
assert_eq "" "$(cat "$BATCH_RUN_LOG")" "existing: refuses before running the suite"
assert_file_not_matches "$GH_MOCK_LOG" '/ccr/ready_for_review' "existing: draft PRs stay draft"

close_case fork --check-only
assert_eq 2 "$?" "fork: check-only refuses a head from outside origin"
assert_eq "" "$(cat "$BATCH_RUN_LOG")" "fork: the suite never runs"
assert_unpublished fork

git -C "$WORK" remote set-url --push origin https://github.com/other-owner/other-repo.git
close_case wrong-origin
assert_eq 2 "$?" "origin: a separate push repository is refused"
assert_eq "" "$(cat "$BATCH_RUN_LOG")" "origin: refuses before testing"
assert_unpublished wrong-origin
git -C "$WORK" config --unset remote.origin.pushurl

close_case red
assert_eq 7 "$?" "red: the coordinator returns the suite status"
assert_eq red "$(cat "$BATCH_RUN_LOG")" "red: exactly one run on the combined tree"
assert_unpublished red

close_case check --check-only
assert_eq 0 "$?" "check-only: the same integration completes"
assert_eq check "$(cat "$BATCH_RUN_LOG")" "check-only: runs the same combined-tree gate"
assert_unpublished check

(cd "$WORK" && PATH="$BOX/bin:$PATH" "$PY" "$BATCH" close --check-only master batch/probe-one 7 -- \
  bash "$BOX/suite.sh" probe-one) >"$BOX/probe-one.log" 2>&1
assert_eq 0 "$?" "probe: the documented subset command tests just one batch member"
assert_unpublished probe-one

close_case stale
assert_eq 2 "$?" "stale: rejected after a PR changes during verification"
assert_unpublished stale
close_case dirty
assert_eq 2 "$?" "dirty: a green command that modifies the tested tree cannot publish"
assert_unpublished dirty
rm -f "$WORK/suite-modified.txt"

COMMON="$(git -C "$WORK" rev-parse --path-format=absolute --git-common-dir)"
mkdir -p "$COMMON/cached-suite/lock"
printf '%s 2026-01-01T00:00:00Z\n' "$$" > "$COMMON/cached-suite/lock/owner"
CACHED_SUITE_MAX_WAIT_SECONDS=0 close_case refused
assert_eq 3 "$?" "refused: coordinator propagates cached-suite admission refusal"
assert_eq "" "$(cat "$BATCH_RUN_LOG")" "refused: the test command never ran"
assert_unpublished refused
rm -f "$COMMON/cached-suite/lock/owner"
rmdir "$COMMON/cached-suite/lock"

BATCH_TEST_RACE=base-advance close_case base-race
assert_eq 2 "$?" "base race: a concurrent base advance rejects publication"
assert_unpublished base-race
git --git-dir="$ORIGIN" update-ref refs/heads/master "$BASE"

BATCH_TEST_RACE=pull-advance close_case pull-race
assert_eq 2 "$?" "pull race: a head moving during readiness rejects publication"
assert_eq "" "$(git -C "$WORK" ls-remote origin refs/heads/batch/pull-race)" "pull race: withdraws only the tested integration ref"
assert_true "pull race: restores all promoted PRs to draft" -- \
  "$PY" -c 'import json, sys; assert all(pull["draft"] for pull in json.load(open(sys.argv[1])))' \
  "$GH_MOCK_DIR/pulls.json"

BATCH_TEST_RACE=promotion-error close_case promotion-error
assert_eq 2 "$?" "promotion error: refuses when the second promotion fails"
assert_eq "" "$(git -C "$WORK" ls-remote origin refs/heads/batch/promotion-error)" "promotion error: withdraws the integration ref"
assert_true "promotion error: restores the first PR to draft" -- \
  "$PY" -c 'import json, sys; assert all(pull["draft"] for pull in json.load(open(sys.argv[1])))' \
  "$GH_MOCK_DIR/pulls.json"

git -C "$WORK" -c tag.gpgsign=false tag -a -m "fixture tag" batch-local-tag "$H7"
git -C "$WORK" config push.followTags true
close_case green
assert_eq 0 "$?" "green: batch close succeeds"
assert_eq green "$(cat "$BATCH_RUN_LOG")" "green: one full run tests both workers together"
assert_contains "$(cat "$BOX/green.log")" "cached-suite: running " "green: uses the cached-suite wrapper"
assert_eq "$(git -C "$WORK" rev-parse HEAD)" \
  "$(git -C "$WORK" ls-remote origin refs/heads/batch/green | cut -f1)" "green: only the verified integration ref lands"
assert_eq "$BASE" "$(git -C "$WORK" ls-remote origin refs/heads/master | cut -f1)" "green: the base branch was not pushed"
assert_true "green: the integration contains worker 7's pinned head" -- git -C "$WORK" merge-base --is-ancestor "$H7" HEAD
assert_true "green: the integration contains worker 8's pinned head" -- git -C "$WORK" merge-base --is-ancestor "$H8" HEAD
assert_eq 2 "$(grep -c '/ccr/ready_for_review' "$GH_MOCK_LOG")" "green: exactly the two tested PRs are marked ready"

assert_eq "" "$(git -C "$WORK" ls-remote origin refs/tags/batch-local-tag)" "green: only the integration ref is published even with followTags"

# Observe draft state at the actual worker push, then exercise new-PR creation
# with the same batch environment and the same adapter wrap-up uses.
cp "$BOX/pulls.json" "$GH_MOCK_DIR/pulls.json"
"$PY" -c 'import json, sys; from pathlib import Path; p=Path(sys.argv[1]); pulls=json.loads(p.read_text()); pulls.append({**pulls[0], "number": 9, "draft": False, "base": {"ref": "release"}}); p.write_text(json.dumps(pulls))' "$GH_MOCK_DIR/pulls.json"
: > "$GH_MOCK_LOG"
cat > "$ORIGIN/hooks/pre-receive" <<'EOF_RECEIVE'
#!/bin/bash
while read -r old new ref; do
  [ "$ref" != refs/heads/worker-7 ] || "$BATCH_TEST_PY" -c 'import json,sys; assert all(p["draft"] for p in json.load(open(sys.argv[1])) if p["head"]["ref"] == "worker-7")' "$GH_MOCK_DIR/pulls.json" || exit 1
done
EOF_RECEIVE
chmod +x "$ORIGIN/hooks/pre-receive"
git -C "$WORK" switch -q worker-7
(cd "$WORK" && PATH="$BOX/bin:$PATH" BATCH_TEST_PY="$PY" JPLUGIN_BATCH_ID=example "$PY" "$BATCH" worker-push) >"$BOX/worker-push.log" 2>&1
assert_eq 0 "$?" "worker: redrafts an existing open PR before pushing"
assert_file_contains "$GH_MOCK_LOG" '/pulls/9/ccr/convert_to_draft' "worker: redrafts another PR for the same head"
assert_eq "$H7" "$(git -C "$WORK" ls-remote origin refs/heads/worker-7 | cut -f1)" "worker: pushes the branch"
printf 'fixture body\n' > "$BOX/body.md"
git -C "$WORK" switch -q -c worker-new
(cd "$WORK" && PATH="$BOX/bin:$PATH" JPLUGIN_BATCH_ID=example "$PY" "${BATCH%/*}/gh_pr.py" create \
  --base master --title "Worker draft" --body-file "$BOX/body.md") >"$BOX/worker-draft.log" 2>&1
assert_eq 0 "$?" "worker: the PR adapter creates a batch PR"
assert_true "worker: new PR creation requests draft status through the adapter" -- \
  "$PY" -c 'import json, sys; assert any(pull.get("title") == "Worker draft" and pull["draft"] for pull in json.load(open(sys.argv[1])))' \
  "$GH_MOCK_DIR/pulls.json"

# #525: a branch whose every change matches the base's `Docs only:` globs skips
# the suite before any slot is touched; anything else keeps the usual policy.
DOCS="$(fixture_repo)"
git -C "$DOCS" checkout -q -B master
printf '# rules\n<!-- jplugin-agentic-development:end -->\nFull suite: bash run.sh\nDocs only: docs/** *.md !docs/tests/**\n' > "$DOCS/AGENTS.md"
mkdir -p "$DOCS/docs/tests" "$DOCS/src"
printf 'a\n' > "$DOCS/docs/guide.md"; printf 'x\n' > "$DOCS/src/app.py"
git -C "$DOCS" add -A && git -C "$DOCS" commit -q -m base
docs_mode() { (cd "$DOCS" && JPLUGIN_BATCH_ID= "$PY" "$BATCH" mode wrap-up --base master 2>"$DOCS.err"); }
docs_branch() { git -C "$DOCS" checkout -q -f master && git -C "$DOCS" clean -qfd && git -C "$DOCS" checkout -q -B "$1"; }

docs_branch docs-only
printf 'b\n' >> "$DOCS/docs/guide.md"; printf 'c\n' > "$DOCS/README.md"
git -C "$DOCS" commit -qam docs && git -C "$DOCS" add README.md && git -C "$DOCS" commit -qm readme
# A held suite lock must not matter: the skip never asks cached-suite for it.
STORE="$(git -C "$DOCS" rev-parse --path-format=absolute --git-common-dir)/cached-suite"
mkdir -p "$STORE/lock" && printf '%s 0\n' "$$" > "$STORE/lock/owner"
assert_eq docs-only "$(docs_mode)" "docs-only: every changed path matches the declaration"
assert_file_contains "$DOCS.err" "suite skipped: all 2 changed path(s)" "docs-only: the reason counts the paths"
assert_file_contains "$DOCS.err" ":AGENTS.md" "docs-only: the reason names the base's declaration"
assert_eq "lock" "$(ls -A "$STORE")" "docs-only: the skip writes no suite record"
assert_eq "$$ 0" "$(cat "$STORE/lock/owner")" "docs-only: the skip leaves the held slot alone"
rm -rf "$STORE"
printf 'd\n' > "$DOCS/docs/new.md"
assert_eq docs-only "$(docs_mode)" "docs-only: an untracked docs file keeps the skip"
assert_file_contains "$DOCS.err" "plus uncommitted changes" "docs-only: the reason says the tree is dirty"
printf 'y\n' > "$DOCS/src/new.py"
assert_eq full "$(docs_mode)" "docs-only: an untracked code file runs the suite"

docs_branch mixed
printf 'b\n' >> "$DOCS/docs/guide.md"; printf 'y\n' >> "$DOCS/src/app.py"
git -C "$DOCS" commit -qam mixed
assert_eq full "$(docs_mode)" "docs-only: a mixed change runs the suite"

docs_branch excluded
printf 't\n' > "$DOCS/docs/tests/case.md"
git -C "$DOCS" add -A && git -C "$DOCS" commit -qm excluded
assert_eq full "$(docs_mode)" "docs-only: a path under a ! exception runs the suite"

docs_branch widened
# Only the declaration changes, and AGENTS.md itself matches `*.md`: the
# comparison with the base's line is the only thing that runs the suite.
sed -i 's|^Docs only: .*|Docs only: docs/** *.md|' "$DOCS/AGENTS.md"
git -C "$DOCS" commit -qam widen
assert_eq full "$(docs_mode)" "docs-only: a branch that changes the declaration runs the suite"

docs_branch moved
git -C "$DOCS" mv src/app.py docs/app.md && git -C "$DOCS" commit -qm move
assert_eq full "$(docs_mode)" "docs-only: code moved under a docs glob runs the suite"

docs_branch unknown-base
assert_eq full "$(cd "$DOCS" && JPLUGIN_BATCH_ID= "$PY" "$BATCH" mode wrap-up --base no-such-ref 2>"$DOCS.err")" \
  "docs-only: a base that cannot be resolved keeps the usual policy"
assert_file_contains "$DOCS.err" "docs-only not checked" "docs-only: the unverified scope is named"

docs_branch undeclared
git -C "$DOCS" checkout -q master && sed -i '/^Docs only:/d' "$DOCS/AGENTS.md" && git -C "$DOCS" commit -qam undeclare
git -C "$DOCS" checkout -q -B undeclared-docs
printf 'b\n' >> "$DOCS/docs/guide.md" && git -C "$DOCS" commit -qam docs
assert_eq full "$(docs_mode)" "docs-only: no declaration keeps the full suite"
assert_eq affected "$(cd "$DOCS" && JPLUGIN_BATCH_ID=sample "$PY" "$BATCH" mode wrap-up --base master 2>/dev/null)" "docs-only: no declaration keeps the batch policy"
git -C "$DOCS" checkout -q master && printf 'Docs only: docs/{a,b}/**\n' >> "$DOCS/AGENTS.md" && git -C "$DOCS" commit -qam unreadable
git -C "$DOCS" checkout -q -B unreadable-docs
printf 'c\n' >> "$DOCS/docs/guide.md" && git -C "$DOCS" commit -qam docs
assert_eq full "$(docs_mode)" "docs-only: an unreadable glob keeps the full suite"
assert_file_contains "$DOCS.err" "docs-only not checked" "docs-only: an unreadable glob is refused out loud"
run "$PY" "$BATCH" mode baseline --base master
assert_exit 2 "docs-only: --base is refused for the build baseline"

BUILD="$REPO/.agents/skills/build/SKILL.md"
WRAP="$REPO/.agents/skills/wrap-up-session/SKILL.md"
GUIDE="$REPO/.agents/skills/wrap-up-session/references/batch-close.md"
for file in "$REPO/AGENTS.md" "$REPO/.agents/skills/build/references/harness-dispatch.md"; do
  assert_file_contains "$file" "JPLUGIN_BATCH_ID" "workflow: $(basename "$file") documents worker opt-in"
  assert_file_contains "$file" "batch-close.md" "workflow: $(basename "$file") points coordinators to batch close"
done
assert_file_contains "$BUILD" "batch.py mode baseline" "workflow: build uses the tested baseline selector"
assert_file_contains "$WRAP" "batch.py mode wrap-up" "workflow: wrap-up uses the tested affected selector"
assert_file_contains "$WRAP" "mode wrap-up --base" "workflow: wrap-up asks for the docs-only skip"
assert_file_contains "$WRAP" "draft before pushing" "workflow: a reused worker PR stays draft during push"
assert_file_contains "$GUIDE" "batch.py close master batch/" "workflow: coordinator command is documented"
assert_file_contains "$GUIDE" "batch.py close --check-only" "workflow: red-run bisection uses the diagnostic command"

finish
