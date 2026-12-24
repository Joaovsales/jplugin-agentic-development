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

docs_branch committed-reverted
# The scope is the union of what is committed, staged and on disk: a change
# committed and then reverted on disk still ships.
printf 'b\n' >> "$DOCS/docs/guide.md"; printf 'y\n' >> "$DOCS/src/app.py"
git -C "$DOCS" commit -qam both; printf 'x\n' > "$DOCS/src/app.py"
assert_eq full "$(docs_mode)" "docs-only: a committed code change reverted on disk runs the suite"

docs_branch staged-reverted
printf 'b\n' >> "$DOCS/docs/guide.md"; printf 'y\n' >> "$DOCS/src/app.py"
git -C "$DOCS" add -A; printf 'x\n' > "$DOCS/src/app.py"
assert_eq full "$(docs_mode)" "docs-only: a staged code change reverted on disk runs the suite"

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

# Only active text declares: a `Docs only:` line a reader sees as an example or a
# comment is not a declaration, so the skip stays off.
git -C "$DOCS" checkout -q master
printf '# rules\n<!-- jplugin-agentic-development:end -->\nFull suite: bash run.sh\n<!-- Docs only: docs/** *.md -->\n' > "$DOCS/AGENTS.md"
git -C "$DOCS" commit -qam commented-declaration
docs_branch commented-declaration
printf 'b\n' >> "$DOCS/docs/guide.md" && git -C "$DOCS" commit -qam docs
assert_eq full "$(docs_mode)" "docs-only: a commented-out declaration keeps the full suite"
assert_eq "" "$(cat "$DOCS.err")" "docs-only: an inert declaration is not an error"

git -C "$DOCS" checkout -q master
printf '# rules\n<!-- jplugin-agentic-development:end -->\nFull suite: bash run.sh\n\140\140\140\nDocs only: docs/** *.md\n\140\140\140\n' > "$DOCS/AGENTS.md"
git -C "$DOCS" commit -qam fenced-declaration
docs_branch fenced-declaration
printf 'b\n' >> "$DOCS/docs/guide.md" && git -C "$DOCS" commit -qam docs
assert_eq full "$(docs_mode)" "docs-only: a fenced declaration keeps the full suite"

# A superseded malformed line is still only the last line that decides, as before.
git -C "$DOCS" checkout -q master
printf '# rules\n<!-- jplugin-agentic-development:end -->\nFull suite: bash run.sh\nDocs only: docs/{a,b}/**\nDocs only: docs/** *.md\n' > "$DOCS/AGENTS.md"
git -C "$DOCS" commit -qam superseded
docs_branch superseded-declaration
printf 'b\n' >> "$DOCS/docs/guide.md" && git -C "$DOCS" commit -qam docs
assert_eq docs-only "$(docs_mode)" "docs-only: a superseded malformed line does not cost the skip"
run "$PY" "$BATCH" mode baseline --base master
assert_exit 2 "docs-only: --base is refused for the build baseline"

# Isolated areas: a solo wrap-up whose every changed path sits inside ONE
# declared area runs the existing affected route; anything else keeps the full
# suite and says why on stderr. A batch worker and the build baseline are
# untouched by the declaration.
ISO="$(fixture_repo)"
git -C "$ISO" checkout -q -B master
printf '# rules\n<!-- jplugin-agentic-development:end -->\nFull suite: bash run.sh\nAffected tests: bash affected.sh --run {base}\nDocs only: docs/** *.md tasks/**\nIsolated areas: apps/web/** apps/api/**\n' > "$ISO/AGENTS.md"
mkdir -p "$ISO/apps/web" "$ISO/apps/api" "$ISO/docs" "$ISO/shared" "$ISO/tasks"
printf 'w\n' > "$ISO/apps/web/index.py"; printf 'a\n' > "$ISO/apps/api/main.py"
printf 'test -x .\n' > "$ISO/affected.sh"
printf 'd\n' > "$ISO/docs/guide.md"; printf 's\n' > "$ISO/shared/util.py"
printf 'h\n' > "$ISO/tasks/history.md"
git -C "$ISO" add -A && git -C "$ISO" commit -q -m base
iso_mode() { (cd "$ISO" && JPLUGIN_BATCH_ID= "$PY" "$BATCH" mode wrap-up --base master 2>"$ISO.err"); }
iso_branch() { git -C "$ISO" checkout -q -f master && git -C "$ISO" clean -qfd && git -C "$ISO" checkout -q -B "$1"; }

iso_branch one-area
printf 'w2\n' >> "$ISO/apps/web/index.py"
git -C "$ISO" commit -qam web
assert_eq affected "$(iso_mode)" "isolated: a change inside one declared area selects the affected route"
assert_file_contains "$ISO.err" "affected selected:" "isolated: the route and its reason are on stderr"
assert_file_contains "$ISO.err" "Isolated areas: apps/web/**" "isolated: the reason names the declaration and the area"
assert_file_contains "$ISO.err" ":AGENTS.md" "isolated: the reason names the base's declaration"

iso_branch with-records
printf 'w3\n' >> "$ISO/apps/web/index.py"
printf 'd2\n' >> "$ISO/docs/guide.md"
printf 'h2\n' >> "$ISO/tasks/history.md"
git -C "$ISO" commit -qam records
assert_eq affected "$(iso_mode)" "isolated: docs and task records accompany the area"
assert_file_contains "$ISO.err" "all 3 changed path(s)" "isolated: the reason counts every changed path"

iso_branch untracked-docs
printf 'd3\n' > "$ISO/docs/new.md"
printf 'w4\n' >> "$ISO/apps/web/index.py"
assert_eq affected "$(iso_mode)" "isolated: an untracked doc accompanies the area"
assert_file_contains "$ISO.err" "plus uncommitted changes" "isolated: the reason says the tree is dirty"

iso_branch shared
printf 'w5\n' >> "$ISO/apps/web/index.py"
printf 's2\n' >> "$ISO/shared/util.py"
git -C "$ISO" commit -qam shared
assert_eq full "$(iso_mode)" "isolated: a change outside the declared areas runs the full suite"
assert_file_contains "$ISO.err" "shared/util.py is outside" "isolated: the reason names the path that left the areas"

iso_branch two-areas
printf 'w6\n' >> "$ISO/apps/web/index.py"
printf 'a2\n' >> "$ISO/apps/api/main.py"
git -C "$ISO" commit -qam both
assert_eq full "$(iso_mode)" "isolated: changes spanning two areas run the full suite"
assert_file_contains "$ISO.err" "changes span 2 isolated areas" "isolated: the reason names the areas"

iso_branch moved-out
git -C "$ISO" mv apps/web/index.py shared/index.py && git -C "$ISO" commit -qm move
assert_eq full "$(iso_mode)" "isolated: a file moved out of the area runs the full suite"

iso_branch untracked-code
printf 'w7\n' >> "$ISO/apps/web/index.py"
printf 'x\n' > "$ISO/shared/new.py"
assert_eq full "$(iso_mode)" "isolated: an untracked file outside the areas runs the full suite"

iso_branch docs-only-change
printf 'd4\n' >> "$ISO/docs/guide.md"
git -C "$ISO" commit -qam docs
assert_eq docs-only "$(iso_mode)" "isolated: a declared docs-only change still skips the suite"

iso_branch shared-to-area
# Only a rename-aware scope sees the old path: shared code moved into an area.
git -C "$ISO" mv shared/util.py apps/web/util.py && git -C "$ISO" commit -qm move-in
assert_eq full "$(iso_mode)" "isolated: code moved from shared into an area runs the full suite"
assert_file_contains "$ISO.err" "shared/util.py is outside" "isolated: the reason names the path the file left"

iso_branch command-script
# The affected command names a script: editing it would change the evidence.
printf 'y\n' >> "$ISO/affected.sh"
git -C "$ISO" commit -qam cmd
assert_eq full "$(iso_mode)" "isolated: a change to the script the affected command names runs the full suite"
assert_file_contains "$ISO.err" "command names affected.sh" "isolated: the reason names the changed script"

iso_branch no-agents-md
git -C "$ISO" rm -q AGENTS.md && git -C "$ISO" commit -qm drop-rules
assert_eq full "$(iso_mode)" "isolated: a deleted AGENTS.md keeps the full suite"
assert_file_contains "$ISO.err" "no AGENTS.md" "isolated: the reason names the missing AGENTS.md"

iso_branch batch-both
printf 'w8\n' >> "$ISO/apps/web/index.py"
printf 'a3\n' >> "$ISO/apps/api/main.py"
git -C "$ISO" commit -qam both
assert_eq affected "$(cd "$ISO" && JPLUGIN_BATCH_ID=sample "$PY" "$BATCH" mode wrap-up --base master 2>"$ISO.err")" \
  "isolated: a batch worker keeps the affected route across two areas"
assert_eq "" "$(cat "$ISO.err")" "isolated: a batch worker hears no isolated reason"
assert_eq full "$(cd "$ISO" && JPLUGIN_BATCH_ID= "$PY" "$BATCH" mode baseline 2>"$ISO.err")" \
  "isolated: the build baseline keeps the full suite"

iso_branch nothing-changed
assert_eq full "$(iso_mode)" "isolated: an unchanged branch keeps the full suite"
assert_file_contains "$ISO.err" "no path changed in" "isolated: the reason says nothing changed"

iso_branch unknown-base
assert_eq full "$(cd "$ISO" && JPLUGIN_BATCH_ID= "$PY" "$BATCH" mode wrap-up --base no-such-ref 2>"$ISO.err")" \
  "isolated: an unresolvable base keeps the full suite"
assert_file_contains "$ISO.err" "docs-only not checked" "isolated: the unverified scope is named once"
assert_file_not_matches "$ISO.err" "isolated areas not checked" \
  "isolated: an unreadable scope is reported once, by the docs-only line"

git -C "$ISO" checkout -q master && sed -i '/^Affected tests:/d' "$ISO/AGENTS.md" && git -C "$ISO" commit -qam no-command
iso_branch no-command
printf 'w9\n' >> "$ISO/apps/web/index.py" && git -C "$ISO" commit -qam web9
assert_eq full "$(iso_mode)" "isolated: a project with no affected command runs the full suite"
assert_file_contains "$ISO.err" "no \`Affected tests:\` command" "isolated: the reason names the missing command"

git -C "$ISO" checkout -q master && printf 'Affected tests:\n' >> "$ISO/AGENTS.md" \
  && git -C "$ISO" commit -qam empty-command
iso_branch empty-command
printf 'w9b\n' >> "$ISO/apps/web/index.py" && git -C "$ISO" commit -qam web9b
assert_eq full "$(iso_mode)" "isolated: an empty affected line declares no command"
assert_file_contains "$ISO.err" "\`Affected tests:\` line declares no command" \
  "isolated: the empty line is named as no command"

git -C "$ISO" checkout -q master \
  && sed -i 's|^Affected tests:.*|Affected tests: bash affected.sh --run {base}|' "$ISO/AGENTS.md" \
  && sed -i 's|^Isolated areas:.*|Isolated areas: apps/{web,api}/**|' "$ISO/AGENTS.md" \
  && git -C "$ISO" commit -qam bad-glob
iso_branch bad-glob
printf 'w10\n' >> "$ISO/apps/web/index.py" && git -C "$ISO" commit -qam web10
assert_eq full "$(iso_mode)" "isolated: an unreadable area glob runs the full suite"
assert_file_contains "$ISO.err" "isolated areas not checked" "isolated: the unreadable glob is refused out loud"

git -C "$ISO" checkout -q master && sed -i 's|^Isolated areas:.*|Isolated areas: apps/web/** apps/api/**|' "$ISO/AGENTS.md" \
  && git -C "$ISO" commit -qam good-glob
iso_branch widened-areas
# AGENTS.md is a docs path here, so only the declaration comparison can force full.
sed -i 's|^Isolated areas:.*|Isolated areas: apps/web/** apps/api/** shared/**|' "$ISO/AGENTS.md"
printf 'w11\n' >> "$ISO/apps/web/index.py"
git -C "$ISO" add -A && git -C "$ISO" commit -qm widen
assert_eq full "$(iso_mode)" "isolated: a branch that widens the declaration runs the full suite"
assert_file_contains "$ISO.err" "edits the \`Isolated areas:\` declaration" \
  "isolated: the reason names the edited declaration"

iso_branch weakened-command
# The command is this route's only evidence, so the branch may not weaken it.
sed -i 's|^Affected tests:.*|Affected tests: true|' "$ISO/AGENTS.md"
printf 'w11b\n' >> "$ISO/apps/web/index.py"
git -C "$ISO" add -A && git -C "$ISO" commit -qm weaken
assert_eq full "$(iso_mode)" "isolated: a branch that weakens the affected command runs the full suite"
assert_file_contains "$ISO.err" "edits the \`Affected tests:\` command" \
  "isolated: the reason names the edited command"

git -C "$ISO" checkout -q master && sed -i 's|^Isolated areas:.*|Isolated areas: apps/** apps/web/**|' "$ISO/AGENTS.md" \
  && git -C "$ISO" commit -qam overlapping
iso_branch overlapping-areas
printf 'w11c\n' >> "$ISO/apps/web/index.py" && git -C "$ISO" commit -qam web11c
assert_eq full "$(iso_mode)" "isolated: a path matching two declared areas runs the full suite"
assert_file_contains "$ISO.err" "more than one declared isolated area" \
  "isolated: the reason names the ambiguous path"

git -C "$ISO" checkout -q master && sed -i 's|^Isolated areas:.*|Isolated areas:|' "$ISO/AGENTS.md" \
  && git -C "$ISO" commit -qam empty-areas
iso_branch empty-areas
printf 'w11d\n' >> "$ISO/apps/web/index.py" && git -C "$ISO" commit -qam web11d
assert_eq full "$(iso_mode)" "isolated: an empty areas line keeps the full suite"
assert_file_contains "$ISO.err" "declares no area" "isolated: an inert declaration is said out loud"

git -C "$ISO" checkout -q master && sed -i '/^Isolated areas:/d' "$ISO/AGENTS.md" && git -C "$ISO" commit -qam undeclare
iso_branch undeclared-areas
printf 'w12\n' >> "$ISO/apps/web/index.py" && git -C "$ISO" commit -qam web12
assert_eq full "$(iso_mode)" "isolated: no declaration keeps the full suite"
assert_eq "" "$(cat "$ISO.err")" "isolated: a project that declares nothing hears nothing"

# One throwaway repository per case: the declaration rules turn on the base's own
# AGENTS.md, so each case needs its own base.
END_MARK='<!-- jplugin-agentic-development:end -->'
CMD_LINE='Affected tests: bash affected.sh --run {base}'
AREAS_LINE='Isolated areas: apps/web/** apps/api/**'
seed_iso() {
  local d
  d="$(fixture_repo)" || exit 143
  git -C "$d" checkout -q -B master
  mkdir -p "$d/apps/web" "$d/apps/api" "$d/shared" "$d/docs" "$d/tasks"
  printf 'x\n' > "$d/apps/web/i.py"; printf 'x\n' > "$d/apps/api/m.py"
  printf 'x\n' > "$d/shared/u.py"; printf 'x\n' > "$d/docs/g.md"
  printf 'x\n' > "$d/tasks/h.md"; printf 'x\n' > "$d/affected.sh"
  printf '%b' "$2" > "$d/AGENTS.md"
  git -C "$d" add -A && git -C "$d" commit -q -m base && git -C "$d" checkout -q -b b
  printf '%s\n' "$d"
}
sel_iso() { (cd "$1" && JPLUGIN_BATCH_ID= "$PY" "$BATCH" mode wrap-up --base master 2>"$1.err"); }

R="$(seed_iso subdir "$END_MARK\n$CMD_LINE\nDocs only: docs/**\n$AREAS_LINE\n")"
printf 'y\n' >> "$R/apps/web/i.py"; printf 'n\n' > "$R/shared/new.py"
assert_eq full "$(cd "$R/apps/web" && JPLUGIN_BATCH_ID= "$PY" "$BATCH" mode wrap-up --base master 2>"$R.err")" \
  "scope: an untracked file outside the areas counts when run from a subdirectory"
assert_file_contains "$R.err" "shared/new.py is outside" "scope: the reason names the untracked path"
assert_eq full "$(cd "$R" && JPLUGIN_BATCH_ID= "$PY" "$BATCH" mode wrap-up --base master 2>/dev/null)" \
  "scope: the same tree from the root agrees with the subdirectory run"
rm -f "$R/shared/new.py"
assert_eq affected "$(cd "$R/apps/web" && JPLUGIN_BATCH_ID= "$PY" "$BATCH" mode wrap-up --base master 2>/dev/null)" \
  "scope: the area-only change is the control from a subdirectory"

R="$(seed_iso committed-reverted "$END_MARK\n$CMD_LINE\nDocs only: docs/**\n$AREAS_LINE\n")"
printf 'y\n' >> "$R/apps/web/i.py"; printf 'y\n' >> "$R/shared/u.py"
git -C "$R" commit -qam c; printf 'x\n' > "$R/shared/u.py"
assert_eq full "$(sel_iso "$R")" "scope: a committed change to shared code reverted on disk runs the full suite"
assert_file_contains "$R.err" "shared/u.py is outside" "scope: the reason names the committed path"

R="$(seed_iso staged-reverted "$END_MARK\n$CMD_LINE\nDocs only: docs/**\n$AREAS_LINE\n")"
printf 'y\n' >> "$R/apps/web/i.py"; printf 'y\n' >> "$R/shared/u.py"
git -C "$R" add -A; printf 'x\n' > "$R/shared/u.py"
assert_eq full "$(sel_iso "$R")" "scope: a staged change to shared code reverted on disk runs the full suite"

R="$(seed_iso commented "$END_MARK\n$CMD_LINE\n<!--\n$AREAS_LINE\n-->\n")"
printf 'y\n' >> "$R/apps/web/i.py"
assert_eq full "$(sel_iso "$R")" "declaration: a commented-out areas line keeps the full suite"
assert_eq "" "$(cat "$R.err")" "declaration: a commented-out areas line is not a declaration"

R="$(seed_iso fenced "$END_MARK\n$CMD_LINE\n\`\`\`\n$AREAS_LINE\n\`\`\`\n")"
printf 'y\n' >> "$R/apps/web/i.py"
assert_eq full "$(sel_iso "$R")" "declaration: an areas line in a code fence keeps the full suite"
assert_eq "" "$(cat "$R.err")" "declaration: a fenced areas line is not a declaration"

R="$(seed_iso managed "$AREAS_LINE\n$CMD_LINE\n$END_MARK\nprj\n")"
printf 'y\n' >> "$R/apps/web/i.py"
assert_eq full "$(sel_iso "$R")" "declaration: an areas line in the managed block keeps the full suite"

R="$(seed_iso two-lines "$END_MARK\n$CMD_LINE\nIsolated areas: apps/web/**\nIsolated areas: apps/api/**\n")"
printf 'y\n' >> "$R/apps/web/i.py"
assert_eq full "$(sel_iso "$R")" "declaration: two areas lines keep the full suite"
assert_file_contains "$R.err" "2 active \`Isolated areas:\` lines" "declaration: the reason counts the ambiguous lines"

R="$(seed_iso extra-cmd "$END_MARK\n$CMD_LINE\nDocs only: docs/** *.md\n$AREAS_LINE\n")"
printf 'y\n' >> "$R/apps/web/i.py"
sed -i "s|^$CMD_LINE|Affected tests: true\n&|" "$R/AGENTS.md"
git -C "$R" commit -qam insert
assert_eq full "$(sel_iso "$R")" "declaration: a branch that inserts a second affected command runs the full suite"
assert_file_contains "$R.err" "edits the \`Affected tests:\` command" "declaration: the reason names the edited command"

R="$(seed_iso glob-all "$END_MARK\n$CMD_LINE\nIsolated areas: **\n")"
printf 'y\n' >> "$R/apps/web/i.py"
assert_eq full "$(sel_iso "$R")" "declaration: a repo-wide areas glob keeps the full suite"
assert_file_contains "$R.err" "no literal top-level directory" "declaration: the reason names the glob that cannot scope"

R="$(seed_iso bang-area "$END_MARK\n$CMD_LINE\nIsolated areas: apps/web/** !apps/web/fixtures/**\n")"
printf 'y\n' >> "$R/apps/web/i.py"
assert_eq full "$(sel_iso "$R")" "declaration: an exception glob in an area keeps the full suite"
assert_file_contains "$R.err" "isolated areas not checked" "declaration: the refused glob is said out loud"

R="$(seed_iso docs-widened "$END_MARK\n$CMD_LINE\nDocs only: docs/** *.md\n$AREAS_LINE\n")"
printf 'y\n' >> "$R/apps/web/i.py"; printf 'n\n' > "$R/NOTES.txt"
sed -i 's|^Docs only:.*|Docs only: docs/** *.md NOTES.txt|' "$R/AGENTS.md"
git -C "$R" add -A && git -C "$R" commit -qm widen-docs
assert_eq full "$(sel_iso "$R")" "declaration: docs the base's globs reject run the full suite"
assert_file_contains "$R.err" "NOTES.txt is outside" \
  "declaration: the reason names the doc only the branch's globs accept"

R="$(seed_iso records-only "$END_MARK\n$CMD_LINE\nDocs only: docs/** *.md\n$AREAS_LINE\n")"
# No code path at all: the docs-only rule is the one that decides these, and it
# is out of play here because the branch edited its own declaration.
printf 'y\n' >> "$R/docs/g.md"
sed -i 's|^Docs only:.*|Docs only: docs/** *.md README.md|' "$R/AGENTS.md"
git -C "$R" commit -qam docs
assert_eq full "$(sel_iso "$R")" "records: a docs-only change beside an edited declaration runs the full suite"
assert_file_contains "$R.err" "every changed path is a doc or task record" \
  "records: the reason sends it to the docs-only rule"

R="$(seed_iso cmd-dir "$END_MARK\nAffected tests: npm --prefix apps/web test\n$AREAS_LINE\n")"
printf 'y\n' >> "$R/apps/web/i.py"
assert_eq affected "$(sel_iso "$R")" "declaration: a command naming a directory keeps the affected route"

R="$(seed_iso cmd-equals "$END_MARK\nAffected tests: npm test --prefix=apps/web\n$AREAS_LINE\n")"
printf 'y\n' >> "$R/apps/web/i.py"
assert_eq affected "$(sel_iso "$R")" "declaration: an = argument is split off and the directory argument keeps the route"

R="$(seed_iso cmd-cd "$END_MARK\nAffected tests: cd apps/web && bash affected.sh {base}\n$AREAS_LINE\n")"
printf 'exit 0\n' > "$R/apps/web/affected.sh"; printf 'y\n' >> "$R/apps/web/i.py"
git -C "$R" add -A && git -C "$R" commit -qm script
printf 'exit 1\n' > "$R/apps/web/affected.sh"; git -C "$R" commit -qam edit-script
assert_eq affected "$(sel_iso "$R")" "declaration: a script behind a cd is a documented limit, not a refusal"

R="$(seed_iso cmd-relative "$END_MARK\nAffected tests: bash ./apps/web/affected.sh {base}\n$AREAS_LINE\n")"
printf 'exit 0\n' > "$R/apps/web/affected.sh"; printf 'y\n' >> "$R/apps/web/i.py"
git -C "$R" add -A && git -C "$R" commit -qm script
printf 'exit 1\n' > "$R/apps/web/affected.sh"
git -C "$R" commit -qam edit-script
assert_eq full "$(sel_iso "$R")" "declaration: a changed script called with a relative path runs the full suite"
assert_file_contains "$R.err" "command names apps/web/affected.sh" \
  "declaration: the reason names the script behind the relative path"

R="$(seed_iso record-code "$END_MARK\n$CMD_LINE\n$AREAS_LINE\n")"
printf 'y\n' >> "$R/apps/web/i.py"; printf 'code\n' > "$R/tasks/worker.py"
assert_eq full "$(sel_iso "$R")" "records: code under tasks/ runs the full suite unless Docs only accepts it"
assert_file_contains "$R.err" "tasks/worker.py is outside" "records: the reason names the tasks/ path"

R="$(seed_iso record-declared "$END_MARK\n$CMD_LINE\nDocs only: docs/** tasks/**\n$AREAS_LINE\n")"
printf 'y\n' >> "$R/apps/web/i.py"; printf 'row\n' > "$R/tasks/h.md"
assert_eq affected "$(sel_iso "$R")" "records: tasks/** declared in Docs only accompanies the area"

LIB="$(fixture_repo)"
printf 'x\n' > "$LIB/f"; git -C "$LIB" add -A && git -C "$LIB" commit -q -m one
R="$(seed_iso submodule "$END_MARK\n$CMD_LINE\nDocs only: docs/**\n$AREAS_LINE\n")"
# The submodule is part of the base; only its pointer moves on the branch, and
# the project tells git to ignore it.
git -C "$R" checkout -q master
git -C "$R" -c protocol.file.allow=always submodule add -q "$LIB" shared/lib
git -C "$R" config -f .gitmodules submodule.shared/lib.ignore all
git -C "$R" add -A && git -C "$R" commit -q -m submodule
git -C "$R" checkout -q -b bump master
printf 'y\n' >> "$R/shared/lib/f"
git -C "$R/shared/lib" -c user.name=t -c user.email=t@t commit -qam two
git -C "$R" update-index --add --cacheinfo 160000,$(git -C "$R/shared/lib" rev-parse HEAD),shared/lib
printf 'y\n' >> "$R/apps/web/i.py"
git -C "$R" add apps && git -C "$R" commit -q -m bump
assert_eq full "$(sel_iso "$R")" "scope: a submodule pointer moved outside the areas counts even when .gitmodules ignores it"
assert_file_contains "$R.err" "shared/lib is outside" "scope: the reason names the submodule"


# A git failure inside the isolated check falls back to full with a reason, never
# a traceback: the route is read on every solo wrap-up.
BROKEN="$(fixture_repo)"
git -C "$BROKEN" checkout -q -B master
printf 'Full suite: bash run.sh\nAffected tests: bash affected.sh --run {base}\nIsolated areas: apps/web/**\n' > "$BROKEN/AGENTS.md"
mkdir -p "$BROKEN/apps/web" && printf 'w\n' > "$BROKEN/apps/web/index.py"
git -C "$BROKEN" add -A && git -C "$BROKEN" commit -q -m base
git -C "$BROKEN" checkout -q -b broken-index
printf 'w2\n' >> "$BROKEN/apps/web/index.py" && git -C "$BROKEN" commit -qam web
printf 'garbage' > "$BROKEN/.git/index"
assert_eq full "$(cd "$BROKEN" && JPLUGIN_BATCH_ID= "$PY" "$BATCH" mode wrap-up --base master 2>"$BROKEN.err")" \
  "isolated: an unwalkable diff keeps the full suite"
assert_file_contains "$BROKEN.err" "isolated areas not checked" "isolated: the unwalkable diff is named"
assert_file_not_matches "$BROKEN.err" "Traceback" "isolated: a git failure prints no traceback"

BUILD="$REPO/.agents/skills/build/SKILL.md"
WRAP="$REPO/.agents/skills/wrap-up-session/SKILL.md"
GUIDE="$REPO/.agents/skills/wrap-up-session/references/batch-close.md"
ACTIONS="$REPO/.agents/skills/wrap-up-session/references/closure-actions.md"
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
assert_file_contains "$WRAP" "Isolated areas:" "workflow: wrap-up names the isolated-areas declaration"
assert_file_contains "$ACTIONS" "Isolated areas:" "workflow: the declaration is documented beside the docs-only rule"
assert_file_contains "$WRAP" "a solo session" "workflow: a solo affected route is not the worker handover"
assert_file_contains "$WRAP" 'declared `Lint:` and `Typecheck:` commands' \
  "workflow: the affected route runs the declared lint and typecheck"
assert_file_contains "$WRAP" "selects no test file falls back to the full suite" \
  "workflow: an affected run that selects nothing falls back to the full suite"
for claim in "is ONE area" "no literal top-level directory" "falls back to the full suite" \
             "a path matching two area globs" "Only active text counts" \
             "Only the *active* text"; do
  assert_prose_contains "$ACTIONS" "$claim" "workflow: closure-actions.md states '$claim'"
done

finish
