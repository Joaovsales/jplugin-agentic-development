#!/bin/bash
# tests/test-routine-claim-lease.sh — a routine claim is a lease, not a sticky label.
#
# #413: `claim` was check-then-act, so two runs that both read "unclaimed" both
# claimed. #414: nothing ever removed the claim label, so a run that died, or
# whose pull request was closed unmerged, hid its issue from every routine for
# good. Both are pinned here against registry/lease.py: a claim is a lease
# comment naming its claimant, the earliest live lease holds, and a lapsed
# lease holds nothing.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

unset GITHUB_ACTIONS GITHUB_REPOSITORY GITHUB_SERVER_URL GITHUB_RUN_ID GH_HOST

py_module .agents/skills/task-registry/scripts SCRIPTS
CLI="$SCRIPTS/task-registry.py"
PY="$TEST_PYTHON"

ago() {  # ago <hours> -> an ISO-8601 UTC time that many hours before now
  "$PY" -c 'import sys; from datetime import datetime, timedelta, timezone
print((datetime.now(timezone.utc) - timedelta(hours=float(sys.argv[1]))).strftime("%Y-%m-%dT%H:%M:%SZ"))' "$1"
}

# A GitHub project with the gh mock first on PATH, the default vocabulary, and
# one open `bug` issue #42 carrying the labels given.
lease_project() {
  local d labels="" name
  d="$(fixture_dir)"
  mkdir -p "$d/tasks" "$d/docs" "$d/bin" "$d/ghdata"
  fixture_copy task-registry/todo-placeholder.md "$d/tasks/todo.md"
  fixture_copy task-registry/gh "$d/bin/gh"
  chmod +x "$d/bin/gh"
  fixture_copy task-registry/next-number "$d/ghdata/next-number"
  { printf '# Task tracking\n\n```ini\n'; cat "$REPO/tests/fixtures/task-registry/task-tracking.ini"; printf '```\n'; } \
    > "$d/docs/task-tracking.md"
  printf '[' > "$d/ghdata/labels.json"
  local first=1
  for name in needs-investigation bug enhancement design-decision simplify tech-debt documentation now next in-progress; do
    [ "$first" -eq 1 ] || printf ',' >> "$d/ghdata/labels.json"; first=0
    printf '{"name":"%s"}' "$name" >> "$d/ghdata/labels.json"
  done
  printf ']\n' >> "$d/ghdata/labels.json"
  for name in bug "$@"; do labels="$labels${labels:+,}{\"name\":\"$name\"}"; done
  printf '[{"number":42,"title":"Crash","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","labels":[%s],"assignees":[],"body":""}]\n' \
    "$labels" > "$d/ghdata/issues.json"
  printf '%s' "$d"
}

# lease_comment <claimant> <hours ago> [author_association] [id] -> one lease
# comment, as GitHub lists it
lease_comment() {
  printf '{"id":%s,"body":"<!-- task-registry:lease claimant=%s -->\\nClaimed.","user":{"login":"x"},"author_association":"%s","created_at":"%s"}' \
    "${4:-1}" "$1" "${3:-OWNER}" "$(ago "$2")"
}

gh_env() {  # gh_env <dir> <command...>
  local d="$1"; shift
  ( cd "$d" && PATH="$d/bin:$PATH" GH_MOCK_DIR="$d/ghdata" GH_MOCK_LOG="$d/gh.log" "$@" 2>&1 )
}
claim() { local d="$1"; shift; gh_env "$d" "$PY" "$CLI" claim 42 --repo "$d" --routine fix --apply --approve "$@"; }
select_fix() { gh_env "$1" "$PY" "$CLI" select --repo "$1" --routine fix; }
lease_count() { "$PY" -c 'import json, sys
print(sum("task-registry:lease" in c["body"] for c in json.load(open(sys.argv[1]))))' "$1/ghdata/comments-42.json"; }

# -- #413: two runs, one issue ------------------------------------------------
F="$(lease_project)"
first="$(claim "$F" --claimant run-a)"; first_code=$?
assert_eq "0" "$first_code" "#413: the first run's claim succeeds"
assert_contains "$first" "lease taken by run-a" "#413: the claim reports the lease it took"
assert_contains "$first" "wrote in-progress to 42" "#413: the claim label still goes on for people to read"
assert_eq "1" "$(lease_count "$F")" "#413: the claim is recorded as one lease comment"

# The mock does not round-trip a label write into the issue list, so the label
# the first claim wrote is set here, the way the second run would read it.
F_LABELED_ISSUES="$(sed 's/{"name":"bug"}/{"name":"bug"},{"name":"in-progress"}/' "$F/ghdata/issues.json")"
printf '%s\n' "$F_LABELED_ISSUES" > "$F/ghdata/issues.json"

second="$(claim "$F" --claimant run-b)"; second_code=$?
assert_eq "1" "$second_code" "#413: a second run claiming an issue another run holds exits non-zero"
assert_contains "$second" "run-a has held it since" "#413: the refusal names the holder"
assert_eq "1" "$(lease_count "$F")" "#413: the refused run records no lease"

again="$(claim "$F" --claimant run-a)"; again_code=$?
assert_eq "0" "$again_code" "#413: re-claiming by the same run stays idempotent"
assert_contains "$again" "lease already held by run-a" "#413: the idempotent retry says it already holds the lease"
assert_eq "1" "$(lease_count "$F")" "#413: an idempotent retry records no second lease"

# Without --claimant, one checkout claims as one host-and-checkout name, so a
# retry from the same run is idempotent with no flag to remember.
F_DEFAULT="$(lease_project)"
claim "$F_DEFAULT" >/dev/null
default_again="$(claim "$F_DEFAULT")"; default_again_code=$?
assert_eq "0" "$default_again_code" "#413: a default-claimant retry from the same checkout is idempotent"
assert_contains "$default_again" "lease already held by host-" "#413: the default claimant names the host, hashed"

# The race itself: both runs found the issue free, and the other run's lease
# landed first. The run that loses learns it from its own read-back.
F_RACE="$(lease_project)"
printf '[%s]\n' "$(lease_comment run-b 0.001 MEMBER 900)" > "$F_RACE/ghdata/comments-42-race.json"
raced="$(claim "$F_RACE" --claimant run-a)"; raced_code=$?
assert_eq "1" "$raced_code" "#413: a run that loses the race exits non-zero"
assert_contains "$raced" "lost the claim on 42 to run-b" "#413: the loser names the winner"
assert_not_contains "$(cat "$F_RACE/gh.log")" 'issues/42/labels --input -' \
  "#413: the run that lost writes no claim label"

# A stranger's marker holds nothing: anyone can comment on a public issue.
F_STRANGER="$(lease_project)"
printf '[%s]\n' "$(lease_comment run-z 1 NONE)" > "$F_STRANGER/ghdata/comments-42.json"
stranger="$(claim "$F_STRANGER" --claimant run-a)"; stranger_code=$?
assert_eq "0" "$stranger_code" "#413: a lease comment by an account with no standing on the repository is ignored"

# A lease stamped a little ahead of this machine's clock is skew, and it holds.
F_SKEW="$(lease_project)"
printf '[%s]\n' "$(lease_comment run-a -0.01)" > "$F_SKEW/ghdata/comments-42.json"
skew="$(claim "$F_SKEW" --claimant run-b)"; skew_code=$?
assert_eq "1" "$skew_code" "#413: a lease stamped ahead of the local clock still holds"

# A dry run takes no lease.
F_DRY="$(lease_project)"
dry="$(gh_env "$F_DRY" "$PY" "$CLI" claim 42 --repo "$F_DRY" --routine fix --claimant run-a)"; dry_code=$?
assert_eq "1" "$dry_code" "#413: a dry-run claim still needs --apply"
assert_not_contains "$(cat "$F_DRY/gh.log")" "--method POST" "#413: a dry run posts no lease"

bad="$(claim "$F_DRY" --claimant 'has space')"; bad_code=$?
assert_eq "2" "$bad_code" "#413: a malformed --claimant is a usage error"

# -- #414: a claim that lapsed holds nothing ----------------------------------
# The #437/#453 case: claimed, its routine PR closed unmerged, label left on.
# Its lease comment is older than the lease window, so the read (`since`)
# does not return it, and the claim counts from when the label went on.
F_STALE="$(lease_project in-progress)"
printf '[%s]\n' "$(lease_comment run-old 30)" > "$F_STALE/ghdata/comments-42.json"
cat > "$F_STALE/ghdata/timeline-42.json" <<EOF
[{"event":"labeled","label":{"name":"in-progress"},"created_at":"$(ago 30)"},
 {"event":"cross-referenced","source":{"type":"issue","issue":{"number":43,"state":"closed","body":"Fixes #42",
  "repository_url":"https://api.github.com/repos/fixture-owner/fixture-repo","pull_request":{"merged_at":null}}}}]
EOF
stale_select="$(select_fix "$F_STALE")"; stale_select_code=$?
assert_eq "0" "$stale_select_code" "#414: select exits 0 with a lapsed claim in the pool"
assert_contains "$stale_select" "candidate:     42 —" "#414: an issue whose claim lapsed is a candidate again"
assert_contains "$stale_select" "reclaimable:   #42" "#414: select names the lapsed claim"
takeover="$(claim "$F_STALE" --claimant run-new)"; takeover_code=$?
assert_eq "0" "$takeover_code" "#414: claiming an issue whose claim lapsed takes it over"
assert_contains "$takeover" "over unrecorded's claim that lapsed" "#414: the takeover names the lapsed claim"

# A direct claim never takes over an issue whose pull request is open.
F_OPEN_PR="$(lease_project in-progress)"
printf '[{"event":"labeled","label":{"name":"in-progress"},"created_at":"%s"},{"event":"cross-referenced","source":{"type":"issue","issue":{"number":43,"state":"open","body":"Fixes #42","repository_url":"https://api.github.com/repos/fixture-owner/fixture-repo","pull_request":{"merged_at":null}}}}]\n' \
  "$(ago 30)" > "$F_OPEN_PR/ghdata/timeline-42.json"
open_pr="$(claim "$F_OPEN_PR" --claimant run-new)"; open_pr_code=$?
assert_eq "1" "$open_pr_code" "#414: a lapsed claim is not taken over while a pull request is open"
assert_contains "$open_pr" "a pull request for it is open" "#414: the refusal names the open pull request"
assert_not_contains "$(cat "$F_OPEN_PR/gh.log")" "--method POST" "#414: the refused takeover writes nothing"
assert_contains "$takeover" "already carries in-progress" "#414: the takeover keeps the label it found"

F_LIVE="$(lease_project in-progress)"
printf '[%s]\n' "$(lease_comment run-a 1)" > "$F_LIVE/ghdata/comments-42.json"
live_select="$(select_fix "$F_LIVE")"
assert_contains "$live_select" "candidate:     none" "#414: an issue under a live lease stays out of the pool"
assert_not_contains "$live_select" "reclaimable:" "#414: a live claim is not reported as reclaimable"

# An unrecorded claim — the label, no lease comment — starts when the label went on.
F_OLD_LABEL="$(lease_project in-progress)"
printf '[{"event":"labeled","label":{"name":"in-progress"},"created_at":"%s"}]\n' "$(ago 30)" \
  > "$F_OLD_LABEL/ghdata/timeline-42.json"
assert_contains "$(select_fix "$F_OLD_LABEL")" "candidate:     42 —" \
  "#414: an unrecorded claim applied 30 hours ago has lapsed"
F_NEW_LABEL="$(lease_project in-progress)"
printf '[{"event":"labeled","label":{"name":"in-progress"},"created_at":"%s"}]\n' "$(ago 1)" \
  > "$F_NEW_LABEL/ghdata/timeline-42.json"
assert_contains "$(select_fix "$F_NEW_LABEL")" "candidate:     none" \
  "#414: an unrecorded claim applied an hour ago still holds"
new_label_claim="$(claim "$F_NEW_LABEL" --claimant run-a)"; new_label_code=$?
assert_eq "1" "$new_label_code" "#414: claim refuses an issue under a live unrecorded claim"
assert_contains "$new_label_claim" "unrecorded has held it since" "#414: the refusal says the holder is unrecorded"

# An unreadable lease is not a free issue.
F_UNREADABLE="$(lease_project in-progress)"
unreadable="$(GH_MOCK_FAIL_COMMENT_READS=1 select_fix "$F_UNREADABLE")"; unreadable_code=$?
assert_eq "1" "$unreadable_code" "#414: select refuses when a claim lease cannot be read"
assert_contains "$unreadable" "could not read a claim lease" "#414: the refusal says why"

finish
