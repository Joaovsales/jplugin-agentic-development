#!/bin/bash
# tests/test-routine-selectors.sh — routine selection reads the PROJECT's vocabulary.
#
# specs/category-routines.md AC12 plus its Concurrency section. Hardcoding six
# English label names in a skill would reproduce, at six times the surface, the
# halt that opened the spec: a scheduled run found zero eligible issues because
# `auto-mode-allowed` had never been created, and it exited 0 while doing it.
#
# So three things are pinned here:
#   1. the selector map, precedence chain and claim label come from configuration
#   2. the SHIPPED DEFAULT covers every label in the precedence chain — otherwise
#      `tech-debt` and `documentation` resolve to nothing out of the box and
#      `fix`/`improve` under-select silently, which is the same halt arriving as
#      a quiet miss instead of a loud one
#   3. a configured label absent upstream exits NON-ZERO NAMING IT. "Nothing
#      matched" and "the vocabulary is wrong" must not share an exit code.
#
# The check covers the three ACTIVE routines. `build` is deferred behind #97/#98
# and must not be able to fail this gate for a capability nobody ships yet.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

# The suite sets Actions context explicitly in attribution cases. Do not let a
# parent Actions runner turn unrelated retry cases into live attribution cases.
unset GITHUB_ACTIONS GITHUB_REPOSITORY GITHUB_SERVER_URL GITHUB_RUN_ID GH_HOST

py_module .agents/skills/task-registry/scripts SCRIPTS
CLI="$SCRIPTS/task-registry.py"
PY="$TEST_PYTHON"

# A project with the gh mock first on its PATH and an empty issue list.
gh_project() {
  local d
  d="$(fixture_dir)"
  mkdir -p "$d/tasks" "$d/docs" "$d/bin" "$d/ghdata"
  fixture_copy task-registry/todo-placeholder.md "$d/tasks/todo.md"
  fixture_copy task-registry/gh "$d/bin/gh"
  chmod +x "$d/bin/gh"
  fixture_copy task-registry/issues-empty.json "$d/ghdata/issues.json"
  fixture_copy task-registry/next-number "$d/ghdata/next-number"
  printf '%s' "$d"
}

# seed_lease <dir> <claimant> [issue] — the live lease an earlier claim by
# <claimant> left on the issue (registry/lease.py): one comment by the
# repository's owner, five minutes old.
seed_lease() {
  "$PY" - "$1/ghdata/comments-${3:-42}.json" "$2" <<'PY'
import json, pathlib, sys
from datetime import datetime, timedelta, timezone

path = pathlib.Path(sys.argv[1])
comments = json.loads(path.read_text(encoding="utf-8")) if path.exists() else []
at = (datetime.now(timezone.utc) - timedelta(minutes=5)).strftime("%Y-%m-%dT%H:%M:%SZ")
comments.append({"id": len(comments) + 1, "user": {"login": "fixture-user"}, "author_association": "OWNER", "created_at": at,
                 "body": f"<!-- task-registry:lease claimant={sys.argv[2]} -->\nClaimed."})
path.write_text(json.dumps(comments), encoding="utf-8")
PY
}

# attribution_count <dir> — the Actions run-attribution comments on #42, which
# sit beside the claim's lease comment.
attribution_count() {
  "$PY" -c 'import json, sys
print(sum("task-registry:claim run=" in c["body"] for c in json.load(open(sys.argv[1]))))' "$1/ghdata/comments-42.json"
}

# The log shape of a posted run-attribution comment; a lease comment differs.
ATTRIBUTION_POST='"body": "<!-- task-registry:claim run='

# Labels the fixture repository actually has upstream.
write_labels() {
  local d="$1"; shift
  local first=1
  { printf '['
    local name
    for name in needs-investigation "$@"; do
      [ "$first" -eq 1 ] || printf ','
      first=0
      printf '{"name":"%s"}' "$name"
    done
    printf ']\n'
  } > "$d/ghdata/labels.json"
}

# The shared github config body, fenced here around the case's stanzas.
write_config() {
  local conf="$1/docs/task-tracking.md"
  fixture_copy task-registry/task-tracking.ini "$conf.ini"
  { printf '# Task tracking\n\n```ini\n'; cat "$conf.ini"; cat; printf '```\n'; } > "$conf"
  rm "$conf.ini"
}

set_claim_status_mirror() {
  local d="$1" value="$2"
  "$PY" - "$d/docs/task-tracking.md" "$value" <<'PY'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
value = sys.argv[2]
text = path.read_text(encoding="utf-8")
match = re.search(r"(```ini\n)(.*?)(```)", text, re.DOTALL)
if not match:
    raise SystemExit("fixture config has no fenced INI block")
ini = match.group(2)
if re.search(r"(?m)^\[routines\]\s*$", ini):
    ini = re.sub(r"(?m)^mirror_claim_status\s*=.*\n", "", ini)
    ini = re.sub(r"(?m)^\[routines\]\s*$", "[routines]\nmirror_claim_status = " + value, ini)
else:
    ini += "\n[routines]\nmirror_claim_status = " + value + "\n"
path.write_text(text[:match.start(2)] + ini + text[match.end(2):], encoding="utf-8")
PY
}

set_claim_label() {
  local d="$1" value="$2"
  "$PY" - "$d/docs/task-tracking.md" "$value" <<'PY'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
value = sys.argv[2]
text = path.read_text(encoding="utf-8")
match = re.search(r"(```ini\n)(.*?)(```)", text, re.DOTALL)
if not match:
    raise SystemExit("fixture config has no fenced INI block")
ini = match.group(2)
if re.search(r"(?m)^\[routines\]\s*$", ini):
    if re.search(r"(?m)^claim_label\s*=.*$", ini):
        ini = re.sub(r"(?m)^claim_label\s*=.*$", "claim_label = " + value, ini)
    else:
        ini = re.sub(r"(?m)^\[routines\]\s*$", "[routines]\nclaim_label = " + value, ini)
else:
    ini += "\n[routines]\nclaim_label = " + value + "\n"
path.write_text(text[:match.start(2)] + ini + text[match.end(2):], encoding="utf-8")
PY
}

set_done_status_label_mapping() {
  local d="$1"
  "$PY" - "$d/docs/task-tracking.md" <<'PY'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
match = re.search(r"(```ini\n)(.*?)(```)", text, re.DOTALL)
if not match:
    raise SystemExit("fixture config has no fenced INI block")
ini = match.group(2)
ini += "\n[status]\ndone = label:finished-locally\n"
path.write_text(text[:match.start(2)] + ini + text[match.end(2):], encoding="utf-8")
PY
}

run_selectors() {
  local d="$1"; shift
  ( cd "$d" && PATH="$d/bin:$PATH" GH_MOCK_DIR="$d/ghdata" GH_MOCK_LOG="$d/gh.log" \
      "$PY" "$CLI" selectors --repo "$d" "$@" 2>&1 )
}

# ============================================================================
# 1. The shipped default covers the whole precedence chain
# ============================================================================
defaults="$("$PY" - <<'PY'
from registry.config import (
    Config,
    DEFAULT_KIND_LABELS,
    DEFAULT_KIND_PRECEDENCE,
    DEFAULT_SELECTORS,
)

config = Config(root=".")
selected = sorted({label for labels in DEFAULT_SELECTORS.values() for label in labels})
print("chain:", ",".join(DEFAULT_KIND_PRECEDENCE))
print("selector-union:", ",".join(selected))
print("domains-equal:", sorted(DEFAULT_KIND_PRECEDENCE) == selected)
print("routines:", ",".join(sorted(DEFAULT_SELECTORS)))
print("claim:", config.claim_label)
print("mirror-claim-status:", config.mirror_claim_status)
print("escalation:", config.escalation_label)
print("kinds-mapping-to-task:", ",".join(sorted(
    label for label, kind in DEFAULT_KIND_LABELS.items() if kind == "task")) or "none")
PY
)"

# AC12's substance: every label the chain ranks is one some routine selects. The
# ROUTINE vocabulary is what must cover the chain -- selection reads
# DEFAULT_SELECTORS and kind_precedence and never touches [labels.kind].
assert_contains "$defaults" "domains-equal: True" \
  "AC12: the chain's domain and the selector union are the same set"
assert_contains "$defaults" "chain: bug,design-decision,simplify,tech-debt,enhancement,documentation" \
  "AC12: the shipped precedence order is the one the contract states"
assert_contains "$defaults" "selector-union: bug,design-decision,documentation,enhancement,simplify,tech-debt" \
  "AC12: the shipped default selectors cover every label in the precedence chain"
assert_contains "$defaults" "routines: fix,improve,plan,simplify" \
  "AC12: only the four ACTIVE consumer routines ship a selector -- build is deferred"
assert_not_contains "$defaults" "routines: build" \
  "AC12: build ships no selector, so it cannot fail this gate"
assert_contains "$defaults" "claim: in-progress" \
  "Concurrency: the claim label defaults to in-progress"
assert_contains "$defaults" "mirror-claim-status: False" \
  "claim status mirroring is opt-in by default"
assert_contains "$defaults" "escalation: needs-investigation" \
  "AC11: the investigation hold ships with a nonblank default label"

# REGRESSION GUARD. [labels.kind] is bidirectional: the GitHub provider reverse-
# looks-up kind -> first matching label to decide what to stamp on a published
# issue. `task` is upsert's DEFAULT kind, so any default label mapping to `task`
# is stamped on every ordinary published task. Adding `tech-debt: task` here to
# make the chain "resolve" therefore labelled every task with the `fix` routine's
# own selector -- the registry feeding issues to a routine by writing them.
assert_contains "$defaults" "kinds-mapping-to-task: none" \
  "AC12: no default kind label maps to task, so publishing stamps no routine selector"

# ============================================================================
# 2. select_routine — precedence, claim skip, unclassified
# ============================================================================
picks="$("$PY" - <<'PY'
from registry.config import Config
from registry.routines import select_routine

config = Config(root=".")
cases = {
    "bug-only": ("bug",),
    "two-kinds": ("documentation", "tech-debt"),
    "bug-beats-decision": ("design-decision", "bug"),
    "debt-beats-enhancement": ("enhancement", "tech-debt"),
    "simplify-beats-debt": ("tech-debt", "simplify"),
    "decision-beats-simplify": ("simplify", "design-decision"),
    "documentation": ("documentation",),
    "priority-only": ("now", "next"),
    "no-kind": ("area/render",),
    "claimed": ("bug", "in-progress"),
    "claimed-case": ("bug", "In-Progress"),
    "escalated": ("bug", "needs-investigation"),
    "empty": (),
}
for name, labels in cases.items():
    print(f"{name}={select_routine(labels, config)}")
PY
)"

assert_contains "$picks" "bug-only=fix" "Selector: bug -> fix"
assert_contains "$picks" "documentation=improve" "Selector: documentation -> improve"
assert_contains "$picks" "two-kinds=fix" \
  "Precedence: tech-debt outranks documentation on a two-kind issue"
assert_contains "$picks" "bug-beats-decision=fix" \
  "Precedence: bug outranks design-decision"
# specs/make-it-simpler.md AC18 (D17): an adopted architect task keeps its
# tech-debt label, and precedence hands it to simplify, not fix; a significant
# candidate filed as a decision belongs to plan.
assert_contains "$picks" "simplify-beats-debt=simplify" \
  "Precedence: simplify outranks tech-debt"
assert_contains "$picks" "decision-beats-simplify=plan" \
  "Precedence: design-decision outranks simplify"
assert_contains "$picks" "debt-beats-enhancement=fix" \
  "AC12: tech-debt selects and outranks enhancement -- with no [labels.kind] entry"
assert_contains "$picks" "priority-only=None" \
  "Priority axis never selects a routine — now/next alone yield nothing"
assert_contains "$picks" "no-kind=None" \
  "An unclassified issue is not selected by any routine"
assert_contains "$picks" "empty=None" "An unlabelled issue is not selected"
assert_contains "$picks" "claimed=None" \
  "Concurrency: an issue already carrying the claim label is skipped as in-flight"
assert_contains "$picks" "claimed-case=None" \
  "Concurrency: claim-label identity follows provider case-insensitive semantics"
assert_contains "$picks" "escalated=None" \
  "AC3: an escalation label excludes an issue without relying on a claim label"

# ============================================================================
# 3. Configuration overrides the shipped vocabulary
# ============================================================================
custom="$("$PY" - <<'PY'
import os, pathlib, tempfile
from registry.config import load_config
from registry.routines import select_routine

root = tempfile.mkdtemp()
pathlib.Path(root, "docs").mkdir()
pathlib.Path(root, "docs/task-tracking.md").write_text(
    "# T\n\n```ini\n"
    "[tracker]\nprovider = github\n"
    "[labels.kind]\ndefeito = bug\nmelhoria = feature\n"
    "[routines]\nclaim_label = em-curso\nkind_precedence = defeito, melhoria\n"
    "[routines.selectors]\nfix = defeito\nimprove = melhoria\n"
    "```\n",
    encoding="utf-8",
)
config = load_config(root)
print("claim:", config.claim_label)
print("chain:", ",".join(config.kind_precedence))
print("pick:", select_routine(("melhoria", "defeito"), config))
print("claimed:", select_routine(("defeito", "em-curso"), config))
print("stale-default:", select_routine(("bug",), config))
PY
)"

assert_contains "$custom" "claim: em-curso" "AC12: the claim label is configurable"
assert_contains "$custom" "chain: defeito,melhoria" "AC12: the precedence order is configurable"
assert_contains "$custom" "pick: fix" "AC12: a configured vocabulary selects routines"
assert_contains "$custom" "claimed: None" "AC12: the configured claim label is honoured"
assert_contains "$custom" "stale-default: None" \
  "AC12: a project's chain replaces the shipped one rather than layering under it"

# ============================================================================
# 4. A configured selector label absent upstream fails LOUDLY
# ============================================================================
F_OK="$(gh_project)"
write_config "$F_OK" <<'EOF'
EOF
write_labels "$F_OK" bug enhancement design-decision simplify tech-debt documentation now next in-progress
ok_out="$(run_selectors "$F_OK")"; ok_code=$?
assert_eq "0" "$ok_code" "AC12: a repository carrying every routine label exits 0"
assert_contains "$ok_out" "design-decision" "AC12: the report names plan's selector"
assert_contains "$ok_out" "in-progress" "AC12: the report names the claim label"

F_MISSING="$(gh_project)"
write_config "$F_MISSING" <<'EOF'
EOF
write_labels "$F_MISSING" bug enhancement design-decision now next
miss_out="$(run_selectors "$F_MISSING")"; miss_code=$?
assert_eq "1" "$miss_code" \
  "AC12: a selector label absent upstream exits NON-ZERO (not a silent under-select)"
miss_verdict="$(printf '%s\n' "$miss_out" | grep '^upstream check: FAILED')"
assert_contains "$miss_verdict" "tech-debt" "AC12: the failure names the missing label tech-debt"
assert_contains "$miss_verdict" "documentation" "AC12: the failure names the missing label documentation"
assert_contains "$miss_verdict" "in-progress" \
  "AC12: the failure names the missing CLAIM label -- the same-routine overlap guard"
assert_not_contains "$miss_verdict" "design-decision" \
  "AC12: the verdict names only the absent labels, not every configured one"
assert_contains "$miss_out" "create them in the tracker" \
  "AC12: the failure names the first remedy -- create the missing labels upstream"
assert_contains "$miss_out" "[routines.selectors]" \
  "AC12: the failure names the second remedy -- the configuration that declares them"

# The claim label alone, with every selector present. It is the only guard against
# two runs of one routine picking the same issue, and `select_routine` excludes on
# its PRESENCE -- so a claim label the tracker never created is written, silently
# dropped, and read back as a clean backlog.
F_NOCLAIM="$(gh_project)"
write_config "$F_NOCLAIM" <<'EOF'
EOF
write_labels "$F_NOCLAIM" bug enhancement design-decision simplify tech-debt documentation now next
noclaim_out="$(run_selectors "$F_NOCLAIM")"; noclaim_code=$?
assert_eq "1" "$noclaim_code" \
  "AC12: a claim label absent upstream exits NON-ZERO even when every selector exists"
assert_contains "$noclaim_out" "in-progress" "AC12: the refusal names the absent claim label"

# A project that configures a label its tracker has never had gets the same loud
# failure — this is the exact halt in the spec's problem table.
F_TYPO="$(gh_project)"
write_config "$F_TYPO" <<'EOF'
[labels.kind]
techdebt = task
[routines]
kind_precedence = bug, techdebt
[routines.selectors]
fix = bug, techdebt
EOF
write_labels "$F_TYPO" bug tech-debt
typo_out="$(run_selectors "$F_TYPO")"; typo_code=$?
assert_eq "1" "$typo_code" "AC12: a mistyped configured label exits non-zero"
assert_contains "$typo_out" "techdebt" "AC12: the failure names the mistyped label"

# ============================================================================
# 5. Configuration that cannot describe a total selection is refused
# ============================================================================
F_SPLIT="$(gh_project)"
write_config "$F_SPLIT" <<'EOF'
[routines]
kind_precedence = bug, enhancement
[routines.selectors]
fix = bug
improve = enhancement, documentation
EOF
write_labels "$F_SPLIT" bug enhancement documentation
split_out="$(run_selectors "$F_SPLIT")"; split_code=$?
assert_eq "1" "$split_code" \
  "AC12: a chain whose domain differs from the selector union is refused"
assert_contains "$split_out" "documentation" \
  "AC12: the refusal names the label that no precedence rank can order"

# Two routines claiming one label makes selection non-deterministic.
F_DUP="$(gh_project)"
write_config "$F_DUP" <<'EOF'
[routines]
kind_precedence = bug
[routines.selectors]
fix = bug
improve = bug
EOF
write_labels "$F_DUP" bug
dup_out="$(run_selectors "$F_DUP")"; dup_code=$?
assert_eq "1" "$dup_code" "AC12: two routines claiming one label is refused"
assert_contains "$dup_out" "bug" "AC12: the refusal names the contested label"

# ============================================================================
# 6. `select` — the seam the contract's step 1 actually names
# ============================================================================
# Without this, select_routine has no caller outside its own tests: the contract
# tells every routine to "read the issue through /task-registry", and the rule
# would be re-implemented per host, in whatever language, drifting from the
# in-tree copy with no failing test anywhere to notice.

F_SEL="$(gh_project)"
write_config "$F_SEL" <<'EOF'
EOF
write_labels "$F_SEL" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cat > "$F_SEL/ghdata/issues.json" <<'EOF'
[
 {"number":10,"title":"Crash on load","state":"open","html_url":"https://github.com/o/r/issues/10",
  "labels":[{"name":"bug"},{"name":"next"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":11,"title":"Urgent crash","state":"open","html_url":"https://github.com/o/r/issues/11",
  "labels":[{"name":"bug"},{"name":"now"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":12,"title":"Already claimed","state":"open","html_url":"https://github.com/o/r/issues/12",
  "labels":[{"name":"bug"},{"name":"now"},{"name":"in-progress"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":13,"title":"Has an open routine PR","state":"open","html_url":"https://github.com/o/r/issues/13",
  "labels":[{"name":"bug"},{"name":"now"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":14,"title":"Decide the thing","state":"open","html_url":"https://github.com/o/r/issues/14",
  "labels":[{"name":"design-decision"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":15,"title":"Untriaged","state":"open","html_url":"https://github.com/o/r/issues/15",
  "labels":[{"name":"area/render"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}
]
EOF

# #13's open routine PR is a REST timeline fact: a `cross-referenced` event whose
# source is a pull request that is still open.
cat > "$F_SEL/ghdata/timeline-13.json" <<'EOF'
[{"event":"cross-referenced","source":{"type":"issue","issue":{"number":130,"state":"open","body":"Fixes #13",
  "repository_url":"https://api.github.com/repos/fixture-owner/fixture-repo","pull_request":{"merged_at":null}}}}]
EOF

# #12's claim is a live lease, which is what keeps a claimed issue in flight.
seed_lease "$F_SEL" run-other 12

run_select() {
  local d="$1"; shift
  ( cd "$d" && PATH="$d/bin:$PATH" GH_MOCK_DIR="$d/ghdata" GH_MOCK_LOG="$d/gh.log" \
      "$PY" "$CLI" select --repo "$d" "$@" 2>&1 )
}

fix_out="$(run_select "$F_SEL" --routine fix)"; fix_code=$?
assert_eq "0" "$fix_code" "select: a routine with a candidate exits 0"
assert_contains "$fix_out" "candidate:     11 —" \
  "select: priority orders WITHIN the pool — now (#11) beats next (#10)"
assert_not_contains "$fix_out" "Already claimed" \
  "select: an issue carrying the claim label is skipped as in-flight"
assert_not_contains "$fix_out" "Has an open routine PR" \
  "select: an issue with an open linked routine PR is skipped"
assert_contains "$fix_out" "remaining:     1 other candidate(s)" \
  "select: the pool size pins BOTH exclusions -- 4 fix issues in, 2 candidates out"
assert_contains "$fix_out" "bug" "select: the matched label is reported"

plan_out="$(run_select "$F_SEL" --routine plan)"
assert_contains "$plan_out" "candidate:     14 —" "select: plan selects the design-decision issue"

# An unclassified issue belongs to nobody, and the gap must stay visible.
assert_contains "$fix_out" "unclassified" \
  "select: the count of issues with no kind label is reported"

# Nothing to do is a success, and it is silent.
F_EMPTY="$(gh_project)"
write_config "$F_EMPTY" <<'EOF'
EOF
write_labels "$F_EMPTY" bug enhancement design-decision simplify tech-debt documentation in-progress
fixture_copy task-registry/issues-empty.json "$F_EMPTY/ghdata/issues.json"
empty_out="$(run_select "$F_EMPTY" --routine fix)"; empty_code=$?
assert_eq "0" "$empty_code" \
  "select: no candidate exits 0 — a routine with nothing to do is not a failure"
assert_contains "$empty_out" "none — fix has nothing to claim" \
  "select: an empty pool says so in words rather than printing nothing"
assert_eq "2" "$(grep -c 'issues?state=all' "$F_EMPTY/gh.log")" \
  "select: an empty GitHub pool is listed once more before it is reported empty"

# The listing can lag an issue filed seconds earlier (#561): the re-read finds it.
F_LAG="$(gh_project)"
write_config "$F_LAG" <<'EOF'
EOF
write_labels "$F_LAG" bug enhancement design-decision simplify tech-debt documentation in-progress
cat > "$F_LAG/ghdata/issues-after-read.json" <<'EOF'
[{"number":7,"title":"Just filed","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/7",
  "labels":[{"name":"bug"}],"assignees":[],"created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}]
EOF
lag_out="$(run_select "$F_LAG" --routine fix)"; lag_code=$?
assert_eq "0" "$lag_code" "select: a lagging listing still exits 0"
assert_contains "$lag_out" "candidate:     7 — Just filed" \
  "select: the re-read finds an issue the first listing had not caught up with"
assert_eq "1" "$(grep -c 'candidate:' <<< "$lag_out")" "select: the re-read replaces the first report, not appends to it"

# A routine nobody can branch for is a configuration error. `format_routine_branch`
# refuses it at spine step 3 -- after the claim label is written -- so the refusal
# has to happen at load time instead.
F_UNKNOWN="$(gh_project)"
write_config "$F_UNKNOWN" <<'EOF'
[routines]
kind_precedence = bug, perf
[routines.selectors]
fix = bug
refactor = perf
EOF
write_labels "$F_UNKNOWN" bug perf in-progress
unknown_out="$(run_selectors "$F_UNKNOWN")"; unknown_code=$?
assert_eq "1" "$unknown_code" "AC12: a routine outside the contract is refused at load"
assert_contains "$unknown_out" "refactor" "AC12: the refusal names the invented routine"

# The lane catalogue is the single source (specs/lane-catalogue.md); the contract
# document's routine table is a mirror pinned by test-routines-contract.sh, and
# routine_branch's CONTRACT_ROUTINES another, pinned in test-routine-branch.sh.
# Config's CONTRACT_ROUTINES is the catalogue's `routines` view, so the pin here
# is that each consumer routine is a lane file that says so.
contract_doc="$REPO/.agents/skills/wrap-up-session/references/routines.md"
for routine in plan fix improve simplify build; do
  assert_file_contains "$contract_doc" "$routine" \
    "AC8: the contract document defines the '$routine' routine"
  assert_file_contains "$REPO/.agents/skills/task-registry/lanes/$routine.md" \
    "routine: consumer" "AC12: lane file '$routine.md' declares a consumer routine"
done

# ============================================================================
# 5a. Producers — specs/sweep-routines.md AC2
# ============================================================================
# `janitor` and `architect` FILE issues; they never select one. They are contract
# members (so their branches format and parse) but not selectors: `select` and
# `claim` refuse them with a distinct message, and a [routines.selectors] key
# naming one is refused at load like any routine outside the contract.
producers="$("$PY" - <<'PY'
from registry.config import CONTRACT_ROUTINES, PRODUCER_ROUTINES, DEFAULT_SELECTORS
print("producers:", ",".join(PRODUCER_ROUTINES))
print("in-contract:", all(name in CONTRACT_ROUTINES for name in PRODUCER_ROUTINES))
print("selectable:", ",".join(sorted(set(PRODUCER_ROUTINES) & set(DEFAULT_SELECTORS))) or "none")
PY
)"
assert_contains "$producers" "producers: architect,janitor,workflow" \
  "AC2: config.PRODUCER_ROUTINES names all three producers"
assert_contains "$producers" "in-contract: True" \
  "AC2: every producer is also a contract routine"
assert_contains "$producers" "selectable: none" \
  "AC2: no producer ships a selector"

F_PRODUCER="$(gh_project)"
write_config "$F_PRODUCER" <<'EOF'
[routines.selectors]
fix = bug
janitor = tech-debt
EOF
write_labels "$F_PRODUCER" bug tech-debt in-progress
producer_out="$(run_selectors "$F_PRODUCER")"; producer_code=$?
assert_eq "1" "$producer_code" "AC2: a selector naming a producer is refused at load"
assert_contains "$producer_out" "janitor" "AC2: the refusal names the producer"
assert_contains "$producer_out" "producer" "AC2: the refusal says WHY — it is a producer"

# ============================================================================
# 5b. The three-state seams, and the diagnostic that must survive a broken config
# ============================================================================

# A provider that cannot enumerate its vocabulary is "not checked", never "nothing
# missing" -- and NOT RUN is the branch every local-provider project takes.
F_LOCAL="$(gh_project)"
fixture_copy task-registry/task-tracking-local.md "$F_LOCAL/docs/task-tracking.md"
local_out="$(run_selectors "$F_LOCAL")"; local_code=$?
assert_eq "0" "$local_code" \
  "AC12: a provider that cannot enumerate labels does not fail the check"
assert_contains "$local_out" "NOT RUN" \
  "AC12: an unenumerable vocabulary reports NOT RUN — it never reports a pass"

# `workflow` on the local provider. Every assertion above runs against GitHub,
# and the two providers reach the answer differently: local resolves an id to a
# detail file and reads it, while an id that resolves to nothing falls through
# to the backlog scan. Both branches, and the provider-independent terminal
# guard, went untested.
mkdir -p "$F_LOCAL/tasks/details"
write_local_task() {
  local dir="$1" id="$2" status="$3"
  { printf '# %s\n\n' "$id"
    printf '<!-- task-registry:begin -->\n'
    printf '<!-- Managed by /task-registry. Edit the fields, not the markers. -->\n'
    printf 'task-id: %s\nkind: task\n' "$id"
    printf '<!-- task-registry:end -->\n\n'
    printf -- '- status: %s\n- labels: bug\n' "$status"
  } > "$dir/tasks/details/$id.md"
}
write_local_task "$F_LOCAL" "fix-the-crash" "open"
wf_local_out="$( cd "$F_LOCAL" && PATH="$F_LOCAL/bin:$PATH" \
  "$PY" "$CLI" workflow fix-the-crash --repo "$F_LOCAL" 2>&1 )"; wf_local_code=$?
assert_eq "0" "$wf_local_code" "workflow: a local task routes — not every provider is GitHub"
assert_contains "$wf_local_out" "routine:  fix" \
  "workflow: the local task's bug label selects the fix routine"
assert_contains "$wf_local_out" "chain:" "workflow: a local task is handed its chain too"

# The terminal guard is provider-independent, so it must hold here as well.
write_local_task "$F_LOCAL" "already-done" "done"
wf_local_done="$( cd "$F_LOCAL" && PATH="$F_LOCAL/bin:$PATH" \
  "$PY" "$CLI" workflow already-done --repo "$F_LOCAL" 2>&1 )"; wf_local_done_code=$?
assert_eq "1" "$wf_local_done_code" "workflow: a closed LOCAL task exits 1, same as a closed issue"
assert_not_contains "$wf_local_done" "chain:" "workflow: no chain for a closed local task"

wf_local_absent="$( cd "$F_LOCAL" && PATH="$F_LOCAL/bin:$PATH" \
  "$PY" "$CLI" workflow no-such-task --repo "$F_LOCAL" 2>&1 )"; wf_local_absent_code=$?
assert_eq "1" "$wf_local_absent_code" "workflow: an id no local task carries exits 1"
assert_contains "$wf_local_absent" "no-such-task" \
  "workflow: the local refusal names the id that did not resolve"

# `doctor` is the command you run BECAUSE configuration is broken. Hoisting
# validate_selectors into load_config must not make the diagnostic unreachable.
F_BROKEN="$(gh_project)"
{ printf '# Task tracking\n\n```ini\n[routines]\nkind_precedence = bug, tech-debt\n```\n'; } \
  > "$F_BROKEN/docs/task-tracking.md"
broken_doctor="$( cd "$F_BROKEN" && "$PY" "$CLI" doctor --repo "$F_BROKEN" 2>&1 )"
broken_code=$?
assert_eq "1" "$broken_code" "doctor: a misconfigured [routines] block is reported, loudly"
assert_contains "$broken_doctor" "MISCONFIGURED" "doctor: the fault is named, not swallowed"
assert_contains "$broken_doctor" "provider:" \
  "doctor: the rest of the diagnosis still renders — it is reachable when it matters"
broken_other="$( cd "$F_BROKEN" && "$PY" "$CLI" selectors --repo "$F_BROKEN" >/dev/null 2>&1 )"
assert_eq "1" "$?" "doctor is the ONLY exemption — every other command still refuses"

# `" "` is truthy, so a claim label stripped after an `or` fallback yields "" --
# and an empty claim label silently disables the same-routine overlap guard.
claim_blank="$("$PY" - "$SCRIPTS" <<'PY'
import pathlib, sys, tempfile
sys.path.insert(0, sys.argv[1])
from registry.config import load_config
for raw in ('', '   '):
    root = tempfile.mkdtemp()
    pathlib.Path(root, "docs").mkdir()
    pathlib.Path(root, "docs/task-tracking.md").write_text(
        "# T\n\n```ini\n[tracker]\nprovider = local\n"
        "[routines]\nclaim_label =" + raw + "\n```\n", encoding="utf-8")
    print(repr(load_config(root).claim_label))
PY
)"
assert_contains "$claim_blank" "'in-progress'" \
  "AC12: an empty or whitespace claim label falls back — it never resolves to ''"
assert_eq "$(printf "'in-progress'\n'in-progress'")" "${claim_blank//$'\r'/}" \
  "AC12: no blank claim label survives, which would disable the overlap guard"

escalation_config="$("$PY" - "$SCRIPTS" <<'PY'
import pathlib, sys, tempfile
sys.path.insert(0, sys.argv[1])
from registry.config import ConfigError, load_config

cases = {
    "blank": "[routines]\nescalation_label =   ",
    "claim": "[routines]\nescalation_label = in-progress",
    "selector": "[routines]\nescalation_label = BUG",
    "kind": "[routines]\nescalation_label = custom\n[labels.kind]\nCUSTOM = bug",
    "priority": "[routines]\nescalation_label = custom\n[labels.priority]\nCUSTOM = high",
    "status": "[routines]\nescalation_label = custom\n[status]\nblocked = label:CUSTOM",
}
for name, line in cases.items():
    root = tempfile.mkdtemp()
    pathlib.Path(root, "docs").mkdir()
    pathlib.Path(root, "docs/task-tracking.md").write_text(
        "# T\n\n```ini\n[tracker]\nprovider = local\n" + line + "\n```\n",
        encoding="utf-8",
    )
    try:
        load_config(root)
    except ConfigError as exc:
        print(name + ":", exc)
    else:
        print(name + ": ACCEPTED")
PY
)"
assert_contains "$escalation_config" "blank:" "AC11: blank escalation label is refused"
assert_contains "$escalation_config" "claim:" "AC11: escalation and claim labels must differ"
assert_contains "$escalation_config" "selector:" \
  "AC11: escalation conflicts use the provider's case-insensitive label semantics"
assert_not_contains "$escalation_config" "ACCEPTED" \
  "AC11: every unsafe escalation-label configuration fails during load"

# ============================================================================
# 6. `claim` — the spine's step 2, and the contract's only write
# ============================================================================
claim_cli() {
  local d="$1" ref="$2"; shift 2
  # The issue reference is positional and must follow the command directly.
  ( cd "$d" && PATH="$d/bin:$PATH" GH_MOCK_DIR="$d/ghdata" GH_MOCK_LOG="$d/gh.log" \
      "$PY" "$CLI" claim "$ref" --repo "$d" "$@" )
}

run_claim() {
  claim_cli "$@" 2>&1
}


# Local claims share the CLI and approval path but must never enter GitHub
# follow-ups, even when the process has a valid-looking Actions environment.
F_LOCAL_CLAIM="$(gh_project)"
fixture_copy task-registry/task-tracking-local.md "$F_LOCAL_CLAIM/docs/task-tracking.md"
: > "$F_LOCAL_CLAIM/gh.log"
mkdir -p "$F_LOCAL_CLAIM/tasks/details"
cat > "$F_LOCAL_CLAIM/tasks/details/42.md" <<'EOF'
# Local crash

- labels: bug
EOF
local_claim="$(cd "$F_LOCAL_CLAIM" && PATH="$F_LOCAL_CLAIM/bin:$PATH" \
  GH_MOCK_DIR="$F_LOCAL_CLAIM/ghdata" GH_MOCK_LOG="$F_LOCAL_CLAIM/gh.log" \
  GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12340 \
  "$PY" "$CLI" claim 42 --repo "$F_LOCAL_CLAIM" --routine fix --apply --approve 2>&1)"; local_claim_code=$?
assert_eq "0" "$local_claim_code" "claim: an applied local-provider claim succeeds with valid Actions context"
assert_file_contains "$F_LOCAL_CLAIM/tasks/details/42.md" "in-progress" \
  "claim: the local provider writes its configured claim label"
assert_eq "" "$(cat "$F_LOCAL_CLAIM/gh.log")" \
  "claim: a local-provider claim makes no GitHub API calls"

# The GitHub-specific retry and closed-state guards must not change local
# provider behavior: a done task remains claimable, and an existing claim is
# still a no-op even if its kind label was later reclassified.
F_LOCAL_DONE_CLAIM="$(gh_project)"
fixture_copy task-registry/task-tracking-local.md "$F_LOCAL_DONE_CLAIM/docs/task-tracking.md"
mkdir -p "$F_LOCAL_DONE_CLAIM/tasks/details"
cat > "$F_LOCAL_DONE_CLAIM/tasks/details/42.md" <<'EOF'
# Done local task

- status: done
- labels: bug
EOF
local_done_claim="$(run_claim "$F_LOCAL_DONE_CLAIM" 42 --routine fix --apply --approve)"; local_done_code=$?
assert_eq "0" "$local_done_code" "claim: a local task with done status retains its successful fresh-claim behavior"
assert_file_contains "$F_LOCAL_DONE_CLAIM/tasks/details/42.md" "in-progress" \
  "claim: a done local task receives the configured claim label"

F_LOCAL_RECLASSIFIED_CLAIM="$(gh_project)"
fixture_copy task-registry/task-tracking-local.md "$F_LOCAL_RECLASSIFIED_CLAIM/docs/task-tracking.md"
mkdir -p "$F_LOCAL_RECLASSIFIED_CLAIM/tasks/details"
cat > "$F_LOCAL_RECLASSIFIED_CLAIM/tasks/details/42.md" <<'EOF'
# Reclassified local task

- labels: enhancement, in-progress
EOF
local_reclassified_claim="$(run_claim "$F_LOCAL_RECLASSIFIED_CLAIM" 42 --routine fix --apply --approve)"; local_reclassified_code=$?
assert_eq "0" "$local_reclassified_code" "claim: an already-claimed local task retains its no-op after reclassification"
assert_contains "$local_reclassified_claim" "already carries in-progress" \
  "claim: local retry returns before checking the task's new routine owner"
assert_not_contains "$(cat "$F_LOCAL_RECLASSIFIED_CLAIM/tasks/details/42.md")" "bug" \
  "claim: the already-claimed local task is not rewritten"

F_CLAIM="$(gh_project)"
write_config "$F_CLAIM" <<'EOF'
EOF
set_claim_status_mirror "$F_CLAIM" true
write_labels "$F_CLAIM" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cat > "$F_CLAIM/ghdata/issues.json" <<'EOF'
[
 {"number":42,"title":"Crash","state":"open","html_url":"https://github.com/o/r/issues/42",
  "labels":[{"name":"bug"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}
]
EOF
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}\n' \
  > "$F_CLAIM/ghdata/issue-42.json"

prod_claim_out="$(run_claim "$F_CLAIM" 42 --routine architect --apply --approve)"; prod_claim_code=$?
assert_eq "2" "$prod_claim_code" "AC2: claim --routine architect exits 2"
assert_contains "$prod_claim_out" "producer" "AC2: claim's refusal names 'producer'"
assert_not_contains "$(cat "$F_CLAIM/gh.log" 2>/dev/null || echo "no-writes")" "in-progress" \
  "AC2: a refused producer claim writes nothing"

# Dry-run is the default for every write in this CLI, and claim is a write.
claim_dry="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12340 run_claim "$F_CLAIM" 42 --routine fix)"; claim_dry_code=$?
assert_eq "1" "$claim_dry_code" "claim: dry-run is the default — a write needs --apply"
assert_not_contains "$claim_dry" "wrote in-progress" "claim: a dry run writes nothing"
# AC10, the half stdout cannot prove. "Writes nothing" is a claim about the
# TRACKER, and the two assertions above only read this process's own output — an
# implementation that printed nothing and wrote anyway passes both. gh.log is the
# tracker-side evidence, and it is the same log the apply path asserts against
# below, so the two directions are pinned with one mechanism.
assert_file_not_matches "$F_CLAIM/gh.log" "--method" \
  "AC10: a dry run reaches the tracker with no label write at all"
assert_not_contains "$(cat "$F_CLAIM/gh.log")" "--method POST repos/fixture-owner/fixture-repo/issues/42/comments" \
  "claim: eligible Actions context posts no comment during a dry run"
# "...and says so": the refusal has to name the flag that would proceed, or the
# operator learns only that something was refused.
assert_contains "$claim_dry" "--apply" \
  "AC10: the dry-run refusal names --apply as the way to proceed"

# Claiming across routines is how two routines land on one issue.
claim_wrong="$(run_claim "$F_CLAIM" 42 --routine plan --apply --approve)"; claim_wrong_code=$?
assert_eq "1" "$claim_wrong_code" "claim: REFUSES an issue that belongs to another routine"
assert_contains "$claim_wrong" "belongs to fix" "claim: the refusal names the owning routine"

claim_out="$(run_claim "$F_CLAIM" 42 --routine fix --apply --approve)"; claim_code=$?
assert_eq "0" "$claim_code" "claim: writes the claim label for the owning routine"
assert_contains "$claim_out" "wrote in-progress to 42" "claim: the write is reported"
assert_file_contains "$F_CLAIM/gh.log" 'issues/42/labels --input - {"labels": ["in-progress"]}' \
  "claim: the label reaches the tracker — the read half is not the whole guard"
assert_file_contains "$F_CLAIM/gh.log" '"status": "In progress"' \
  "claim: a GitHub issue is moved to the native In progress status"
assert_file_contains "$F_CLAIM/gh.log" 'X-GitHub-Api-Version: 2026-03-10' \
  "claim: native issue status uses the documented current API version"
status_patch_line="$(grep -n '"status": "In progress"' "$F_CLAIM/gh.log" | cut -d: -f1)"
status_read_line=$((status_patch_line - 1))
status_read="$(sed -n "${status_read_line}p" "$F_CLAIM/gh.log")"
assert_contains "$status_read" 'repos/fixture-owner/fixture-repo/issues/42' \
  "claim: issue state and status are re-read immediately before native status PATCH"
assert_contains "$claim_out" "status set to In progress" \
  "claim: reports the confirmed native issue status"

# A retried routine must not need to know whether its first attempt got through.
# The label is set directly here because the gh mock does not persist a label write
# back into its issue list -- the property under test is how claim reads an issue
# that ALREADY carries the label, not whether the mock round-trips a write.
cat > "$F_CLAIM/ghdata/issues.json" <<'EOF'
[
 {"number":42,"title":"Crash","state":"open","html_url":"https://github.com/o/r/issues/42",
  "labels":[{"name":"bug"},{"name":"in-progress"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}
]
EOF
printf '{"number":42,"title":"Crash","state":"open","body":"","status":{"id":8,"name":"In review","category":"started"},"labels":[{"name":"bug"},{"name":"in-progress"}]}' \
  > "$F_CLAIM/ghdata/issue-42.json"
: > "$F_CLAIM/gh.log"
claim_again="$(run_claim "$F_CLAIM" 42 --routine fix --apply --approve)"; again_code=$?
assert_eq "0" "$again_code" "claim: re-claiming an already-claimed issue is not an error"
assert_contains "$claim_again" "already carries" "claim: idempotent, and says so"
assert_contains "$claim_again" "status preserved (In review)" \
  "claim: a retry does not move an issue out of review"
assert_not_contains "$(cat "$F_CLAIM/gh.log")" '"status": "In progress"' \
  "claim: the retry does not reset a later native status"
owner_retry_log_start=$(wc -l < "$F_CLAIM/gh.log")
owner_retry="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12341 \
  run_claim "$F_CLAIM" 42 --routine plan --apply --approve)"; owner_retry_code=$?
assert_eq "1" "$owner_retry_code" "claim: wrong-routine retry is refused before repair"
assert_contains "$owner_retry" "belongs to fix" "claim: retry ownership is checked without the claim label"
owner_retry_log="$(tail -n +"$((owner_retry_log_start + 1))" "$F_CLAIM/gh.log")"
assert_not_contains "$owner_retry_log" "--method" \
  "claim: wrong-routine retry performs no tracker writes"
assert_not_contains "$owner_retry_log" "issues/42/comments" \
  "claim: eligible Actions context does not trigger comment calls on a wrong-routine retry"

F_REVIEW="$(gh_project)"
write_config "$F_REVIEW" <<'EOF'
EOF
set_claim_status_mirror "$F_REVIEW" true
write_labels "$F_REVIEW" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_REVIEW/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","status":{"id":8,"name":"In review","category":"started"},"labels":[{"name":"bug"}]}' \
  > "$F_REVIEW/ghdata/issue-42.json"
review_claim="$(run_claim "$F_REVIEW" 42 --routine fix --apply --approve)"; review_code=$?
assert_eq "0" "$review_code" "claim: a fresh claim can add its label to an issue in review"
assert_contains "$review_claim" "status preserved (In review)" \
  "claim: a fresh claim also preserves an existing review status"
assert_not_contains "$(cat "$F_REVIEW/gh.log")" '"status": "In progress"' \
  "claim: a fresh claim does not reset an issue already in review"

F_DONE_STATUS="$(gh_project)"
write_config "$F_DONE_STATUS" <<'EOF'
EOF
set_claim_status_mirror "$F_DONE_STATUS" true
write_labels "$F_DONE_STATUS" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cat > "$F_DONE_STATUS/ghdata/issues.json" <<'EOF'
[{"number":42,"title":"Done status","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","labels":[{"name":"bug"}],"body":""}]
EOF
printf '{"number":42,"title":"Done status","state":"open","body":"","status":{"id":9,"name":"Done","category":"completed"},"labels":[{"name":"bug"}]}' \
  > "$F_DONE_STATUS/ghdata/issue-42.json"
done_claim="$(run_claim "$F_DONE_STATUS" 42 --routine fix --apply --approve)"; done_code=$?
assert_eq "0" "$done_code" "claim: open issue with native Done status is still claimable"
assert_contains "$done_claim" "status preserved (Done)" \
  "claim: native Done status is preserved on an open issue"
assert_file_contains "$F_DONE_STATUS/gh.log" 'issues/42/labels --input - {"labels": ["in-progress"]}' \
  "claim: configured label is written while preserving native Done status"
assert_not_contains "$(cat "$F_DONE_STATUS/gh.log")" '"status": "In progress"' \
  "claim: native Done status is never reset to In progress"

for queue_status in Backlog Todo; do
  F_QUEUE_STATUS="$(gh_project)"
  write_config "$F_QUEUE_STATUS" <<'EOF'
EOF
  set_claim_status_mirror "$F_QUEUE_STATUS" true
  write_labels "$F_QUEUE_STATUS" bug enhancement design-decision simplify tech-debt documentation now next in-progress
  cat > "$F_QUEUE_STATUS/ghdata/issues.json" <<EOF
[{"number":42,"title":"$queue_status status","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","labels":[{"name":"bug"}],"body":""},{"number":999,"title":"unrelated status issue","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/999","labels":[{"name":"bug"}],"body":""}]
EOF
  printf '{"number":42,"title":"%s status","state":"open","body":"","status":{"id":2,"name":"%s","category":"queued"},"labels":[{"name":"bug"}]}' \
    "$queue_status" "$queue_status" > "$F_QUEUE_STATUS/ghdata/issue-42.json"
  printf '{"number":999,"title":"unrelated status issue","state":"open","body":"","status":{"id":3,"name":"Backlog","category":"queued"},"labels":[{"name":"bug"}]}' \
    > "$F_QUEUE_STATUS/ghdata/issue-999.json"
  queue_claim="$(run_claim "$F_QUEUE_STATUS" 42 --routine fix --apply --approve)"; queue_code=$?
  assert_eq "0" "$queue_code" "claim: an open issue in $queue_status can be claimed"
  assert_contains "$queue_claim" "status set to In progress" \
    "claim: native $queue_status status advances to In progress"
  assert_eq "yes" "$(python3 - "$F_QUEUE_STATUS/gh.log" <<'PY'
import sys
lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
print("yes" if any(
    "api --method PATCH repos/fixture-owner/fixture-repo/issues/42 " in line
    and '"status": "In progress"' in line
    and "--header X-GitHub-Api-Version: 2026-03-10" in line
    for line in lines
) else "no")
PY
)" "claim: native $queue_status status PATCH binds the exact repository, issue, payload, and API version"
  assert_eq "In progress" "$(python3 - "$F_QUEUE_STATUS/ghdata/issue-42.json" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))["status"]["name"])
PY
)" "claim: native $queue_status status PATCH changes the claimed fake issue"
  assert_eq "Backlog" "$(python3 - "$F_QUEUE_STATUS/ghdata/issue-999.json" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))["status"]["name"])
PY
)" "claim: native $queue_status status PATCH leaves the unrelated fake issue unchanged"
  assert_not_contains "$(cat "$F_QUEUE_STATUS/gh.log")" \
    'api --method PATCH repos/fixture-owner/fixture-repo/issues/999' \
    "claim: native $queue_status status PATCH does not target an unrelated issue"
done

F_UNAPPROVED="$(gh_project)"
write_config "$F_UNAPPROVED" <<'EOF'
EOF
set_claim_status_mirror "$F_UNAPPROVED" true
sed -i.bak 's/require_write_approval = false/require_write_approval = true/' "$F_UNAPPROVED/docs/task-tracking.md"
rm -f "$F_UNAPPROVED/docs/task-tracking.md.bak"
write_labels "$F_UNAPPROVED" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_UNAPPROVED/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"},{"name":"in-progress"}]}' \
  > "$F_UNAPPROVED/ghdata/issue-42.json"
seed_lease "$F_UNAPPROVED" run-12342
unapproved_retry="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12342 \
  run_claim "$F_UNAPPROVED" 42 --routine fix --apply)"; unapproved_code=$?
assert_eq "0" "$unapproved_code" "claim: unapproved idempotent retry remains a successful no-op"
assert_contains "$unapproved_retry" "requires --approve" \
  "claim: an unapproved repair is explained without failing the existing claim"
assert_not_contains "$(cat "$F_UNAPPROVED/gh.log")" "--method" \
  "claim: an unapproved retry makes no GitHub writes"
assert_not_contains "$(cat "$F_UNAPPROVED/gh.log")" "--method POST repos/fixture-owner/fixture-repo/issues/42/comments" \
  "claim: eligible Actions context does not trigger comment calls on an unapproved retry"

F_CLOSED="$(gh_project)"
write_config "$F_CLOSED" <<'EOF'
EOF
set_claim_status_mirror "$F_CLOSED" true
write_labels "$F_CLOSED" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cat > "$F_CLOSED/ghdata/issues.json" <<'EOF'
[{"number":42,"title":"Closed","state":"closed","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","labels":[{"name":"bug"}],"body":""}]
EOF
printf '{"number":42,"title":"Closed","state":"closed","body":"","labels":[{"name":"bug"}]}' \
  > "$F_CLOSED/ghdata/issue-42.json"
closed_claim="$(run_claim "$F_CLOSED" 42 --routine fix --apply --approve)"; closed_code=$?
assert_eq "1" "$closed_code" "claim: a closed issue cannot be newly claimed"
assert_contains "$closed_claim" "it is closed" "claim: a closed issue is refused before mutation"
assert_not_contains "$(cat "$F_CLOSED/gh.log")" "--method" \
  "claim: a closed issue causes no writes that could reopen it"

# A configured terminal registry status is not the GitHub issue state. Keep
# this open issue claimable when a project maps one of its labels to `done`.
F_OPEN_MAPPED_DONE="$(gh_project)"
write_config "$F_OPEN_MAPPED_DONE" <<'EOF'
EOF
set_done_status_label_mapping "$F_OPEN_MAPPED_DONE"
set_claim_status_mirror "$F_OPEN_MAPPED_DONE" false
write_labels "$F_OPEN_MAPPED_DONE" bug design-decision enhancement documentation simplify tech-debt now next in-progress finished-locally
cat > "$F_OPEN_MAPPED_DONE/ghdata/issues.json" <<'EOF'
[{"number":42,"title":"Open but logically done","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","labels":[{"name":"bug"},{"name":"finished-locally"}],"body":""}]
EOF
mapped_done_workflow="$(
  cd "$F_OPEN_MAPPED_DONE" && PATH="$F_OPEN_MAPPED_DONE/bin:$PATH" \
    GH_MOCK_DIR="$F_OPEN_MAPPED_DONE/ghdata" GH_MOCK_LOG="$F_OPEN_MAPPED_DONE/gh.log" \
    "$PY" "$CLI" workflow 42 --repo "$F_OPEN_MAPPED_DONE" 2>&1
)"; mapped_done_workflow_code=$?
assert_eq "1" "$mapped_done_workflow_code" \
  "claim: the configured label still maps the open issue to terminal workflow status"
assert_contains "$mapped_done_workflow" "is done" \
  "claim: the fake issue's configured status mapping remains active"
mapped_done_claim="$(run_claim "$F_OPEN_MAPPED_DONE" 42 --routine fix --apply --approve)"; mapped_done_claim_code=$?
assert_eq "0" "$mapped_done_claim_code" \
  "claim: an open GitHub issue mapped to done remains claimable"
assert_file_contains "$F_OPEN_MAPPED_DONE/gh.log" \
  'issues/42/labels --input - {"labels": ["in-progress"]}' \
  "claim: the open issue mapped to done receives the configured claim label"
assert_not_contains "$(cat "$F_OPEN_MAPPED_DONE/gh.log")" \
  'X-GitHub-Api-Version: 2026-03-10' \
  "claim: explicit mirror off makes no native status API read for an open mapped-done issue"

F_OPEN_MAPPED_DONE_RETRY="$(gh_project)"
write_config "$F_OPEN_MAPPED_DONE_RETRY" <<'EOF'
EOF
set_done_status_label_mapping "$F_OPEN_MAPPED_DONE_RETRY"
set_claim_status_mirror "$F_OPEN_MAPPED_DONE_RETRY" true
write_labels "$F_OPEN_MAPPED_DONE_RETRY" bug design-decision enhancement documentation simplify tech-debt now next in-progress finished-locally
cat > "$F_OPEN_MAPPED_DONE_RETRY/ghdata/issues.json" <<'EOF'
[{"number":42,"title":"Open mapped-done claimed issue","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","labels":[{"name":"bug"},{"name":"finished-locally"},{"name":"in-progress"}],"body":""}]
EOF
printf '{"number":42,"title":"Open mapped-done claimed issue","state":"open","body":"","status":{"id":2,"name":"Todo","category":"queued"},"labels":[{"name":"bug"},{"name":"finished-locally"},{"name":"in-progress"}]}' \
  > "$F_OPEN_MAPPED_DONE_RETRY/ghdata/issue-42.json"
seed_lease "$F_OPEN_MAPPED_DONE_RETRY" run-12361
mapped_done_retry="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12361 \
  run_claim "$F_OPEN_MAPPED_DONE_RETRY" 42 --routine fix --apply --approve)"; mapped_done_retry_code=$?
assert_eq "0" "$mapped_done_retry_code" \
  "claim: an already-claimed open GitHub issue mapped to done can be repaired"
assert_contains "$mapped_done_retry" "status set to In progress" \
  "claim: mapped-done retry repairs the native Todo status"
assert_contains "$mapped_done_retry" "comment added" \
  "claim: mapped-done retry still attempts eligible Actions attribution"
assert_file_contains "$F_OPEN_MAPPED_DONE_RETRY/gh.log" \
  'api --method PATCH repos/fixture-owner/fixture-repo/issues/42' \
  "claim: mapped-done retry sends native status repair to the issue"
assert_file_contains "$F_OPEN_MAPPED_DONE_RETRY/gh.log" \
  'POST repos/fixture-owner/fixture-repo/issues/42/comments' \
  "claim: mapped-done retry posts eligible run attribution"
assert_eq "1" "$(attribution_count "$F_OPEN_MAPPED_DONE_RETRY")" \
  "claim: mapped-done retry writes one Actions attribution comment"

# Fresh claims must use the repository's configured claim label, not the
# shipped default merely because that is the standard fixture value.
F_CUSTOM_CLAIM_LABEL="$(gh_project)"
write_config "$F_CUSTOM_CLAIM_LABEL" <<'EOF'
EOF
set_claim_label "$F_CUSTOM_CLAIM_LABEL" em-curso
set_claim_status_mirror "$F_CUSTOM_CLAIM_LABEL" false
write_labels "$F_CUSTOM_CLAIM_LABEL" bug design-decision enhancement documentation simplify tech-debt now next in-progress em-curso
cat > "$F_CUSTOM_CLAIM_LABEL/ghdata/issues.json" <<'EOF'
[{"number":42,"title":"Custom claim label","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","labels":[{"name":"bug"}],"body":""}]
EOF
custom_claim="$(run_claim "$F_CUSTOM_CLAIM_LABEL" 42 --routine fix --apply --approve)"; custom_claim_code=$?
assert_eq "0" "$custom_claim_code" "claim: fresh claim accepts a configured custom claim label"
assert_contains "$custom_claim" "wrote em-curso to 42" \
  "claim: fresh claim reports the configured custom label"
assert_file_contains "$F_CUSTOM_CLAIM_LABEL/gh.log" \
  'issues/42/labels --input - {"labels": ["em-curso"]}' \
  "claim: fresh GitHub claim writes the configured custom label"
assert_not_contains "$(cat "$F_CUSTOM_CLAIM_LABEL/gh.log")" \
  'issues/42/labels --input - {"labels": ["in-progress"]}' \
  "claim: fresh custom-label claim does not substitute the in-progress default"

for mirror_status in true false; do
  F_CLOSED_RETRY="$(gh_project)"
  write_config "$F_CLOSED_RETRY" <<'EOF'
EOF
  set_claim_status_mirror "$F_CLOSED_RETRY" "$mirror_status"
  write_labels "$F_CLOSED_RETRY" bug enhancement design-decision simplify tech-debt documentation now next in-progress
  cat > "$F_CLOSED_RETRY/ghdata/issues.json" <<'EOF'
[{"number":42,"title":"Closed retry","state":"closed","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","labels":[{"name":"bug"},{"name":"in-progress"}],"body":""}]
EOF
  printf '{"number":42,"title":"Closed retry","state":"closed","body":"","labels":[{"name":"bug"},{"name":"in-progress"}]}' \
    > "$F_CLOSED_RETRY/ghdata/issue-42.json"
  closed_retry="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com \
    GITHUB_RUN_ID=12355 run_claim "$F_CLOSED_RETRY" 42 --routine fix --apply --approve)"; closed_retry_code=$?
  assert_eq "0" "$closed_retry_code" "claim: closed already-claimed retry succeeds with status mirroring $mirror_status"
  assert_contains "$closed_retry" "closed issue left unchanged" \
    "claim: closed already-claimed retry is a no-op with status mirroring $mirror_status"
  assert_not_contains "$(cat "$F_CLOSED_RETRY/gh.log")" "issues/42/comments" \
    "claim: closed already-claimed retry skips eligible attribution with status mirroring $mirror_status"
  assert_not_contains "$(cat "$F_CLOSED_RETRY/gh.log")" "X-GitHub-Api-Version" \
    "claim: closed already-claimed retry skips native status reads with status mirroring $mirror_status"
  assert_not_contains "$(cat "$F_CLOSED_RETRY/gh.log")" "--method" \
    "claim: closed already-claimed retry makes no writes with status mirroring $mirror_status"
done

# The label is a successful, independent write when a preview status write fails;
# retrying the existing claim can repair the native status later.
F_PARTIAL="$(gh_project)"
write_config "$F_PARTIAL" <<'EOF'
EOF
set_claim_status_mirror "$F_PARTIAL" true
write_labels "$F_PARTIAL" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_PARTIAL/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_PARTIAL/ghdata/issue-42.json"
partial="$(GH_MOCK_FAIL_STATUS=1 GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12345 run_claim "$F_PARTIAL" 42 --routine fix --apply --approve)"; partial_code=$?
assert_eq "1" "$partial_code" "claim: a failed native status write is a partial failure"
assert_contains "$partial" "label write succeeded" "claim: partial failure reports the successful label write"
assert_contains "$partial" "comment added" "claim: status failure does not block eligible Actions attribution"
assert_file_contains "$F_PARTIAL/gh.log" 'issues/42/labels --input - {"labels": ["in-progress"]}' \
  "claim: status failure does not hide the successful configured label write"
assert_file_contains "$F_PARTIAL/gh.log" 'POST repos/fixture-owner/fixture-repo/issues/42/comments' \
  "claim: eligible Actions attribution is posted after status failure"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"},{"name":"in-progress"}]}' \
  > "$F_PARTIAL/ghdata/issue-42.json"
retried="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12345 run_claim "$F_PARTIAL" 42 --routine fix --apply --approve)"; retry_code=$?
assert_eq "0" "$retry_code" "claim: retry repairs status after the partial failure"
assert_contains "$retried" "already carries in-progress" "claim: retry does not rewrite the claim label"
assert_contains "$retried" "status set to In progress" "claim: retry repairs missing native status"
assert_contains "$retried" "run comment already present" "claim: repair retry deduplicates attribution posted after status failure"
assert_eq "1" "$(attribution_count "$F_PARTIAL")" \
  "claim: attribution remains singular after status repair"

F_STATUS_READ_FAILURE="$(gh_project)"
write_config "$F_STATUS_READ_FAILURE" <<'EOF'
EOF
set_claim_status_mirror "$F_STATUS_READ_FAILURE" true
write_labels "$F_STATUS_READ_FAILURE" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_STATUS_READ_FAILURE/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_STATUS_READ_FAILURE/ghdata/issue-42.json"
read_failure="$(GH_MOCK_FAIL_STATUS_READ=1 GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12347 run_claim "$F_STATUS_READ_FAILURE" 42 --routine fix --apply --approve)"; read_failure_code=$?
assert_eq "1" "$read_failure_code" "claim: failed status GET remains a partial failure"
assert_contains "$read_failure" "label write succeeded" "claim: status GET failure reports the successful claim label"
assert_contains "$read_failure" "comment added" "claim: status GET failure does not block eligible attribution"
assert_file_contains "$F_STATUS_READ_FAILURE/gh.log" 'issues/42/labels --input - {"labels": ["in-progress"]}' \
  "claim: status GET failure retains the successful configured label"
assert_file_contains "$F_STATUS_READ_FAILURE/gh.log" 'POST repos/fixture-owner/fixture-repo/issues/42/comments' \
  "claim: eligible attribution is attempted after status GET failure"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"},{"name":"in-progress"}]}' \
  > "$F_STATUS_READ_FAILURE/ghdata/issue-42.json"
read_retried="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12347 \
  run_claim "$F_STATUS_READ_FAILURE" 42 --routine fix --apply --approve)"; read_retry_code=$?
assert_eq "0" "$read_retry_code" "claim: retry repairs status after the failed status GET"
assert_contains "$read_retried" "status set to In progress" \
  "claim: retry confirms the status after the failed status GET"
assert_contains "$read_retried" "run comment already present" \
  "claim: retry deduplicates attribution posted after the failed status GET"
assert_eq "1" "$(attribution_count "$F_STATUS_READ_FAILURE")" \
  "claim: attribution remains singular after status GET repair"

F_CLOSED_DURING_STATUS_READ="$(gh_project)"
write_config "$F_CLOSED_DURING_STATUS_READ" <<'EOF'
EOF
set_claim_status_mirror "$F_CLOSED_DURING_STATUS_READ" true
write_labels "$F_CLOSED_DURING_STATUS_READ" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_CLOSED_DURING_STATUS_READ/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_CLOSED_DURING_STATUS_READ/ghdata/issue-42.json"
closed_during_claim="$(GH_MOCK_CLOSE_ON_STATUS_READ=1 GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12348 run_claim "$F_CLOSED_DURING_STATUS_READ" 42 --routine fix --apply --approve)"; closed_during_code=$?
assert_eq "0" "$closed_during_code" "claim: a fresh closed status read does not fail the durable label claim"
assert_contains "$closed_during_claim" "native status skipped (issue is not open)" \
  "claim: status synchronization observes the issue closing after the initial read"
assert_contains "$closed_during_claim" "attribution skipped (issue is closed)" \
  "claim: a freshly closed issue suppresses the optional attribution attempt"
assert_eq "yes" "$(python3 - "$F_CLOSED_DURING_STATUS_READ/gh.log" <<'PY'
import sys
lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
print("yes" if any(
    line.startswith(
        "api --header X-GitHub-Api-Version: 2026-03-10 "
        "repos/fixture-owner/fixture-repo/issues/42"
    )
    for line in lines
) else "no")
PY
)" "claim: fixture performs the fresh versioned issue GET that reports closed"
assert_eq "no" "$(python3 - "$F_CLOSED_DURING_STATUS_READ/gh.log" <<'PY'
import sys
lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
print("yes" if any(
    "api --method PATCH" in line
    and "repos/fixture-owner/fixture-repo/issues/42" in line
    and '"status": "In progress"' in line
    for line in lines
) else "no")
PY
)" "claim: a fresh closed status read prevents a native status PATCH"
assert_not_contains "$(cat "$F_CLOSED_DURING_STATUS_READ/gh.log")" "$ATTRIBUTION_POST" \
  "claim: closed-state protection stops before the run-attribution write"

F_MALFORMED_STATUS_READ="$(gh_project)"
write_config "$F_MALFORMED_STATUS_READ" <<'EOF'
EOF
set_claim_status_mirror "$F_MALFORMED_STATUS_READ" true
write_labels "$F_MALFORMED_STATUS_READ" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_MALFORMED_STATUS_READ/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_MALFORMED_STATUS_READ/ghdata/issue-42.json"
bad_status_read="$(GH_MOCK_NULL_STATUS_NAME=1 GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12349 run_claim "$F_MALFORMED_STATUS_READ" 42 --routine fix --apply --approve)"; bad_status_read_code=$?
assert_eq "1" "$bad_status_read_code" "claim: a malformed native status read is reported as partial failure"
assert_contains "$bad_status_read" "label write succeeded" "claim: malformed status read preserves the successful label report"
assert_contains "$bad_status_read" "comment added" "claim: malformed status read does not block eligible attribution"
assert_contains "$bad_status_read" "malformed native issue status response" "claim: malformed status name is handled without an uncaught exception"

F_BLANK_STATUS_READ="$(gh_project)"
write_config "$F_BLANK_STATUS_READ" <<'EOF'
EOF
set_claim_status_mirror "$F_BLANK_STATUS_READ" true
write_labels "$F_BLANK_STATUS_READ" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_BLANK_STATUS_READ/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_BLANK_STATUS_READ/ghdata/issue-42.json"
blank_status_read="$(GH_MOCK_BLANK_STATUS_NAME=1 GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12357 run_claim "$F_BLANK_STATUS_READ" 42 --routine fix --apply --approve)"; blank_status_read_code=$?
assert_eq "1" "$blank_status_read_code" "claim: a present status with a blank name is a failed status GET"
assert_contains "$blank_status_read" "label write succeeded" \
  "claim: a blank status name preserves the successful label report"
assert_contains "$blank_status_read" "malformed native issue status response" \
  "claim: a blank status name is malformed rather than treated as absent"
assert_not_contains "$(cat "$F_BLANK_STATUS_READ/gh.log")" '"status": "In progress"' \
  "claim: a blank GET status name never authorizes a native status PATCH"

F_MALFORMED_STATUS_WRITE="$(gh_project)"
write_config "$F_MALFORMED_STATUS_WRITE" <<'EOF'
EOF
set_claim_status_mirror "$F_MALFORMED_STATUS_WRITE" true
write_labels "$F_MALFORMED_STATUS_WRITE" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_MALFORMED_STATUS_WRITE/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_MALFORMED_STATUS_WRITE/ghdata/issue-42.json"
bad_status_write="$(GH_MOCK_NULL_STATUS_NAME_WRITE=1 GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12350 run_claim "$F_MALFORMED_STATUS_WRITE" 42 --routine fix --apply --approve)"; bad_status_write_code=$?
assert_eq "1" "$bad_status_write_code" "claim: a malformed native status write response is reported as partial failure"
assert_contains "$bad_status_write" "label write succeeded" "claim: malformed status write preserves the successful label report"
assert_contains "$bad_status_write" "comment added" "claim: malformed status write does not block eligible attribution"
assert_contains "$bad_status_write" "malformed native status update response" "claim: malformed update response is handled without an uncaught exception"

F_BLANK_STATUS_WRITE="$(gh_project)"
write_config "$F_BLANK_STATUS_WRITE" <<'EOF'
EOF
set_claim_status_mirror "$F_BLANK_STATUS_WRITE" true
write_labels "$F_BLANK_STATUS_WRITE" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_BLANK_STATUS_WRITE/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_BLANK_STATUS_WRITE/ghdata/issue-42.json"
blank_status_write="$(GH_MOCK_BLANK_STATUS_NAME_WRITE=1 GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12358 run_claim "$F_BLANK_STATUS_WRITE" 42 --routine fix --apply --approve)"; blank_status_write_code=$?
assert_eq "1" "$blank_status_write_code" "claim: a present blank PATCH status name is a partial failure"
assert_contains "$blank_status_write" "label write succeeded" \
  "claim: a blank PATCH status name preserves the successful label report"
assert_contains "$blank_status_write" "malformed native status update response" \
  "claim: a blank PATCH status name is malformed rather than an unsupported-preview response"

F_MALFORMED_AUTHOR="$(gh_project)"
write_config "$F_MALFORMED_AUTHOR" <<'EOF'
EOF
write_labels "$F_MALFORMED_AUTHOR" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_MALFORMED_AUTHOR/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_MALFORMED_AUTHOR/ghdata/issue-42.json"
printf '[{"id":1,"body":"<!-- task-registry:claim run=12351 -->\\nClaimed via GitHub Actions: https://github.com/fixture-owner/fixture-repo/actions/runs/12351","user":{"login":null}}]' \
  > "$F_MALFORMED_AUTHOR/ghdata/comments-42.json"
bad_author="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com \
  GITHUB_RUN_ID=12351 run_claim "$F_MALFORMED_AUTHOR" 42 --routine fix --apply --approve)"; bad_author_code=$?
assert_eq "0" "$bad_author_code" "claim: a malformed marker author does not fail the durable claim"
assert_contains "$bad_author" "attribution skipped (comment authorship could not be verified)" \
  "claim: a matching marker with a null login is not treated as an authenticated dedupe"
assert_not_contains "$(cat "$F_MALFORMED_AUTHOR/gh.log")" "$ATTRIBUTION_POST" \
  "claim: an unverifiable matching marker does not risk a duplicate comment"

F_IRRELEVANT_NULL_AUTHOR="$(gh_project)"
write_config "$F_IRRELEVANT_NULL_AUTHOR" <<'EOF'
EOF
write_labels "$F_IRRELEVANT_NULL_AUTHOR" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cat > "$F_IRRELEVANT_NULL_AUTHOR/ghdata/issues.json" <<'EOF'
[{"number":42,"title":"Crash","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","labels":[{"name":"bug"}],"body":""}]
EOF
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_IRRELEVANT_NULL_AUTHOR/ghdata/issue-42.json"
printf '[{"id":2,"body":"unrelated comment","user":null}]' \
  > "$F_IRRELEVANT_NULL_AUTHOR/ghdata/comments-42.json"
irrelevant_null_author="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com \
  GITHUB_RUN_ID=12353 run_claim "$F_IRRELEVANT_NULL_AUTHOR" 42 --routine fix --apply --approve)"; irrelevant_author_code=$?
assert_eq "0" "$irrelevant_author_code" \
  "claim: an unrelated comment with a null author does not fail attribution"
assert_contains "$irrelevant_null_author" "comment added" \
  "claim: a null author is irrelevant when the comment has no matching run marker"
assert_file_contains "$F_IRRELEVANT_NULL_AUTHOR/gh.log" \
  'POST repos/fixture-owner/fixture-repo/issues/42/comments' \
  "claim: a valid run comment is posted after an unrelated null-author record"

# A claim's lease lives in the comment history, so a history that cannot be
# read leaves the holder unknown: the claim refuses before the label goes on,
# rather than claim an issue another run may hold (#413).
for malformed_shape in malformed-json null-page object-page null-entry object-entry malformed-fields second-page-null second-page-whitespace; do
  F_MALFORMED_COMMENTS="$(gh_project)"
  write_config "$F_MALFORMED_COMMENTS" <<'EOF'
EOF
  set_claim_status_mirror "$F_MALFORMED_COMMENTS" true
  write_labels "$F_MALFORMED_COMMENTS" bug enhancement design-decision simplify tech-debt documentation now next in-progress
  cp "$F_CLAIM/ghdata/issues.json" "$F_MALFORMED_COMMENTS/ghdata/issues.json"
  printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
    > "$F_MALFORMED_COMMENTS/ghdata/issue-42.json"
  malformed_comments="$(GH_MOCK_COMMENT_RESPONSE="$malformed_shape" GITHUB_ACTIONS=true \
    GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com \
    GITHUB_RUN_ID=12352 run_claim "$F_MALFORMED_COMMENTS" 42 --routine fix --apply --approve)"; malformed_comments_code=$?
  assert_eq "1" "$malformed_comments_code" \
    "claim: malformed comment response '$malformed_shape' leaves the lease unknown, so the claim refuses"
  assert_not_contains "$malformed_comments" "Traceback" \
    "claim: malformed comment response '$malformed_shape' is reported, not raised"
  case "$malformed_shape" in
    object-entry|malformed-fields) reason="lost the claim on 42" ;;  # tolerated, but the lease never reads back
    second-page-whitespace) reason="blank JSON output" ;;
    malformed-json) reason="could not parse gh JSON output" ;;
    *) reason="issues/42/comments" ;;
  esac
  assert_contains "$malformed_comments" "$reason" \
    "claim: malformed comment response '$malformed_shape' refuses for its own reason"
  assert_not_contains "$(cat "$F_MALFORMED_COMMENTS/gh.log")" \
    'issues/42/labels --input - {"labels": ["in-progress"]}' \
    "claim: malformed comment response '$malformed_shape' writes no claim label"
  assert_not_contains "$(cat "$F_MALFORMED_COMMENTS/gh.log")" "$ATTRIBUTION_POST" \
    "claim: malformed comment response '$malformed_shape' does not post an attribution comment"
done

F_MALFORMED_LABEL_ENTRY="$(gh_project)"
write_config "$F_MALFORMED_LABEL_ENTRY" <<'EOF'
EOF
write_labels "$F_MALFORMED_LABEL_ENTRY" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_MALFORMED_LABEL_ENTRY/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_MALFORMED_LABEL_ENTRY/ghdata/issue-42.json"
malformed_label_entry="$(GH_MOCK_MALFORMED_LABEL_ENTRY=1 run_claim "$F_MALFORMED_LABEL_ENTRY" 42 --routine fix --apply --approve)"; malformed_label_code=$?
assert_eq "1" "$malformed_label_code" "claim: a malformed neighboring label entry fails closed"
assert_contains "$malformed_label_entry" "malformed label entry" \
  "claim: malformed label fields use the provider error path rather than raising a type error"

# Only a validated Actions context produces a shareable comment; the marker makes
# a repeated claim idempotent at the comment boundary too.
F_URL="$(gh_project)"
write_config "$F_URL" <<'EOF'
EOF
write_labels "$F_URL" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_PARTIAL/ghdata/issues.json" "$F_URL/ghdata/issues.json"
cat > "$F_URL/ghdata/issue-42.json" <<'EOF'
{"number":42,"title":"Crash","state":"open","body":"<!-- task-registry:begin -->\ntask-id: issue-controlled-<!-- task-registry:claim run=12346 -->\nkind: task\n<!-- task-registry:end -->","labels":[{"name":"bug"}]}
EOF
printf '[{"id":1,"body":"<!-- task-registry:claim run=12345 -->","user":{"login":"fixture-user"}}]' \
  > "$F_URL/ghdata/comments-42.json"
commented="$(GH_MOCK_REQUIRE_ATTRIBUTION_HOST=github.com GITHUB_ACTIONS=true GITHUB_REPOSITORY=Fixture-Owner/Fixture-Repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12345 run_claim "$F_URL" 42 --routine fix --apply --approve)"; comment_code=$?
assert_eq "0" "$comment_code" "claim: valid Actions context permits a run comment"
assert_file_contains "$F_URL/gh.log" 'POST repos/fixture-owner/fixture-repo/issues/42/comments' \
  "claim: a marker-only comment from the authenticated author does not suppress attribution"
assert_file_contains "$F_URL/gh.log" '--hostname github.com' \
  "claim: attribution reads, identity lookup and comment write bind to the verified provider host"
assert_eq "2" "$(attribution_count "$F_URL")" \
  "claim: a marker-only same-author comment is retained beside the generated attribution"
assert_file_contains "$F_URL/ghdata/comments-42.json" 'https://github.com/fixture-owner/fixture-repo/actions/runs/12345' \
  "claim: comment uses the supplied matching Actions URL"
comment_body="$("$PY" -c 'import json,sys; print(next(c["body"] for c in json.load(open(sys.argv[1])) if "Claimed via GitHub Actions" in c["body"]))' "$F_URL/ghdata/comments-42.json")"
expected_comment_body=$'<!-- task-registry:claim run=12345 -->\nClaimed via GitHub Actions: https://github.com/fixture-owner/fixture-repo/actions/runs/12345'
assert_eq "$expected_comment_body" "$comment_body" \
  "claim: comment contains only the generated run marker, fixed text, and validated run URL"
assert_not_contains "$comment_body" "issue-controlled" \
  "claim: issue-controlled task metadata is excluded from comment content"
python3 - "$F_URL/ghdata/comments-42.json" <<'PY'
import json, pathlib, sys

path = pathlib.Path(sys.argv[1])
comments = json.loads(path.read_text(encoding="utf-8"))
generated = next(c for c in comments if "Claimed via GitHub Actions" in c["body"])
generated["body"] += "\nTriage note: continue tracking this run."
path.write_text(json.dumps(comments), encoding="utf-8")
PY
again_comment="$(GH_MOCK_REQUIRE_ATTRIBUTION_HOST=github.com GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12345 run_claim "$F_URL" 42 --routine fix --apply --approve)"; again_comment_code=$?
assert_eq "0" "$again_comment_code" "claim: Actions comment retry succeeds after its body is edited"
assert_contains "$again_comment" "run comment already present" \
  "claim: edited same-author attribution deduplicates by exact marker and URL"
assert_eq "2" "$(attribution_count "$F_URL")" \
  "claim: edited same-author retry does not duplicate its marked comment"
another_run="$(GH_MOCK_REQUIRE_ATTRIBUTION_HOST=github.com GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12346 run_claim "$F_URL" 42 --routine fix --apply --approve)"; another_run_code=$?
assert_eq "1" "$another_run_code" "claim: a different Actions run is refused while the first run's lease holds (#413)"
assert_contains "$another_run" "run-12345 has held it since" "claim: the refusal names the run that holds the lease"
assert_eq "2" "$(attribution_count "$F_URL")" \
  "claim: a refused run adds no attribution of its own"
assert_contains "$("$PY" -c 'import json,sys; print(next(c["body"] for c in json.load(open(sys.argv[1])) if "Claimed via GitHub Actions" in c["body"]))' "$F_URL/ghdata/comments-42.json")" \
  "Triage note: continue tracking this run." \
  "claim: edited same-author attribution remains intact after serial retry dedupe"

for bad_url in different-run-id longer-url; do
  F_URL_BOUNDARY="$(gh_project)"
  write_config "$F_URL_BOUNDARY" <<'EOF'
EOF
  set_claim_status_mirror "$F_URL_BOUNDARY" false
  write_labels "$F_URL_BOUNDARY" bug enhancement design-decision simplify tech-debt documentation now next in-progress
  cp "$F_URL/ghdata/issues.json" "$F_URL_BOUNDARY/ghdata/issues.json"
  printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
    > "$F_URL_BOUNDARY/ghdata/issue-42.json"
  if [[ "$bad_url" == "different-run-id" ]]; then
    stale_url="https://github.com/fixture-owner/fixture-repo/actions/runs/123450"
  else
    stale_url="https://github.com/fixture-owner/fixture-repo/actions/runs/12345/notes"
  fi
  python3 - "$F_URL_BOUNDARY/ghdata/comments-42.json" "$stale_url" <<'PY'
import json, pathlib, sys

path = pathlib.Path(sys.argv[1])
url = sys.argv[2]
body = "<!-- task-registry:claim run=12345 -->\nClaimed via GitHub Actions: " + url
path.write_text(json.dumps([{
    "id": 1,
    "body": body,
    "user": {"login": "fixture-user"},
}]), encoding="utf-8")
PY
  bounded_url_claim="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
    GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=12345 \
    run_claim "$F_URL_BOUNDARY" 42 --routine fix --apply --approve)"; bounded_url_code=$?
  assert_eq "0" "$bounded_url_code" \
    "claim: a same-author comment with a $bad_url URL does not fail the claim"
  assert_contains "$bounded_url_claim" "comment added" \
    "claim: a $bad_url URL does not match the exact validated run URL"
  assert_file_contains "$F_URL_BOUNDARY/gh.log" \
    'POST repos/fixture-owner/fixture-repo/issues/42/comments' \
    "claim: a $bad_url URL is retained beside a newly posted exact run attribution"
done
host_bound_calls="$(python3 - "$F_URL/gh.log" <<'PY'
import re, sys
calls = [line for line in open(sys.argv[1], encoding="utf-8")
         if "issues/42/comments" in line or re.search(r"(?:^| )user(?: |$)", line)]
assert calls and all("--hostname github.com" in line for line in calls)
print("all attribution API calls bind to github.com")
PY
)"
assert_eq "all attribution API calls bind to github.com" "$host_bound_calls" \
  "claim: comment history, identity lookup and comment POST each bind to the verified host"
assert_not_contains "$(cat "$F_URL/gh.log")" 'X-GitHub-Api-Version: 2026-03-10' \
  "claim: omitted mirror setting makes no native issue-status API reads"
assert_not_contains "$(cat "$F_URL/gh.log")" '"status": "In progress"' \
  "claim: omitted mirror setting makes no native issue-status API writes"

F_BAD_ISSUE_URL="$(gh_project)"
write_config "$F_BAD_ISSUE_URL" <<'EOF'
EOF
set_claim_status_mirror "$F_BAD_ISSUE_URL" false
write_labels "$F_BAD_ISSUE_URL" bug enhancement design-decision simplify tech-debt documentation now next in-progress
printf '{"number":42,"title":"Crash","state":"open","body":"","html_url":{"unexpected":"object"},"labels":[{"name":"bug"}]}' \
  > "$F_BAD_ISSUE_URL/ghdata/issue-42.json"
bad_issue_url="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=78901 \
  run_claim "$F_BAD_ISSUE_URL" 42 --routine fix --apply --approve)"; bad_issue_url_code=$?
assert_eq "0" "$bad_issue_url_code" \
  "claim: an issue with a non-string REST URL keeps its successful label claim"
assert_contains "$bad_issue_url" "attribution skipped (provider host or repository could not be verified)" \
  "claim: an issue with a non-string REST URL skips optional attribution"
assert_not_contains "$bad_issue_url" "Traceback" \
  "claim: an issue with a non-string REST URL does not raise an uncaught exception"
assert_file_contains "$F_BAD_ISSUE_URL/gh.log" \
  'issues/42/labels --input - {"labels": ["in-progress"]}' \
  "claim: non-string issue URL validation does not hide the successful label write"
assert_not_contains "$(cat "$F_BAD_ISSUE_URL/gh.log")" "$ATTRIBUTION_POST" \
  "claim: an issue with a non-string REST URL makes no comment API calls"

# An already-claimed retry whose loaded issue reference has no usable number
# cannot read the issue's leases, so it cannot tell whose claim the label is:
# it refuses before any write rather than repair a claim another run may hold.
for bad_number in missing null wrong-type; do
  F_BAD_ATTRIBUTION_NUMBER="$(gh_project)"
  write_config "$F_BAD_ATTRIBUTION_NUMBER" <<'EOF'
EOF
  set_claim_status_mirror "$F_BAD_ATTRIBUTION_NUMBER" false
  write_labels "$F_BAD_ATTRIBUTION_NUMBER" bug enhancement design-decision simplify tech-debt documentation now next in-progress
  cat > "$F_BAD_ATTRIBUTION_NUMBER/ghdata/issues.json" <<'EOF'
[{"number":42,"title":"Already claimed","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","labels":[{"name":"bug"},{"name":"in-progress"}],"assignees":[],"body":""}]
EOF
  python3 - "$F_BAD_ATTRIBUTION_NUMBER/ghdata/issue-42.json" "$bad_number" <<'PY'
import json, pathlib, sys

issue = {
    "title": "Already claimed",
    "state": "open",
    "html_url": "https://github.com/fixture-owner/fixture-repo/issues/42",
    "body": "",
    "labels": [{"name": "bug"}, {"name": "in-progress"}],
}
if sys.argv[2] == "null":
    issue["number"] = None
elif sys.argv[2] == "wrong-type":
    issue["number"] = {"unexpected": 42}
else:
    issue["number"] = None
    del issue["number"]
pathlib.Path(sys.argv[1]).write_text(json.dumps(issue), encoding="utf-8")
PY
  bad_reference_retry="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
    GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=78902 \
    run_claim "$F_BAD_ATTRIBUTION_NUMBER" 42 --routine fix --apply --approve)"; bad_reference_code=$?
  assert_eq "1" "$bad_reference_code" \
    "claim: a $bad_number issue number leaves the lease unreadable, so the retry refuses"
  assert_contains "$bad_reference_retry" "not an issue or pull request number" \
    "claim: a $bad_number issue number is named as the reason"
  assert_not_contains "$(cat "$F_BAD_ATTRIBUTION_NUMBER/gh.log")" "--method" \
    "claim: a $bad_number issue number makes no tracker write"
  assert_not_contains "$bad_reference_retry" "native status repair failed" \
    "claim: a $bad_number issue number with mirroring off is not reported as status failure"
  assert_not_contains "$(cat "$F_BAD_ATTRIBUTION_NUMBER/gh.log")" "comments" \
    "claim: a $bad_number issue number makes no attribution API calls"
  assert_not_contains "$(cat "$F_BAD_ATTRIBUTION_NUMBER/gh.log")" 'X-GitHub-Api-Version: 2026-03-10' \
    "claim: mirroring off still makes no native status API calls for a $bad_number reference"
done

F_REQUIRED_BAD_LABEL_NUMBER="$(gh_project)"
write_config "$F_REQUIRED_BAD_LABEL_NUMBER" <<'EOF'
EOF
set_claim_status_mirror "$F_REQUIRED_BAD_LABEL_NUMBER" false
write_labels "$F_REQUIRED_BAD_LABEL_NUMBER" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cat > "$F_REQUIRED_BAD_LABEL_NUMBER/ghdata/issues.json" <<'EOF'
[{"number":42,"title":"Unclaimed malformed reference","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","labels":[{"name":"bug"}],"assignees":[],"body":""}]
EOF
printf '{"number":null,"title":"Unclaimed malformed reference","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","body":"","labels":[{"name":"bug"}]}' \
  > "$F_REQUIRED_BAD_LABEL_NUMBER/ghdata/issue-42.json"
required_label_number="$(run_claim "$F_REQUIRED_BAD_LABEL_NUMBER" 42 --routine fix --apply --approve)"; required_label_code=$?
assert_eq "1" "$required_label_code" "claim: a malformed issue number still fails a required label write"
assert_contains "$required_label_number" "not an issue or pull request number" \
  "claim: required label validation still rejects a malformed issue number"
assert_not_contains "$(cat "$F_REQUIRED_BAD_LABEL_NUMBER/gh.log")" 'POST repos/fixture-owner/fixture-repo/issues/42/labels' \
  "claim: invalid issue number reaches no label write"

F_REQUIRED_BAD_STATUS_NUMBER="$(gh_project)"
write_config "$F_REQUIRED_BAD_STATUS_NUMBER" <<'EOF'
EOF
set_claim_status_mirror "$F_REQUIRED_BAD_STATUS_NUMBER" true
write_labels "$F_REQUIRED_BAD_STATUS_NUMBER" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cat > "$F_REQUIRED_BAD_STATUS_NUMBER/ghdata/issues.json" <<'EOF'
[{"number":42,"title":"Claimed malformed reference","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","labels":[{"name":"bug"},{"name":"in-progress"}],"assignees":[],"body":""}]
EOF
printf '{"number":null,"title":"Claimed malformed reference","state":"open","html_url":"https://github.com/fixture-owner/fixture-repo/issues/42","body":"","labels":[{"name":"bug"},{"name":"in-progress"}]}' \
  > "$F_REQUIRED_BAD_STATUS_NUMBER/ghdata/issue-42.json"
required_status_number="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=78903 \
  run_claim "$F_REQUIRED_BAD_STATUS_NUMBER" 42 --routine fix --apply --approve)"; required_status_code=$?
assert_eq "1" "$required_status_code" "claim: a malformed issue number still fails required native status repair"
assert_contains "$required_status_number" "not an issue or pull request number" \
  "claim: required reference validation remains a failure rather than an optional skip"
assert_not_contains "$(cat "$F_REQUIRED_BAD_STATUS_NUMBER/gh.log")" '"status": "In progress"' \
  "claim: invalid issue number reaches no native status write"
assert_not_contains "$(cat "$F_REQUIRED_BAD_STATUS_NUMBER/gh.log")" "comments" \
  "claim: invalid issue number reaches no attribution write"

F_UNSUPPORTED="$(gh_project)"
write_config "$F_UNSUPPORTED" <<'EOF'
EOF
set_claim_status_mirror "$F_UNSUPPORTED" true
write_labels "$F_UNSUPPORTED" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_PARTIAL/ghdata/issues.json" "$F_UNSUPPORTED/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_UNSUPPORTED/ghdata/issue-42.json"
unsupported_claim="$(GH_MOCK_STATUS_UNAVAILABLE=1 GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=23456 run_claim "$F_UNSUPPORTED" 42 --routine fix --apply --approve)"; unsupported_code=$?
assert_eq "0" "$unsupported_code" "claim: ignored preview status is a successful claim"
assert_contains "$unsupported_claim" "status skipped" "claim: unsupported native status is reported as a skip"
assert_contains "$unsupported_claim" "comment added" "claim: optional attribution continues when status is unavailable"
printf '{"number":42,"title":"Crash","state":"open","body":"","status":null,"labels":[{"name":"bug"},{"name":"in-progress"}]}' \
  > "$F_UNSUPPORTED/ghdata/issue-42.json"
unsupported_retry="$(GH_MOCK_STATUS_UNAVAILABLE=1 GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=23456 run_claim "$F_UNSUPPORTED" 42 --routine fix --apply --approve)"; unsupported_retry_code=$?
assert_eq "0" "$unsupported_retry_code" "claim: retry remains successful when status preview is ignored"
assert_contains "$unsupported_retry" "run comment already present" "claim: unsupported-status retry still deduplicates attribution"

F_FOREIGN="$(gh_project)"
write_config "$F_FOREIGN" <<'EOF'
EOF
set_claim_status_mirror "$F_FOREIGN" true
write_labels "$F_FOREIGN" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_PARTIAL/ghdata/issues.json" "$F_FOREIGN/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_FOREIGN/ghdata/issue-42.json"
foreign_claim="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://attacker.example GITHUB_RUN_ID=34567 run_claim "$F_FOREIGN" 42 --routine fix --apply --approve)"; foreign_code=$?
assert_eq "0" "$foreign_code" "claim: foreign Actions origin does not fail the claim"
assert_not_contains "$(cat "$F_FOREIGN/gh.log")" "$ATTRIBUTION_POST" \
  "claim: a foreign HTTPS origin never becomes a comment URL"

F_GHES_ONLY="$(gh_project)"
write_config "$F_GHES_ONLY" <<'EOF'
EOF
write_labels "$F_GHES_ONLY" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_GHES_ONLY/ghdata/issues.json"
python3 - "$F_GHES_ONLY/ghdata/issues.json" <<'PY'
import json, sys
path = sys.argv[1]
issues = json.load(open(path, encoding="utf-8"))
issues[0]["html_url"] = "https://ghe.example/fixture-owner/fixture-repo/issues/42"
json.dump(issues, open(path, "w", encoding="utf-8"))
PY
printf '{"number":42,"title":"Crash","state":"open","html_url":"https://ghe.example/fixture-owner/fixture-repo/issues/42","body":"","labels":[{"name":"bug"}]}' \
  > "$F_GHES_ONLY/ghdata/issue-42.json"
ghes_claim="$( (unset GH_HOST; GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=34569 \
  run_claim "$F_GHES_ONLY" 42 --routine fix --apply --approve) )"; ghes_code=$?
assert_eq "0" "$ghes_code" "claim: a GitHub.com Actions context on an Enterprise provider still claims successfully"
assert_not_contains "$(cat "$F_GHES_ONLY/gh.log")" "$ATTRIBUTION_POST" \
  "claim: with GH_HOST unset and a sole GHES target, attribution skips instead of assuming github.com"
assert_not_contains "$(cat "$F_GHES_ONLY/gh.log")" "--hostname github.com" \
  "claim: an Enterprise provider never receives explicitly GitHub.com-bound attribution calls"

F_MISMATCHED_REPOSITORY="$(gh_project)"
write_config "$F_MISMATCHED_REPOSITORY" <<'EOF'
EOF
write_labels "$F_MISMATCHED_REPOSITORY" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_MISMATCHED_REPOSITORY/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_MISMATCHED_REPOSITORY/ghdata/issue-42.json"
mismatched_repo="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=other-owner/other-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=34570 run_claim "$F_MISMATCHED_REPOSITORY" 42 --routine fix --apply --approve)"; mismatch_code=$?
assert_eq "0" "$mismatch_code" "claim: a mismatched Actions repository does not fail the claim"
assert_not_contains "$(cat "$F_MISMATCHED_REPOSITORY/gh.log")" "$ATTRIBUTION_POST" \
  "claim: a mismatched Actions repository never triggers attribution"

F_LABEL_FAILURE="$(gh_project)"
write_config "$F_LABEL_FAILURE" <<'EOF'
EOF
set_claim_status_mirror "$F_LABEL_FAILURE" true
write_labels "$F_LABEL_FAILURE" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_LABEL_FAILURE/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_LABEL_FAILURE/ghdata/issue-42.json"
label_failure="$(GH_MOCK_FAIL_ROUTE=issues/42/labels GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo \
  GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=34571 run_claim "$F_LABEL_FAILURE" 42 --routine fix --apply --approve)"; label_failure_code=$?
assert_eq "1" "$label_failure_code" "claim: a failed label write fails the claim"
assert_contains "$label_failure" "Resource not accessible by integration" \
  "claim: the fake provider rejects the label POST"
assert_file_contains "$F_LABEL_FAILURE/gh.log" 'POST repos/fixture-owner/fixture-repo/issues/42/labels' \
  "claim: the failed-label regression reaches the label POST"
assert_not_contains "$(cat "$F_LABEL_FAILURE/gh.log")" 'X-GitHub-Api-Version: 2026-03-10' \
  "claim: a failed label write skips native status reads and writes"
assert_not_contains "$(cat "$F_LABEL_FAILURE/gh.log")" "$ATTRIBUTION_POST" \
  "claim: a failed label write skips optional attribution"

F_NONCANONICAL_SERVER="$(gh_project)"
write_config "$F_NONCANONICAL_SERVER" <<'EOF'
EOF
write_labels "$F_NONCANONICAL_SERVER" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_NONCANONICAL_SERVER/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_NONCANONICAL_SERVER/ghdata/issue-42.json"
tabbed_server="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=$'https://git\thub.com' GITHUB_RUN_ID=34568 run_claim "$F_NONCANONICAL_SERVER" 42 --routine fix --apply --approve)"; tabbed_server_code=$?
assert_eq "0" "$tabbed_server_code" "claim: a noncanonical GitHub server URL does not fail the claim"
assert_not_contains "$(cat "$F_NONCANONICAL_SERVER/gh.log")" "$ATTRIBUTION_POST" \
  "claim: tabs inside a server URL are rejected before attribution reads"

F_UNICODE_RUN="$(gh_project)"
write_config "$F_UNICODE_RUN" <<'EOF'
EOF
write_labels "$F_UNICODE_RUN" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_CLAIM/ghdata/issues.json" "$F_UNICODE_RUN/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_UNICODE_RUN/ghdata/issue-42.json"
unicode_run="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=$'١٢٣' run_claim "$F_UNICODE_RUN" 42 --routine fix --apply --approve)"; unicode_run_code=$?
assert_eq "0" "$unicode_run_code" "claim: non-ASCII run digits do not fail the claim"
assert_not_contains "$(cat "$F_UNICODE_RUN/gh.log")" "$ATTRIBUTION_POST" \
  "claim: Unicode decimal digits are rejected as run IDs before attribution reads"

F_COMMENT_READ="$(gh_project)"
write_config "$F_COMMENT_READ" <<'EOF'
EOF
set_claim_status_mirror "$F_COMMENT_READ" true
write_labels "$F_COMMENT_READ" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_PARTIAL/ghdata/issues.json" "$F_COMMENT_READ/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_COMMENT_READ/ghdata/issue-42.json"
comment_read_failure="$(GH_MOCK_FAIL_COMMENT_READS=1 GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=35678 run_claim "$F_COMMENT_READ" 42 --routine fix --apply --approve)"; comment_read_code=$?
# The comment history holds the leases (#413), so without it the holder is
# unknown and the claim refuses before writing anything.
assert_eq "1" "$comment_read_code" "claim: unavailable comment history refuses the claim"
assert_contains "$comment_read_failure" "Comment history unavailable" \
  "claim: unavailable comment history is named as the reason"
assert_not_contains "$(cat "$F_COMMENT_READ/gh.log")" "--method" \
  "claim: unavailable comment history makes no tracker write"

F_NO_USER="$(gh_project)"
write_config "$F_NO_USER" <<'EOF'
EOF
set_claim_status_mirror "$F_NO_USER" true
write_labels "$F_NO_USER" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_PARTIAL/ghdata/issues.json" "$F_NO_USER/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_NO_USER/ghdata/issue-42.json"
no_user="$(GH_MOCK_NO_USER=1 GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=36789 run_claim "$F_NO_USER" 42 --routine fix --apply --approve)"; no_user_code=$?
# A lease is trusted by the comment's author_association, so it needs no
# identity lookup -- which a workflow's GITHUB_TOKEN cannot make.
assert_eq "0" "$no_user_code" "claim: missing authenticated identity does not fail the claim"
assert_contains "$no_user" "authenticated author unavailable" \
  "claim: missing authenticated identity skips attribution with a warning"

F_LONG_COMMENTS="$(gh_project)"
write_config "$F_LONG_COMMENTS" <<'EOF'
EOF
set_claim_status_mirror "$F_LONG_COMMENTS" true
write_labels "$F_LONG_COMMENTS" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_PARTIAL/ghdata/issues.json" "$F_LONG_COMMENTS/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_LONG_COMMENTS/ghdata/issue-42.json"
python3 -c 'import json,sys; json.dump([{"id":i,"body":"old comment","user":{"login":"someone"}} for i in range(300)], open(sys.argv[1],"w"))' \
  "$F_LONG_COMMENTS/ghdata/comments-42.json"
long_comments="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=45678 run_claim "$F_LONG_COMMENTS" 42 --routine fix --apply --approve)"; long_code=$?
assert_eq "1" "$long_code" "claim: truncated comment lookup refuses the claim -- a lease past the cut is unknowable"
assert_contains "$long_comments" "claim leases cannot all be read" "claim: incomplete comment history is named as the reason"
assert_not_contains "$(cat "$F_LONG_COMMENTS/gh.log")" '--method POST repos/fixture-owner/fixture-repo/issues/42/comments' \
  "claim: truncated comment history never risks a duplicate comment"

F_SPOOF="$(gh_project)"
write_config "$F_SPOOF" <<'EOF'
EOF
set_claim_status_mirror "$F_SPOOF" true
write_labels "$F_SPOOF" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_PARTIAL/ghdata/issues.json" "$F_SPOOF/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_SPOOF/ghdata/issue-42.json"
printf '[{"id":1,"body":"<!-- task-registry:claim run=56789 -->\\nClaimed via GitHub Actions: https://github.com/fixture-owner/fixture-repo/actions/runs/56789","user":{"login":"someone-else"}}]' \
  > "$F_SPOOF/ghdata/comments-42.json"
spoofed_comment="$(GITHUB_ACTIONS=true GITHUB_REPOSITORY=fixture-owner/fixture-repo GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=56789 run_claim "$F_SPOOF" 42 --routine fix --apply --approve)"; spoof_code=$?
assert_eq "0" "$spoof_code" "claim: a foreign-authored marker does not fail the claim"
assert_file_contains "$F_SPOOF/gh.log" 'POST repos/fixture-owner/fixture-repo/issues/42/comments' \
  "claim: only the authenticated author can deduplicate its run marker"

F_PRIVATE="$(gh_project)"
write_config "$F_PRIVATE" <<'EOF'
EOF
write_labels "$F_PRIVATE" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cp "$F_URL/ghdata/issues.json" "$F_PRIVATE/ghdata/issues.json"
printf '{"number":42,"title":"Crash","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_PRIVATE/ghdata/issue-42.json"
private_context="$(
  unset GH_HOST GITHUB_RUN_ATTEMPT GITHUB_WORKFLOW ACTIONS_ID_TOKEN_REQUEST_URL
  ORCA_SESSION_ID=orca_session_id:private GITHUB_ACTIONS=false GITHUB_SERVER_URL= GITHUB_RUN_ID= \
    GITHUB_REPOSITORY=fixture-owner/fixture-repo run_claim "$F_PRIVATE" 42 --routine fix --apply --approve
)"; private_code=$?
assert_eq "0" "$private_code" "claim: a private Orca session alone does not break the claim"
assert_file_contains "$F_PRIVATE/gh.log" 'issues/42/labels --input - {"labels": ["in-progress"]}' \
  "claim: absent mirror setting still writes the configured claim label"
assert_not_contains "$(cat "$F_PRIVATE/gh.log")" 'X-GitHub-Api-Version: 2026-03-10' \
  "claim: absent mirror setting makes no native status API reads"
assert_not_contains "$(cat "$F_PRIVATE/gh.log")" '"status": "In progress"' \
  "claim: absent mirror setting makes no native status API writes"
assert_not_contains "$(cat "$F_PRIVATE/gh.log")" "$ATTRIBUTION_POST" \
  "claim: private Orca session IDs do not create shareable comments"

claim_missing="$(run_claim "$F_CLAIM" 999 --routine fix --apply --approve)"; missing_code=$?
assert_eq "1" "$missing_code" "claim: an unknown issue exits non-zero"

F_HELD="$(gh_project)"
write_config "$F_HELD" <<'EOF'
EOF
write_labels "$F_HELD" bug enhancement design-decision simplify tech-debt documentation in-progress
cat > "$F_HELD/ghdata/issues.json" <<'EOF'
[
 {"number":51,"title":"Needs investigation","state":"open","html_url":"https://github.com/o/r/issues/51",
  "labels":[{"name":"bug"},{"name":"needs-investigation"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":52,"title":"Claimed then held","state":"open","html_url":"https://github.com/o/r/issues/52",
  "labels":[{"name":"bug"},{"name":"in-progress"},{"name":"needs-investigation"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":53,"title":"Held after selection","state":"open","html_url":"https://github.com/o/r/issues/53",
  "labels":[{"name":"bug"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}
]
EOF
for number in 51 52 53; do
  printf '{"number":%s,"title":"Held","body":"","labels":[{"name":"bug"},{"name":"needs-investigation"}]}' "$number" \
    > "$F_HELD/ghdata/issue-$number.json"
done
held_claim="$(run_claim "$F_HELD" 51 --routine fix --apply --approve)"; held_claim_code=$?
assert_eq "1" "$held_claim_code" "AC3: explicit claim refuses an escalated task"
assert_contains "$held_claim" "human investigation" \
  "AC3: claim explains that a human must re-triage the held issue"
held_claimed="$(run_claim "$F_HELD" 52 --routine fix --apply --approve)"; held_claimed_code=$?
assert_eq "1" "$held_claimed_code" \
  "AC3: escalation is checked before already-claimed idempotence"
assert_file_not_matches "$F_HELD/gh.log" "--method" \
  "AC4: refusing held claims makes no tracker mutation"
fresh_hold="$(run_claim "$F_HELD" 53 --routine fix --apply --approve)"; fresh_hold_code=$?
assert_eq "1" "$fresh_hold_code" \
  "AC3: claim's exact-target read sees a hold added after the selection snapshot"
assert_contains "$fresh_hold" "human investigation" \
  "AC3: the authoritative readback prevents stale selection from bypassing the hold"
printf '{"number":53,"title":"Re-triaged","body":"","labels":[{"name":"bug"}]}' \
  > "$F_HELD/ghdata/issue-53.json"
resumed_claim="$(run_claim "$F_HELD" 53 --routine fix --apply --approve)"; resumed_claim_code=$?
assert_eq "0" "$resumed_claim_code" \
  "AC8: explicit human removal of hold and stale claim permits later claiming"

F_NO_HOLD_LABEL="$(gh_project)"
write_config "$F_NO_HOLD_LABEL" <<'EOF'
EOF
write_labels "$F_NO_HOLD_LABEL" bug enhancement design-decision simplify tech-debt documentation in-progress
"$PY" - "$F_NO_HOLD_LABEL/ghdata/labels.json" <<'PY'
import json, pathlib, sys
path = pathlib.Path(sys.argv[1])
path.write_text(json.dumps([x for x in json.loads(path.read_text()) if x["name"] != "needs-investigation"]))
PY
missing_hold="$(run_selectors "$F_NO_HOLD_LABEL")"; missing_hold_code=$?
assert_eq "1" "$missing_hold_code" "AC11: missing escalation label stops consumers"
assert_contains "$missing_hold" "needs-investigation" \
  "AC11: the rollout prerequisite names the missing escalation label"

# `select` IS routine start. A vocabulary gap must halt it, not quietly under-select:
# the missing label makes the pool empty, and an empty pool is a normal day.
F_SEL_GAP="$(gh_project)"
write_config "$F_SEL_GAP" <<'EOF'
EOF
write_labels "$F_SEL_GAP" bug enhancement design-decision now next in-progress
fixture_copy task-registry/issues-empty.json "$F_SEL_GAP/ghdata/issues.json"
gap_out="$(run_select "$F_SEL_GAP" --routine fix)"; gap_code=$?
assert_eq "1" "$gap_code" \
  "AC12: select REFUSES when a configured selector label is absent upstream"
assert_contains "$gap_out" "tech-debt" "AC12: select's refusal names the missing label"
assert_not_contains "$gap_out" "nothing to claim" \
  "AC12: a vocabulary gap never masquerades as an empty backlog"

# The in-flight exclusion and the stranded backstop are read off each
# candidate's REST timeline (specs/github-rest-in-sandboxes.md, AC6): any open
# cross-referencing pull request excludes; with none open, a merged PR of this
# repository whose body closes the issue by keyword strands it unless a human
# reopened it; an issue that merely mentions the candidate counts for nothing.
F_LINK="$(gh_project)"
write_config "$F_LINK" <<'EOF'
EOF
write_labels "$F_LINK" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cat > "$F_LINK/ghdata/issues.json" <<'EOF'
[
 {"number":21,"title":"Open PR mentions it","state":"open","html_url":"https://github.com/o/r/issues/21",
  "labels":[{"name":"bug"},{"name":"now"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":22,"title":"Only settled PRs","state":"open","html_url":"https://github.com/o/r/issues/22",
  "labels":[{"name":"bug"},{"name":"next"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":23,"title":"Merge left it open","state":"open","html_url":"https://github.com/o/r/issues/23",
  "labels":[{"name":"bug"},{"name":"now"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":24,"title":"Reopened after the merge","state":"open","state_reason":"reopened","html_url":"https://github.com/o/r/issues/24",
  "labels":[{"name":"bug"},{"name":"next"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":25,"title":"An issue mentions it","state":"open","html_url":"https://github.com/o/r/issues/25",
  "labels":[{"name":"bug"},{"name":"next"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":28,"title":"Another routine's issue","state":"open","html_url":"https://github.com/o/r/issues/28",
  "labels":[{"name":"enhancement"},{"name":"now"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""},
 {"number":29,"title":"Already claimed","state":"open","html_url":"https://github.com/o/r/issues/29",
  "labels":[{"name":"bug"},{"name":"now"},{"name":"in-progress"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}
]
EOF
"$PY" - "$F_LINK/ghdata" <<'LINK_PY'
import io, json, os, sys
HERE = "https://api.github.com/repos/fixture-owner/fixture-repo"
ELSEWHERE = "https://api.github.com/repos/other-owner/other-repo"


def pull(number, state, body, merged=False, repo=HERE):
    return {"event": "cross-referenced", "source": {"type": "issue", "issue": {
        "number": number, "state": state, "body": body, "repository_url": repo,
        "pull_request": {"merged_at": "2026-08-02T00:00:00Z" if merged else None}}}}


def issue(number, body):
    return {"event": "cross-referenced", "source": {"type": "issue", "issue": {
        "number": number, "state": "open", "body": body, "repository_url": HERE}}}


timelines = {
    # mentions only, no closing keyword -- open, so it still excludes (R2)
    21: [pull(210, "open", "See #21 for context")],
    # merged without a keyword and closed unmerged: nothing in flight, nothing stranded
    22: [pull(220, "closed", "Related to #22", merged=True), pull(221, "closed", "Closes #22"),
         {"event": "labeled", "label": {"name": "bug"}}],
    # merged in this repository with a closing keyword naming it, nothing open
    23: [pull(230, "closed", "Fixes #23 by rewriting the loader", merged=True)],
    # the same, but a human reopened the issue since
    24: [pull(240, "closed", "Resolves: #24", merged=True)],
    # an issue (no pull_request key) and a merged PR elsewhere that closes it
    25: [issue(250, "Closes #25"), pull(251, "closed", "Closes fixture-owner/fixture-repo#25", merged=True, repo=ELSEWHERE)],
    # another routine's issue, whose open PR select must never read, and a
    # claimed one, whose open PR keeps it out however its claim stands
    28: [pull(280, "open", "Fixes #28")],
    29: [pull(290, "open", "Fixes #29")],
}
for number, events in timelines.items():
    io.open(os.path.join(sys.argv[1], f"timeline-{number}.json"), "w", encoding="utf-8", newline="\n").write(json.dumps(events))
LINK_PY
link_out="$(run_select "$F_LINK" --routine fix)"; link_code=$?
assert_eq "0" "$link_code" "AC6: select with timeline-read candidates exits 0"
assert_not_contains "$link_out" "candidate:     21 —" \
  "AC6: a cross-reference from an open PR excludes the candidate, keyword or not"
assert_contains "$link_out" "candidate:     22 —" \
  "AC6: merged-without-keyword and closed-unmerged references keep the candidate"
assert_contains "$link_out" "stranded:      #23 — #230 merged and left it open; close it with \`task-registry closes '#230' --apply --approve\`" \
  "AC6: a merged PR of this repository whose body closes the issue strands it"
assert_not_contains "$link_out" "candidate:     23 —" "AC6: a stranded issue is never the candidate"
assert_not_contains "$link_out" "stranded:      #24" \
  "AC6: an issue reopened after its PR merged is not stranded"
assert_not_contains "$link_out" "stranded:      #25" \
  "AC6: a merged PR in another repository strands nothing -- closes cannot reach it"
assert_contains "$link_out" "remaining:     2 other candidate(s)" \
  "AC6: the pool is #22, #24 (reopened) and #25 (mentioned by an issue, closed elsewhere)"
assert_contains "$link_out" "checked:       6 candidate(s) for linked pull requests" \
  "AC6: select reports how many candidates it read the timeline for -- a claimed issue included, since its claim may have lapsed"
assert_file_contains "$F_LINK/gh.log" "api repos/fixture-owner/fixture-repo/issues/21/timeline?per_page=100&page=1" \
  "AC6: linked-PR state is read from the REST timeline, paged"
assert_file_not_matches "$F_LINK/gh.log" "issues/28/timeline" \
  "AC6 (Decision 7): the timeline is read after the kind filter -- another routine's issue costs nothing"
assert_file_not_matches "$F_LINK/gh.log" "issues/29/comments" \
  "AC6: a claimed issue with an open PR is out on the PR alone -- its leases are never read"
assert_file_not_matches "$F_LINK/gh.log" "graphql" "AC6: no GraphQL anywhere"

# A timeline past the read cap leaves the state unknown. Proceeding would
# re-pick an issue that may be under review, so select refuses and names it.
F_CAP="$(gh_project)"
write_config "$F_CAP" <<'EOF'
EOF
write_labels "$F_CAP" bug enhancement design-decision simplify tech-debt documentation now next in-progress
cat > "$F_CAP/ghdata/issues.json" <<'EOF'
[
 {"number":26,"title":"Noisy issue","state":"open","html_url":"https://github.com/o/r/issues/26",
  "labels":[{"name":"bug"},{"name":"now"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}
]
EOF
"$PY" - "$F_CAP/ghdata/timeline-26.json" <<'CAP_PY'
import io, json, sys
events = [{"event": "labeled", "label": {"name": "bug"}} for _ in range(300)]
io.open(sys.argv[1], "w", encoding="utf-8", newline="\n").write(json.dumps(events))
CAP_PY
cap_out="$(run_select "$F_CAP" --routine fix)"; cap_code=$?
assert_eq "1" "$cap_code" "AC6: select REFUSES when a candidate's timeline exceeds the read cap"
assert_contains "$cap_out" "#26" "AC6: the refusal names the issue whose state is unknown"
assert_contains "$cap_out" "linked pull request state" "AC6: the refusal says what could not be read"
assert_not_contains "$cap_out" "candidate:" "AC6: no candidate is offered while a state is unknown"
assert_not_contains "$cap_out" "gh >= " "AC6: the refusal no longer cites a gh version"

# #192: a declared blocker that is not done keeps a task out of the pick. An
# unattended routine that claims it spends the run, finds the blocker, and
# stops. Only `depends-on` excludes -- an open `parent` is an epic still being
# worked -- and a blocker that resolves to no task is never read as done.
# The local provider runs everywhere; the GitHub half (PKB #91's shape) needs
# the gh mock, which Windows cannot reach from Python (#129), so Linux CI is
# its authority.
write_dep_task() {
  local dir="$1" id="$2" status="$3" priority="$4" labels="$5" meta="$6" prose="${7:-}"
  mkdir -p "$dir/tasks/details"
  { printf '# %s\n\n' "$id"
    printf '<!-- task-registry:begin -->\n'
    printf '<!-- Managed by /task-registry. Edit the fields, not the markers. -->\n'
    printf 'task-id: %s\nkind: task\n' "$id"
    [ -z "$meta" ] || printf '%s\n' "$meta"
    printf '<!-- task-registry:end -->\n\n'
    printf -- '- status: %s\n- priority: %s\n- labels: %s\n' "$status" "$priority" "$labels"
    [ -z "$prose" ] || printf '\n%s\n' "$prose"
  } > "$dir/tasks/details/$id.md"
}
F_DEP="$(gh_project)"
fixture_copy task-registry/task-tracking-local.md "$F_DEP/docs/task-tracking.md"
write_dep_task "$F_DEP" blocker-open   open high enhancement ""
write_dep_task "$F_DEP" blocker-done   done high bug ""
write_dep_task "$F_DEP" epic-open      open high design-decision ""
write_dep_task "$F_DEP" waits-on-open  open high bug "depends-on: blocker-open"
write_dep_task "$F_DEP" waits-on-mixed open high bug "depends-on: blocker-done, blocker-open"
write_dep_task "$F_DEP" waits-on-ghost open high bug "depends-on: no-such-task"
write_dep_task "$F_DEP" prose-blocked  open high bug "" "Blocked by #83 landing first."
write_dep_task "$F_DEP" waits-on-done  open medium bug "depends-on: blocker-done"
write_dep_task "$F_DEP" child-of-epic  open low bug "parent: epic-open"
dep_out="$( cd "$F_DEP" && "$PY" "$CLI" select --repo "$F_DEP" --routine fix 2>&1 )"; dep_code=$?
assert_eq "0" "$dep_code" "#192: select with blocked tasks in the pool exits 0"
assert_contains "$dep_out" "blocked:       waits-on-open by blocker-open — not done yet" \
  "#192: a task whose depends-on blocker is open is reported as blocked by it"
assert_contains "$dep_out" "blocked:       waits-on-mixed by blocker-open — not done yet" \
  "#192: one open blocker among done ones still blocks, and is the one named"
assert_not_contains "$dep_out" "waits-on-mixed by blocker-done" \
  "#192: a done blocker is never reported as blocking"
assert_contains "$dep_out" "blocked:       waits-on-ghost by no-such-task — resolves to no task" \
  "#192 (decision 3): an unresolvable blocker excludes and is reported, never read as satisfied"
assert_contains "$dep_out" "unparsed:      prose-blocked names #83 as a dependency in prose" \
  "#192 (decision 2): a prose-only dependency is reported as unparsed"
assert_contains "$dep_out" "candidate:     waits-on-done —" \
  "#192: a task whose every blocker is done is selectable, ranked by priority as before"
assert_contains "$dep_out" "remaining:     1 other candidate(s)" \
  "#192: an open parent alone does not exclude (decision 1) -- child-of-epic stays in the pool"
for excluded in waits-on-open waits-on-mixed waits-on-ghost prose-blocked; do
  assert_not_contains "$dep_out" "candidate:     $excluded —" "#192: $excluded is never the candidate"
done
for kept in waits-on-done child-of-epic; do
  assert_not_contains "$dep_out" "blocked:       $kept " "#192: $kept is never reported as blocked"
  assert_not_contains "$dep_out" "unparsed:      $kept " "#192: $kept is never reported as unparsed"
done

# PKB #91: `Parent: #83` written only as prose, with #83 open. Nothing machine-
# readable declared it, so the selector claimed #91 and the run stopped on #83.
F_PKB="$(gh_project)"
write_config "$F_PKB" <<'EOF'
EOF
write_labels "$F_PKB" bug enhancement design-decision simplify tech-debt documentation now next in-progress
"$PY" - "$F_PKB/ghdata/issues.json" <<'PKB_PY'
import io, json, sys
BLOCK = "<!-- task-registry:begin -->\ntask-id: {id}\nkind: task\n{meta}\n<!-- task-registry:end -->"


def issue(number, title, labels, body="", state="open"):
    return {"number": number, "title": title, "state": state,
            "html_url": f"https://github.com/o/r/issues/{number}",
            "labels": [{"name": name} for name in labels], "assignees": [],
            "created_at": "2026-08-01T00:00:00Z", "updated_at": "2026-08-01T00:00:00Z", "body": body}


issues = [
    issue(83, "The parent that lands first", ["enhancement", "now"]),
    issue(84, "A finished prerequisite", ["bug"], state="closed"),
    issue(91, "PKB 91 shape", ["bug", "now"], "Parent: #83\n\nShip once the parent lands."),
    issue(92, "Prose names a closed issue", ["bug", "next"], "Depends on #84."),
    issue(93, "Metadata names an open issue", ["bug", "now"], BLOCK.format(id="t93", meta="depends-on: #83")),
    issue(94, "Quoted, not declared", ["bug"], "The old `Parent: #83` line was a typo."),
    issue(95, "Child of an open epic", ["bug", "now"], BLOCK.format(id="t95", meta="parent: #83")),
    issue(96, "Bare number names a closed issue", ["bug"], BLOCK.format(id="t96", meta="depends-on: 84")),
    issue(97, "Blocker in another repository", ["bug", "now"],
          BLOCK.format(id="t97", meta="depends-on: https://github.com/elsewhere/repo/issues/5")),
]
io.open(sys.argv[1], "w", encoding="utf-8", newline="\n").write(json.dumps(issues))
PKB_PY
pkb_out="$(run_select "$F_PKB" --routine fix)"; pkb_code=$?
assert_eq "0" "$pkb_code" "#192: select over the PKB #91 fixture exits 0"
assert_contains "$pkb_out" "unparsed:      #91 names #83 as a dependency in prose" \
  "#192 (decision 2): PKB #91 -- a prose Parent: line naming an open issue is reported as unparsed"
assert_not_contains "$pkb_out" "candidate:     91 —" "#192: PKB #91 is never the candidate"
assert_contains "$pkb_out" "blocked:       #93 by #83 — not done yet" \
  "#192: a depends-on: #N metadata reference resolves to the issue and blocks while it is open"
assert_contains "$pkb_out" "candidate:     95 —" \
  "#192 (decision 1): parent: metadata naming an open epic does not exclude its child"
assert_contains "$pkb_out" "blocked:       #97 by https://github.com/elsewhere/repo/issues/5 — resolves to no task" \
  "#192 (decision 3): a blocker the provider refuses to resolve (another repository) excludes and is reported"
assert_contains "$pkb_out" "remaining:     3 other candidate(s)" \
  "#192: #92 (prose names a closed issue), #94 (code span) and #96 (bare-number blocker, closed) stay selectable"
for kept in 92 94 95 96; do
  assert_not_contains "$pkb_out" "blocked:       #$kept " "#192: #$kept is never reported as blocked"
  assert_not_contains "$pkb_out" "unparsed:      #$kept " "#192: #$kept is never reported as unparsed"
done

# #97: GitHub's native sub-issue parent and blocked-by links, read off the REST
# record (`parent_issue_url`, `issue_dependencies_summary`). Only an issue the
# summary counts blockers for costs a `dependencies/blocked_by` call; only an
# open blocker holds the issue; a native parent wins over `parent:` metadata.
F_NATIVE="$(gh_project)"
write_config "$F_NATIVE" <<'EOF'
EOF
write_labels "$F_NATIVE" bug enhancement design-decision simplify tech-debt documentation now next in-progress
"$PY" - "$F_NATIVE/ghdata" <<'NATIVE_PY'
import io, json, os, sys
API = "https://api.github.com/repos/fixture-owner/fixture-repo/issues/"
BLOCK = "<!-- task-registry:begin -->\ntask-id: {id}\nkind: task\n{meta}\n<!-- task-registry:end -->"


def issue(number, title, labels, body="", state="open", parent=None, blockers=0):
    return {"number": number, "title": title, "state": state, "url": API + str(number),
            "html_url": f"https://github.com/fixture-owner/fixture-repo/issues/{number}",
            "labels": [{"name": name} for name in labels], "assignees": [],
            "created_at": "2026-08-01T00:00:00Z", "updated_at": "2026-08-01T00:00:00Z", "body": body,
            "parent_issue_url": API + str(parent) if parent else None,
            "issue_dependencies_summary": {"blocked_by": blockers, "blocking": 0,
                                           "total_blocked_by": blockers, "total_blocking": 0}}


issues = [
    issue(83, "Open blocker", ["enhancement"]),
    issue(84, "Closed blocker", ["enhancement"], state="closed"),
    issue(120, "Natively blocked", ["bug", "now"], blockers=2),
    issue(121, "Blocked only by a closed issue", ["bug", "now"], blockers=1),
    issue(122, "Sub-issue of an open epic", ["bug", "next"], parent=83,
          body=BLOCK.format(id="t122", meta="parent: stale-epic")),
    issue(123, "No links at all", ["bug"]),
    issue(124, "Blocked from another repository", ["bug", "now"], blockers=1),
]


def write(name, payload):
    io.open(os.path.join(sys.argv[1], name), "w", encoding="utf-8").write(json.dumps(payload))


write("issues.json", issues)
write("issue-122.json", issues[4])
write("blocked-by-120.json", [issues[0], issues[1]])
write("blocked-by-121.json", [issues[1]])
write("blocked-by-124.json", [{"number": 5, "state": "open",
                               "url": "https://api.github.com/repos/elsewhere/repo/issues/5"}])
NATIVE_PY
native_out="$(run_select "$F_NATIVE" --routine fix)"; native_code=$?
assert_eq "0" "$native_code" "#97: select over native links exits 0"
assert_contains "$native_out" "blocked:       #120 by #83 — not done yet" \
  "#97: an open native blocked-by link holds the issue and names the blocker"
assert_not_contains "$native_out" "by #84" "#97: a closed native blocker blocks nothing"
assert_contains "$native_out" "blocked:       #124 by https://github.com/elsewhere/repo/issues/5 — resolves to no task" \
  "#97: an open native blocker in another repository is named by its URL and holds the issue"
assert_not_contains "$native_out" "blocked:       #121 " "#97: an issue blocked only by a closed issue stays selectable"
assert_not_contains "$native_out" "blocked:       #122 " "#97: a native parent blocks nothing"
assert_not_contains "$native_out" "not on this GitHub" "#97: records carrying the native fields note no degradation"
assert_file_contains "$F_NATIVE/gh.log" "issues/120/dependencies/blocked_by" \
  "#97: an issue whose summary counts blockers has them listed"
assert_file_not_matches "$F_NATIVE/gh.log" "issues/123/dependencies" \
  "#97: an issue with no counted blocker costs no dependency call"
native_show="$(cd "$F_NATIVE" && PATH="$F_NATIVE/bin:$PATH" GH_MOCK_DIR="$F_NATIVE/ghdata" \
  GH_MOCK_LOG="$F_NATIVE/gh.log" "$PY" "$CLI" show '#122' --repo "$F_NATIVE" 2>&1)"
assert_contains "$native_show" "  parent:   #83" "#97: show prints the native parent, which wins over parent: metadata"
cp "$F_NATIVE/ghdata/blocked-by-121.json" "$F_NATIVE/ghdata/blocked-by-120.json"
released_out="$(run_select "$F_NATIVE" --routine fix)"
assert_not_contains "$released_out" "blocked:       #120 " "#97: closing the last open native blocker releases the issue"
# A REST record without the native fields (an older Enterprise Server) reads
# metadata only, and the run says so.
assert_contains "$pkb_out" "blocked:       #93 by #83" "#97: metadata depends-on still blocks where the native fields are missing"
pkb_show="$(cd "$F_PKB" && PATH="$F_PKB/bin:$PATH" GH_MOCK_DIR="$F_PKB/ghdata" \
  GH_MOCK_LOG="$F_PKB/gh.log" "$PY" "$CLI" show '#93' --repo "$F_PKB" 2>&1)"
assert_contains "$pkb_show" "native sub-issue and blocked-by links are not on this GitHub's issue records" \
  "#97: records without the native fields degrade to metadata, and the run says so"

# A task no provider scanned for prose dependencies is refused, never read as
# clean: that reading is exactly how PKB #91 reached the candidate line.
unscanned_out="$("$PY" - <<'PY' 2>&1
from registry.model import Task, TaskModelError
from registry.routines import select_candidates
try:
    select_candidates([Task(id="raw", title="Built without a provider")], [], lambda ref: None)
except TaskModelError as exc:
    print("refused:", exc)
else:
    print("selected")
PY
)"
assert_contains "$unscanned_out" "refused: task raw: its body was never scanned for prose dependencies" \
  "#192: select_candidates refuses a task whose body was never scanned for prose dependencies"

# The prose rules, provider-free so they hold on every platform: every reference
# counts once, code and the registry block declare nothing, and one open
# reference among closed ones still holds the task.
prose_out="$("$PY" - <<'PY' 2>&1
from registry.model import ExternalRef, prose_dependencies, task_from_metadata
from registry.routines import select_candidates

BLOCK = "<!-- task-registry:begin -->\ntask-id: t{n}\nkind: task\n{meta}\n<!-- task-registry:end -->"
print("multi:", prose_dependencies("Depends on #84 and blocked by #83. Parent: #84"))
print("code:", prose_dependencies("```\nParent: #83\n```\nInline `Blocked by #85` too."))
print("block:", prose_dependencies(BLOCK.format(n=9, meta="parent: #83")))


def issue(n, body="", status="open"):
    return task_from_metadata(title=f"issue {n}", body=body, status=status,
                              external=ExternalRef("github", str(n), ""), fallback_id=f"t{n}")


def resolve(ref):
    number = ref.lstrip("#")
    return ExternalRef("github", number, "") if number.isdigit() else None


tasks = [issue(83), issue(84, status="done"),
         issue(1, "Depends on #84 and blocked by #83."), issue(2, "Depends on #84."),
         issue(3, "```\nParent: #83\n```")]
selection = select_candidates(tasks[2:], tasks, resolve)
print("held:", sorted((b.task.external.id, b.reference, b.reason) for b in selection.blockers))
print("candidates:", [task.external.id for task in selection.candidates])
PY
)"
assert_contains "$prose_out" "multi: ('#84', '#83')" \
  "#192: prose_dependencies reads every reference, first mention first, each once"
assert_contains "$prose_out" "code: ()" \
  "#192: a reference inside a fenced block or an inline code span declares nothing"
assert_contains "$prose_out" "block: ()" \
  "#192: the registry block's parent: line is metadata, never prose"
assert_contains "$prose_out" "held: [('1', '#83', 'unparsed')]" \
  "#192: one open prose reference holds the task, a closed one beside it does not"
assert_contains "$prose_out" "candidates: ['2', '3']" \
  "#192: prose naming only a closed task, or quoted in code, stays selectable"

# An unknown routine name is a configuration error, not an empty result.
bad_out="$(run_select "$F_SEL" --routine nonesuch)"; bad_code=$?
assert_eq "2" "$bad_code" "select: an unknown routine name exits non-zero"
assert_contains "$bad_out" "nonesuch" "select: the refusal names the unknown routine"

# A producer is not unknown -- it is the wrong direction. The message must say so,
# or an operator scheduling `select --routine janitor` reads "unknown" and adds a
# selector for it, which the load-time refusal above then rejects.
wf_sel_out="$(run_select "$F_SEL" --routine workflow)"; wf_sel_code=$?
assert_eq "2" "$wf_sel_code" "AC2: select --routine workflow exits 2 -- workflow files, it does not select"
assert_contains "$wf_sel_out" "producer" "AC2: the workflow refusal names 'producer'"
prod_sel_out="$(run_select "$F_SEL" --routine janitor)"; prod_sel_code=$?
assert_eq "2" "$prod_sel_code" "AC2: select --routine janitor exits 2"
assert_contains "$prod_sel_out" "producer" "AC2: select's refusal names 'producer'"
assert_not_contains "$prod_sel_out" "unknown routine" \
  "AC2: select does not call a producer unknown"

# ============================================================================
# 7. The template documents what it ships
# ============================================================================
for tree in .agents; do
  tmpl="$tree/skills/task-registry/templates/task-tracking.md"
  assert_file_contains "$tmpl" "[routines]" \
    "AC12: $tree template documents the [routines] section"
  assert_file_contains "$tmpl" "[routines.selectors]" \
    "AC12: $tree template documents the [routines.selectors] section"
  assert_file_contains "$tmpl" "claim_label" \
    "AC12: $tree template documents the claim label"
  assert_file_contains "$tmpl" "mirror_claim_status = true" \
    "claim status mirroring is documented as an explicit opt-in"
  assert_file_contains "$tmpl" "escalation_label" \
    "AC13: $tree template documents the investigation hold label"
  assert_file_contains "$tmpl" "kind_precedence" \
    "AC12: $tree template documents the precedence order"
  # The chain's labels must appear under [routines.selectors] -- and must NOT
  # appear as `= task` under [labels.kind], which is the publish-path trap.
  selectors_block="$(awk '/^\[routines.selectors\]/{f=1;next} f&&/^\[/{exit} f' "$tmpl")"
  assert_contains "$selectors_block" "tech-debt" \
    "AC12: $tree template ships tech-debt as a routine selector"
  assert_contains "$selectors_block" "documentation" \
    "AC12: $tree template ships documentation as a routine selector"
  assert_contains "$selectors_block" "simplify = simplify" \
    "make-it-simpler AC14: $tree template ships simplify as a routine selector"
  # Directives only -- the section's own warning comment quotes `tech-debt = task`
  # as the thing not to do, and a raw grep cannot tell advice from configuration.
  kind_block="$(awk '/^\[labels.kind\]/{f=1;next} f&&/^\[/{exit} f' "$tmpl" \
    | grep -v '^;' | grep -v '^$')"
  assert_not_contains "$kind_block" "= task" \
    "AC12: $tree template maps no label to \`task\` — that stamps every published task"
done

# ============================================================================
# 7. `workflow <ref>` — R2, the manual half of the contract
# ============================================================================
# `select` answers "what should this routine do next"; nothing answered "I am
# looking at issue N, what runs?" `select_routine` has always known, but it is
# wired only as a FILTER and returns a bare None for five distinct situations —
# no kind label, an unknown label, a claimed issue, a routine that exists, and a
# routine that is deferred. Collapsed into one None they are indistinguishable,
# and a nightly wrapper cannot tell "nothing to do" from "this tool is broken".
#
# So both channels are pinned for every outcome: the words a human reads AND the
# exit code a wrapper branches on. Exit 1 is "what you asked about does not
# exist"; exit 2 is "this tool is misconfigured".

run_workflow() {
  local d="$1"; shift
  ( cd "$d" && PATH="$d/bin:$PATH" GH_MOCK_DIR="$d/ghdata" GH_MOCK_LOG="$d/gh.log" \
      "$PY" "$CLI" workflow "$@" --repo "$d" 2>&1 )
}

# -- outcome 1: a routine owns it --------------------------------------------
wf_fix_out="$(run_workflow "$F_SEL" 11)"; wf_fix_code=$?
assert_eq "0" "$wf_fix_code" "workflow: an issue a routine owns exits 0"
assert_contains "$wf_fix_out" "routine:" "workflow: the routine is labelled in the output"
assert_contains "$wf_fix_out" "fix" "workflow: #11 (bug) resolves to the fix routine"
assert_contains "$wf_fix_out" "/debug -> /quality-gate -> /wrap-up-session" \
  "AC1: the skill chain is printed, not just the routine name"
assert_contains "$wf_fix_out" "bug" "workflow: the label that won precedence is named"

wf_plan_out="$(run_workflow "$F_SEL" 14)"; wf_plan_code=$?
assert_eq "0" "$wf_plan_code" "workflow: a design-decision issue exits 0"
assert_contains "$wf_plan_out" "plan" "workflow: #14 resolves to the plan routine"
assert_contains "$wf_plan_out" "/plan -> /wrap-up-session" \
  "AC1: plan's chain is its own, not a shared default"

# -- outcome 2: resolves to the deferred `build` routine ----------------------
# Reachable only by configuration: `build` ships no selector, because a selector
# for a routine nobody runs would let a deferred capability fail a live gate.
F_BUILD="$(gh_project)"
write_config "$F_BUILD" <<'EOF'
[routines]
kind_precedence = bug, design-decision, enhancement, documentation, tech-debt, question
[routines.selectors]
fix = bug, tech-debt
plan = design-decision
improve = enhancement, documentation
build = question
EOF
write_labels "$F_BUILD" bug design-decision enhancement documentation tech-debt question in-progress
cat > "$F_BUILD/ghdata/issues.json" <<'EOF'
[{"number":20,"title":"Ship the thing","state":"open","html_url":"https://github.com/o/r/issues/20",
  "labels":[{"name":"question"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}]
EOF
wf_build_out="$(run_workflow "$F_BUILD" 20)"; wf_build_code=$?
assert_eq "0" "$wf_build_code" \
  "AC2: a deferred routine is an ANSWER, not a failure — it exits 0"
assert_contains "$wf_build_out" "/build -> /quality-gate -> /wrap-up-session" \
  "AC2: the deferred routine's chain is still printed"
assert_contains "$wf_build_out" "deferred" \
  "AC2: the output says build is deferred rather than presenting it as runnable"
assert_contains "$wf_build_out" "#98" \
  "AC2: the deferral names the issue tracking it, so the reader can check the status"

# -- outcome 3: no kind label ------------------------------------------------
wf_untriaged_out="$(run_workflow "$F_SEL" 15)"; wf_untriaged_code=$?
assert_eq "0" "$wf_untriaged_code" \
  "AC2: an untriaged issue is a real answer — 'nobody owns it' exits 0"
assert_contains "$wf_untriaged_out" "no kind label" \
  "AC2: the untriaged outcome says WHY no routine matched"
assert_contains "$wf_untriaged_out" "design-decision" \
  "AC2: the untriaged outcome names the labels that WOULD route it"
assert_not_contains "$wf_untriaged_out" "chain:" \
  "AC2: an untriaged issue prints no chain — the five Nones stay distinct"

# -- outcome 4: already claimed ----------------------------------------------
wf_claimed_out="$(run_workflow "$F_SEL" 12)"; wf_claimed_code=$?
assert_eq "0" "$wf_claimed_code" \
  "AC2: an in-flight issue is a real answer and exits 0"
# Scoped to the `status:` line. `fix` and `in-progress` both appear elsewhere in
# a routed report — in `routine:` and in the chain — so an unscoped needle stays
# green with the whole status line deleted, which is the line under test.
wf_claimed_status="$(printf '%s\n' "$wf_claimed_out" | grep '^status:' || true)"
assert_contains "$wf_claimed_status" "in-progress" \
  "AC2: the in-flight outcome names the claim label it found"
assert_contains "$wf_claimed_status" "fix" \
  "AC2: the in-flight outcome names the CLAIMANT — which routine holds it"
assert_not_contains "$wf_claimed_out" "no kind label" \
  "AC2: a claimed issue is not reported as untriaged — #12 carries bug"

wf_held_out="$(run_workflow "$F_HELD" 51)"; wf_held_code=$?
assert_eq "1" "$wf_held_code" "AC3: workflow gives no runnable chain for an escalation"
assert_contains "$wf_held_out" "ESCALATED" "AC3: workflow names the held state"
assert_contains "$wf_held_out" "human investigation" \
  "AC8: workflow requires explicit human re-triage to resume"
assert_not_contains "$wf_held_out" "chain:" \
  "AC3: workflow never prints a runnable chain for a held issue"

# Project exclusions apply to the bulk selector and both single-issue commands.
F_EXCLUDED="$(gh_project)"
write_labels "$F_EXCLUDED" bug enhancement design-decision simplify tech-debt documentation now next in-progress Parked Paused
cp "$F_SEL/ghdata/timeline-13.json" "$F_EXCLUDED/ghdata/timeline-13.json"
cp "$F_SEL/ghdata/comments-12.json" "$F_EXCLUDED/ghdata/comments-12.json"
sed '/"number":11,/,/"body":""/ s/"name":"now"}/"name":"now"},{"name":"Parked"}/' \
  "$F_SEL/ghdata/issues.json" > "$F_EXCLUDED/ghdata/issues.json"
printf '{"number":11,"title":"Urgent crash","state":"open","body":"","labels":[{"name":"bug"},{"name":"Parked"}]}' \
  > "$F_EXCLUDED/ghdata/issue-11.json"
# The issue gained Paused after the backlog snapshot used by select.
printf '{"number":10,"title":"Crash on load","state":"open","body":"","labels":[{"name":"bug"},{"name":"Paused"}]}' \
  > "$F_EXCLUDED/ghdata/issue-10.json"

write_config "$F_EXCLUDED" <<'EOF'
[routines]
exclude_labels = nowhere, parked
    paused
EOF
excluded_pick="$(run_select "$F_EXCLUDED" --routine fix)"; excluded_pick_code=$?
assert_eq "0" "$excluded_pick_code" "select: routine exclusions are ordinary eligibility filters"
assert_contains "$excluded_pick" "candidate:     10 —" \
  "select: skip the higher-priority issue with a case-insensitively matched exclusion"
excluded_workflow="$(run_workflow "$F_EXCLUDED" 11)"; excluded_workflow_code=$?
assert_eq "1" "$excluded_workflow_code" "workflow: an excluded issue is unrunnable"
assert_contains "$excluded_workflow" "exclude_labels" "workflow: report the exclusion setting"
assert_not_contains "$excluded_workflow" "chain:" "workflow: an excluded issue has no runnable chain"
excluded_report="$F_EXCLUDED/excluded-claim.txt"
excluded_claim="$(claim_cli "$F_EXCLUDED" 10 --routine fix --apply --approve --report "$excluded_report" \
  2> "$F_EXCLUDED/excluded-claim.stderr")"; excluded_claim_code=$?
assert_eq "1" "$excluded_claim_code" "claim: read the exact issue and refuse a matching exclusion"
excluded_refusal="task-registry: refusing to claim 10 — label 'paused' matches [routines] exclude_labels."
assert_eq "$excluded_refusal" "$excluded_claim" "claim: the lookup refusal goes to stdout"
assert_file_exists "$excluded_report" "claim: the lookup refusal creates the requested report"
assert_file_contains "$excluded_report" "$excluded_refusal" "claim: the lookup report contains the refusal"
assert_eq "" "$(cat "$F_EXCLUDED/excluded-claim.stderr")" "claim: the lookup refusal leaves stderr empty"
assert_file_not_matches "$F_EXCLUDED/gh.log" "--method" "claim: an exclusion makes no tracker mutation"

for setting in '' 'exclude_labels ='; do
  write_config "$F_EXCLUDED" <<EOF
[routines]
$setting
EOF
  default_pick="$(run_select "$F_EXCLUDED" --routine fix)"
  assert_contains "$default_pick" "candidate:     11 —" "select: missing or blank exclusion preserves ranking"
  default_workflow="$(run_workflow "$F_EXCLUDED" 11)"; default_workflow_code=$?
  assert_eq "0" "$default_workflow_code" "workflow: missing or blank exclusion preserves routing"
  assert_contains "$default_workflow" "chain:" "workflow: missing or blank exclusion returns the chain"
  default_claim="$(run_claim "$F_EXCLUDED" 11 --routine fix)"
  assert_contains "$default_claim" "dry-run is the default, pass --apply" \
    "claim: missing or blank exclusion reaches the ordinary dry-run response"
done

# Claim reads the issue again before writing its metadata and claim label.
write_config "$F_EXCLUDED" <<'EOF'
[routines]
exclude_labels = parked
EOF
printf '{"number":16,"title":"New exclusion","state":"open","body":"","labels":[{"name":"bug"}]}' \
  > "$F_EXCLUDED/ghdata/issue-16.json"
printf '{"number":16,"title":"New exclusion","state":"open","body":"","labels":[{"name":"bug"},{"name":"Parked"}]}' \
  > "$F_EXCLUDED/ghdata/issue-16-after-read.json"
late_report="$F_EXCLUDED/late-exclusion.txt"
late_exclusion="$(claim_cli "$F_EXCLUDED" 16 --routine fix --apply --approve --report "$late_report" \
  2> "$F_EXCLUDED/late-exclusion.stderr")"; late_exclusion_code=$?
assert_eq "1" "$late_exclusion_code" "claim: a new exclusion on the pre-write issue read refuses the claim"
late_refusal="task-registry: refusing to claim 16 — label 'parked' matches [routines] exclude_labels."
assert_eq "$late_refusal" "$late_exclusion" "claim: the pre-write refusal goes to stdout"
assert_file_exists "$late_report" "claim: the pre-write refusal creates the requested report"
assert_file_contains "$late_report" "$late_refusal" "claim: the pre-write report contains the refusal"
assert_eq "" "$(cat "$F_EXCLUDED/late-exclusion.stderr")" "claim: the pre-write refusal leaves stderr empty"
assert_file_not_matches "$F_EXCLUDED/gh.log" "--method.*issues/16" \
  "claim: a new exclusion prevents both metadata and label writes"

write_config "$F_EXCLUDED" <<'EOF'
[routines]
exclude_labels = 50% deferred
EOF
printf '{"number":17,"title":"Percent label","state":"open","body":"","labels":[{"name":"bug"},{"name":"50%% Deferred"}]}' \
  > "$F_EXCLUDED/ghdata/issue-17.json"
percent_workflow="$(run_workflow "$F_EXCLUDED" 17)"; percent_workflow_code=$?
assert_eq "1" "$percent_workflow_code" "workflow: a literal percent label is an ordinary exclusion"
assert_contains "$percent_workflow" "label '50% deferred' matches [routines] exclude_labels" \
  "workflow: the refusal names the literal exclusion label"
assert_not_contains "$percent_workflow" "Traceback" "workflow: literal percent configuration does not crash"

# -- outcome 5: unknown reference, exit 1 ------------------------------------
wf_missing_out="$(run_workflow "$F_SEL" 4242)"; wf_missing_code=$?
assert_eq "1" "$wf_missing_code" \
  "AC2: an issue that does not exist exits 1 — 'what you asked about is absent'"
assert_contains "$wf_missing_out" "4242" \
  "AC2: the refusal names the reference that did not resolve"

# The reference an issue is WRITTEN as, everywhere else in this repo, is `#11`.
# `workflow` compared the raw argument against `external.id`, which holds the
# bare number, so the form every human and every markdown link uses refused an
# issue that exists. `resolve_reference` has always known how to parse it.
wf_hash_out="$(run_workflow "$F_SEL" '#11')"; wf_hash_code=$?
assert_eq "0" "$wf_hash_code" \
  "workflow: the '#11' form resolves — the same issue as the bare 11"
assert_eq "$wf_fix_out" "$wf_hash_out" \
  "workflow: '#11' and '11' are the same issue, so they get the same answer"

# -- outcome 5b: a CLOSED issue is not a live one ----------------------------
# A closed issue keeps its kind label, so every selector still matches it and
# the report reads as a runnable routine. An unattended caller acting on that
# starts work on something already finished.
F_WF_CLOSED="$(gh_project)"
write_config "$F_WF_CLOSED" <<'EOF'
EOF
write_labels "$F_WF_CLOSED" bug design-decision enhancement documentation simplify tech-debt now next in-progress
cat > "$F_WF_CLOSED/ghdata/issues.json" <<'EOF'
[{"number":31,"title":"Long since fixed","state":"CLOSED","html_url":"https://github.com/o/r/issues/31",
  "labels":[{"name":"bug"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}]
EOF
wf_closed_out="$(run_workflow "$F_WF_CLOSED" 31)"; wf_closed_code=$?
assert_eq "1" "$wf_closed_code" \
  "workflow: a closed issue exits non-zero — there is no routine to start"
assert_not_contains "$wf_closed_out" "chain:" \
  "workflow: a closed issue is not handed a skill chain to run"
assert_contains "$wf_closed_out" "task-registry: 31 is " \
  "workflow: the closed-issue refusal names the issue"

# The same issue REOPENED must route. Without this pair the assertion above
# passes for an implementation that refuses every issue in this fixture.
cat > "$F_WF_CLOSED/ghdata/issues.json" <<'EOF'
[{"number":31,"title":"Long since fixed","state":"open","html_url":"https://github.com/o/r/issues/31",
  "labels":[{"name":"bug"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}]
EOF
wf_reopened_out="$(run_workflow "$F_WF_CLOSED" 31)"; wf_reopened_code=$?
assert_eq "0" "$wf_reopened_code" \
  "workflow: the SAME issue reopened routes — the guard reads state, not the fixture"
assert_contains "$wf_reopened_out" "chain:" \
  "workflow: the reopened issue is handed its chain"

# -- an outage is not a misconfiguration -------------------------------------
# Both used to exit 2, the code a nightly wrapper pages a human on. A tracker
# that did not answer needs a retry, and no file edit would fix it.
F_WF_OUTAGE="$(gh_project)"
write_config "$F_WF_OUTAGE" <<'EOF'
EOF
rm -f "$F_WF_OUTAGE/ghdata/labels.json"   # `gh label list` now fails like an outage
cat > "$F_WF_OUTAGE/ghdata/issues.json" <<'EOF'
[{"number":32,"title":"Crash","state":"open","html_url":"https://github.com/o/r/issues/32",
  "labels":[{"name":"bug"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}]
EOF
wf_outage_out="$(run_workflow "$F_WF_OUTAGE" 32)"; wf_outage_code=$?
assert_eq "1" "$wf_outage_code" \
  "workflow: a tracker that did not answer exits 1, NOT the 2 a wrapper pages on"
assert_contains "$wf_outage_out" "COULD NOT RUN" \
  "workflow: the outage says the check could not run, not that it passed"

# -- a repository with more than 500 issues and pull requests -----------------
# Issues and pull requests share one REST listing, so a busy repository passes
# 500 entries long before it has 500 issues. Selection has to read to the last
# page, drop the pull requests, and still honour exclude_labels on what is past
# the old cut. Entries 1-650 are filler (every third one a pull request, half of
# them closed); the real candidates sit past entry 600.
F_BIG="$(gh_project)"
write_labels "$F_BIG" bug enhancement design-decision simplify tech-debt documentation now next in-progress Parked
"$PY" - "$F_BIG/ghdata" <<'BIG_PY'
import io, json, os, sys

def entry(number, labels, state="open", pull=False):
    item = {
        "number": number, "title": "Item %d" % number, "state": state, "body": "",
        "html_url": "https://github.com/o/r/issues/%d" % number,
        "labels": [{"name": name} for name in labels], "assignees": [],
        "created_at": "2026-08-01T00:00:00Z", "updated_at": "2026-08-01T00:00:00Z",
    }
    if pull:
        item["pull_request"] = {"url": "https://api.github.com/repos/o/r/pulls/%d" % number}
    return item

def write(name, payload):
    io.open(os.path.join(sys.argv[1], name), "w", encoding="utf-8", newline="\n").write(json.dumps(payload))

items = [
    entry(number, ["enhancement"], "closed" if number % 2 else "open", number % 3 == 0)
    for number in range(1, 651)
]
# Past the old 500 cut: an excluded top-priority issue, the real winner, and two
# pull requests that carry fix labels and must never be picked.
by_number = {
    601: ["bug", "now", "Parked"],
    611: ["bug", "next"],
    621: ["bug", "now"],
    633: ["bug", "now"],
}
for number, labels in by_number.items():
    items[number - 1] = entry(number, labels, pull=number in (621, 633))
write("issues.json", items)
write("issue-601.json", entry(601, by_number[601]))
write("issue-611.json", entry(611, by_number[611]))
BIG_PY
write_config "$F_BIG" <<'EOF'
[routines]
exclude_labels = parked
EOF
big_pick="$(run_select "$F_BIG" --routine fix)"; big_pick_code=$?
assert_eq "0" "$big_pick_code" "select: a repository past 500 issues and pull requests is not refused"
assert_not_contains "$big_pick" "truncated" "select: a long listing is not reported as truncated"
assert_contains "$big_pick" "candidate:     611 —" \
  "select: the winner past the old cut is found; the excluded issue and the pull requests are not"
assert_contains "$big_pick" "remaining:     0 other candidate(s)" \
  "select: the pool holds exactly the one issue the kind filter and exclusion leave"
assert_contains "$(cat "$F_BIG/gh.log")" "per_page=100&page=7" \
  "select: the listing is read to its last page (650 entries end on a short page 7)"
assert_not_contains "$(cat "$F_BIG/gh.log")" "per_page=100&page=8" \
  "select: a short last page ends the listing"
big_workflow="$(run_workflow "$F_BIG" 601)"; big_workflow_code=$?
assert_eq "1" "$big_workflow_code" "workflow: exclude_labels still stops an issue on a large repository"
assert_contains "$big_workflow" "exclude_labels" "workflow: the large-repository refusal names the exclusion"
big_claim="$(claim_cli "$F_BIG" 601 --routine fix --apply --approve 2>&1)"; big_claim_code=$?
assert_eq "1" "$big_claim_code" "claim: exclude_labels still refuses an issue on a large repository"
assert_contains "$big_claim" "matches [routines] exclude_labels" "claim: the large-repository refusal names the exclusion"
big_ok="$(run_workflow "$F_BIG" 611)"; big_ok_code=$?
assert_eq "0" "$big_ok_code" "workflow: a single issue past the old cut still resolves"

# The same repository with the listing cut short by a failing page: select
# refuses and names the cause instead of choosing from the pages it did read.
big_cut="$(GH_MOCK_FAIL_ISSUE_PAGE=5 run_select "$F_BIG" --routine fix)"; big_cut_code=$?
assert_eq "1" "$big_cut_code" "select: a listing cut short by a failing page is refused"
assert_contains "$big_cut" "could not complete the issue listing" \
  "select: the refusal names the incomplete listing"
assert_not_contains "$big_cut" "candidate:" "select: no candidate is chosen from a partial pool"

# -- a page that succeeds with incomplete data must not shorten the pool ------
# GitHub's own continuation metadata (the Link header) drives the traversal, so a
# page 2 that is blank, bare, empty or short while a next link was advertised,
# or that has lost its prev link, is refused. #1 is eligible and sits before the
# fault; #640 outranks it and sits after it, so a shortened pool picks the wrong
# issue. Each fault runs through select, the stable-ID workflow scan and upsert.
F_FAULT="$(gh_project)"
write_labels "$F_FAULT" bug enhancement design-decision simplify tech-debt documentation now next in-progress Parked
"$PY" - "$F_BIG/ghdata/issues.json" "$F_FAULT/ghdata/issues.json" <<'FAULT_PY'
import io, json, sys

items = json.load(io.open(sys.argv[1], encoding="utf-8"))
def labelled(number, names, body=""):
    item = dict(items[number - 1])
    item["labels"] = [{"name": name} for name in names]
    item["body"] = body
    items[number - 1] = item
labelled(1, ["bug", "next"])
labelled(640, ["bug", "now"],
         "<!-- task-registry:begin -->\ntask-id: fault.later\nkind: bug\n<!-- task-registry:end -->")
io.open(sys.argv[2], "w", encoding="utf-8", newline="\n").write(json.dumps(items))
FAULT_PY
write_config "$F_FAULT" <<'EOF'
[routines]
exclude_labels = parked
EOF
upsert_cli() {
  ( cd "$F_FAULT" && PATH="$F_FAULT/bin:$PATH" GH_MOCK_DIR="$F_FAULT/ghdata" GH_MOCK_LOG="$F_FAULT/gh.log" \
      "$PY" "$CLI" upsert fault.later --title Probe --approve --repo "$F_FAULT" 2>&1 )
}
fault_pick="$(run_select "$F_FAULT" --routine fix)"; fault_pick_code=$?
assert_contains "$fault_pick" "candidate:     640 —" "fault: with a whole listing the later, higher-priority issue wins"
assert_contains "$(run_workflow "$F_FAULT" fault.later)" "issue:    640" \
  "fault: with a whole listing the stable-ID scan finds the later issue"
assert_contains "$(upsert_cli)" "would update fault.later" "fault: with a whole listing upsert finds the existing issue"
for fault in blank bare-empty linked-empty linked-short no-prev; do
  fault_out="$(GH_MOCK_ISSUE_PAGE2=$fault run_select "$F_FAULT" --routine fix)"; fault_code=$?
  assert_eq "1" "$fault_code" "select: a page 2 that is $fault and exits 0 is refused"
  assert_contains "$fault_out" "could not complete the issue listing" "select: the $fault refusal names the incomplete listing"
  assert_not_contains "$fault_out" "candidate:" "select: a $fault page 2 never yields a candidate from the shortened pool"
  fault_wf="$(GH_MOCK_ISSUE_PAGE2=$fault run_workflow "$F_FAULT" fault.later)"; fault_wf_code=$?
  assert_eq "1" "$fault_wf_code" "workflow: a $fault page 2 refuses the stable-ID scan"
  assert_not_contains "$fault_wf" "no backlog task carries that id" "workflow: a $fault page 2 is not a confirmed miss"
  fault_up="$(GH_MOCK_ISSUE_PAGE2=$fault upsert_cli)"; fault_up_code=$?
  assert_eq "1" "$fault_up_code" "upsert: a $fault page 2 refuses instead of planning a write"
  assert_not_contains "$fault_up" "would create" "upsert: a $fault page 2 never plans a duplicate"
done

# The continuation is bound to this repository's issue listing and must parse:
# another repository, other filters, a bare `rel=next` or an unparsable header
# is refused instead of followed; a bare `rel=next` is parsed, not dropped.
for links in other-repo other-filter unparsable numeric-switch; do
  links_out="$(GH_MOCK_ISSUE_LINKS=$links run_select "$F_FAULT" --routine fix)"; links_code=$?
  assert_eq "1" "$links_code" "select: a $links continuation is refused"
  assert_contains "$links_out" "could not complete the issue listing" "select: the $links refusal names the incomplete listing"
  assert_not_contains "$links_out" "candidate:" "select: a $links continuation never yields a candidate"
done
unquoted_out="$(GH_MOCK_ISSUE_LINKS=unquoted run_select "$F_FAULT" --routine fix)"; unquoted_code=$?
assert_eq "0" "$unquoted_code" "select: a bare rel=next is parsed and followed"
assert_contains "$unquoted_out" "candidate:     640 —" "select: the bare rel=next listing is read whole"
numeric_out="$(GH_MOCK_ISSUE_LINKS=numeric run_select "$F_FAULT" --routine fix)"; numeric_code=$?
assert_eq "0" "$numeric_code" "select: GitHub's numeric repository form with an opaque cursor is followed"
assert_contains "$numeric_out" "candidate:     640 —" "select: the numeric form reads the whole listing"

# `show` reports a failed read as a failed read, never as a confirmed miss.
show_cli() {
  ( cd "$F_FAULT" && PATH="$F_FAULT/bin:$PATH" GH_MOCK_DIR="$F_FAULT/ghdata" GH_MOCK_LOG="$F_FAULT/gh.log" \
      "$PY" "$CLI" show fault.later --repo "$F_FAULT" 2>&1 )
}
show_ok="$(show_cli)"; show_ok_code=$?
assert_eq "0" "$show_ok_code" "show: with a whole listing the stable id resolves"
show_cut="$(GH_MOCK_ISSUE_PAGE2=blank show_cli)"; show_cut_code=$?
assert_eq "1" "$show_cut_code" "show: a blank page 2 exits non-zero"
assert_contains "$show_cut" "the provider read failed" "show: the failure is named as a failed read"
assert_contains "$show_cut" "without a 200 header block" "show: the read failure's cause is printed"
assert_not_contains "$show_cut" "no task with reference" "show: a failed read is not a confirmed miss"

# A listing that never ends reaches the runaway guard, which raises at the
# provider boundary: upsert cannot plan a create from the pages it did read.
endless_up="$(GH_MOCK_ISSUE_ENDLESS=1 upsert_cli)"; endless_up_code=$?
assert_eq "1" "$endless_up_code" "upsert: a listing past the runaway guard refuses"
assert_contains "$endless_up" "runaway guard" "upsert: the refusal names the runaway guard"
assert_not_contains "$endless_up" "would create" "upsert: the guard never plans a duplicate"

# -- a truncated read must not be reported as 'no such task' -----------------
# The scan fallback reads the whole backlog. A page that fails mid-listing
# leaves the pool partial, and a miss in a partial pool is indistinguishable
# from an absent task, so it has to be refused rather than searched.
F_WF_TRUNC="$(gh_project)"
write_config "$F_WF_TRUNC" <<'EOF'
EOF
write_labels "$F_WF_TRUNC" bug design-decision enhancement documentation simplify tech-debt now next in-progress
"$PY" - "$F_WF_TRUNC/ghdata/issues.json" <<'TRUNC_PY'
import io, json, sys
issues = [
    {"number": n, "title": "Filler %d" % n, "state": "open",
     "html_url": "https://github.com/o/r/issues/%d" % n,
     "labels": [{"name": "bug"}], "assignees": [],
     "created_at": "2026-08-01T00:00:00Z", "updated_at": "2026-08-01T00:00:00Z",
     "body": ""}
    for n in range(1, 501)
]
io.open(sys.argv[1], "w", encoding="utf-8", newline="\n").write(json.dumps(issues))
TRUNC_PY
# A local-style id, so the provider cannot resolve it and the scan runs.
wf_trunc_out="$(GH_MOCK_FAIL_ISSUE_PAGE=3 run_workflow "$F_WF_TRUNC" T-9)"; wf_trunc_code=$?
assert_eq "1" "$wf_trunc_code" \
  "workflow: a truncated backlog read exits non-zero rather than guessing"
assert_contains "$wf_trunc_out" "could not complete the issue listing" \
  "workflow: the refusal says the pool was partial — not that the task is absent"
assert_not_contains "$wf_trunc_out" "no backlog task carries that id" \
  "workflow: a partial read is NOT reported as a confirmed absence"

# Under the page limit the same scan answers normally, so the assertion above
# is pinned on truncation rather than on the id being unresolvable.
"$PY" - "$F_WF_TRUNC/ghdata/issues.json" <<'SHORT_PY'
import io, json, sys
io.open(sys.argv[1], "w", encoding="utf-8", newline="\n").write(json.dumps([
    {"number": 1, "title": "Filler", "state": "open",
     "html_url": "https://github.com/o/r/issues/1",
     "labels": [{"name": "bug"}], "assignees": [],
     "created_at": "2026-08-01T00:00:00Z", "updated_at": "2026-08-01T00:00:00Z",
     "body": ""}]))
SHORT_PY
wf_short_out="$(run_workflow "$F_WF_TRUNC" T-9)"; wf_short_code=$?
assert_eq "1" "$wf_short_code" "workflow: an id nothing carries still exits 1"
assert_contains "$wf_short_out" "no backlog task carries that id" \
  "workflow: an untruncated miss IS a confirmed absence, and says so"

# -- outcome 6: config fault, exit 2 -----------------------------------------
# Distinct from exit 1 on purpose: a wrapper retries a missing issue and pages a
# human for a broken configuration. Sharing a code makes both the wrong response.
F_WF_BADCFG="$(gh_project)"
write_config "$F_WF_BADCFG" <<'EOF'
[routines]
kind_precedence = bug
[routines.selectors]
fix = bug
improve = bug
EOF
write_labels "$F_WF_BADCFG" bug in-progress
wf_badcfg_out="$(run_workflow "$F_WF_BADCFG" 11)"; wf_badcfg_code=$?
assert_eq "2" "$wf_badcfg_code" \
  "AC2: a misconfigured tool exits 2, NOT 1 — it is not an absent issue"
assert_contains "$wf_badcfg_out" "bug" \
  "AC2: the configuration refusal names the contested label"

# -- outcome 6b: upstream label fault, exit 2 --------------------------------
# A selector label the tracker never created makes every routine find nothing
# and exit 0. That silent halt is the one this check exists to make loud.
F_WF_GAP="$(gh_project)"
write_config "$F_WF_GAP" <<'EOF'
EOF
write_labels "$F_WF_GAP" bug design-decision enhancement documentation now next in-progress
cat > "$F_WF_GAP/ghdata/issues.json" <<'EOF'
[{"number":30,"title":"Crash","state":"open","html_url":"https://github.com/o/r/issues/30",
  "labels":[{"name":"bug"}],"assignees":[],
  "created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}]
EOF
wf_gap_out="$(run_workflow "$F_WF_GAP" 30)"; wf_gap_code=$?
assert_eq "2" "$wf_gap_code" \
  "AC2/AC6: a selector label missing upstream is a misconfiguration — exit 2"
assert_contains "$wf_gap_out" "tech-debt" \
  "AC2/AC6: the refusal names the label the tracker does not have"

# -- AC13: exactly one required argument -------------------------------------
wf_noarg_out="$(run_workflow "$F_SEL")"; wf_noarg_code=$?
assert_eq "2" "$wf_noarg_code" "AC13: workflow with no reference is a usage error"
assert_contains "$wf_noarg_out" "workflow" \
  "AC13: the usage error names the command that needs the argument"

wf_help="$( "$PY" "$CLI" --help 2>&1 )"
assert_contains "$wf_help" "workflow" \
  "AC13: workflow is a documented command, not an undocumented back door"

# `--help` is not where an agent finds a command; the skill is. A command in one
# and not the other is a command nothing reaches.
for tree in .agents; do
  wf_skill="$REPO/$tree/skills/task-registry/SKILL.md"
  assert_file_matches "$wf_skill" '^argument-hint:.*workflow' \
    "AC13: $tree/task-registry offers workflow in its argument-hint"
  assert_file_matches "$wf_skill" '^\| `workflow` \|' \
    "AC13: $tree/task-registry lists workflow in the command table"
  # The legend says `2` is a usage error, and workflow also exits 2 for a config
  # or upstream-label fault. Stating one and meaning both is how a wrapper learns
  # to page on the wrong thing.
  assert_file_contains "$wf_skill" "A nightly wrapper pages on" \
    "AC2: $tree/task-registry says which exit code a scheduler should page on"
done


# ============================================================================
# 8. AC3 — R3 needs a TOTAL order, and issue number is the only intrinsic one
# ============================================================================
# Precedence selects the ROUTINE; it cannot order candidates within one, because
# they all carry the same label. Without a tie-break a scheduled run picks
# whatever `gh issue list` happened to return that night.
#
# `by_priority` did tie-break, on `task.id` — which for a GitHub issue is a
# TITLE-DERIVED SLUG: `_to_task` passes `fallback_id=""`, so `task_from_metadata`
# falls through to `slugify_id(title)`. That is deterministic but not intrinsic:
# editing one issue's title reshuffles the whole backlog. The three fixtures
# below are built so slug order and number order DISAGREE, which is what makes
# these assertions able to fail.

# The extra label is built BEFORE the printf rather than with `${3:+...}`: the
# replacement text contains a `}` of its own, which closes the expansion early
# and emits `{"name":"bug"}}` — malformed JSON the provider rejects.
order_issue() {  # <number> <title> [extra-label]
  local extra=""
  if [ -n "${3:-}" ]; then extra=",{\"name\":\"$3\"}"; fi
  printf '{"number":%s,"title":"%s","state":"open","html_url":"https://github.com/o/r/issues/%s","labels":[{"name":"bug"}%s],"assignees":[],"created_at":"2026-08-01T00:00:00Z","updated_at":"2026-08-01T00:00:00Z","body":""}' \
    "$1" "$2" "$1" "$extra"
}

new_order_fixture() {  # writes issues from stdin-ordered args
  local d; d="$(gh_project)"
  write_config "$d" <<'EOF'
EOF
  write_labels "$d" bug enhancement design-decision simplify tech-debt documentation now next in-progress
  printf '%s' "$1" > "$d/ghdata/issues.json"
  printf '%s' "$d"
}

# Slug order is apple(41) < mango(42) < zebra(40); number order is 40 < 41 < 42.
# A head of 40 can only come from the number.
F_ORDER="$(new_order_fixture "[$(order_issue 40 'Zebra fails'),$(order_issue 41 'Apple fails'),$(order_issue 42 'Mango fails')]")"
order_out="$(run_select "$F_ORDER" --routine fix)"; order_code=$?
assert_eq "0" "$order_code" "AC3: an ordered pool selects successfully"
assert_contains "$order_out" "candidate:     40 —" \
  "AC3: equal priority ties break on ASCENDING ISSUE NUMBER, not the title slug"
assert_not_contains "$order_out" "candidate:     41 —" \
  "AC3: the alphabetically-first title does not win — that was the slug behaviour"

# Same three issues, provider returning them in a different order. A total order
# is a property of the key, not of the read.
F_SHUFFLED="$(new_order_fixture "[$(order_issue 42 'Mango fails'),$(order_issue 40 'Zebra fails'),$(order_issue 41 'Apple fails')]")"
shuffled_out="$(run_select "$F_SHUFFLED" --routine fix)"
assert_contains "$shuffled_out" "candidate:     40 —" \
  "AC3: a shuffled provider response yields the same head"

# Two runs on an unchanged backlog return the same issue.
rerun_out="$(run_select "$F_ORDER" --routine fix)"
assert_eq "$(printf '%s' "$order_out" | grep '^candidate:')" \
          "$(printf '%s' "$rerun_out" | grep '^candidate:')" \
  "AC3: two runs on an unchanged backlog return the same issue"

# The property the slug tie-break did NOT have: renaming an issue must not
# reorder the backlog. Identical numbers, one title changed.
F_RETITLED="$(new_order_fixture "[$(order_issue 40 'Zebra fails'),$(order_issue 41 'Aardvark fails'),$(order_issue 42 'Mango fails')]")"
retitled_out="$(run_select "$F_RETITLED" --routine fix)"
assert_contains "$retitled_out" "candidate:     40 —" \
  "AC3: editing an issue title does not reshuffle the queue"

# Rank still dominates the number: `now` on the HIGHEST number still wins.
F_RANKED="$(new_order_fixture "[$(order_issue 40 'Zebra fails'),$(order_issue 41 'Apple fails'),$(order_issue 42 'Mango fails' now)]")"
ranked_out="$(run_select "$F_RANKED" --routine fix)"
assert_contains "$ranked_out" "candidate:     42 —" \
  "AC3: priority rank outranks the number — now (#42) beats unset (#40)"

# A task with no numeric external id sorts last rather than crashing the sort.
# The local provider has no issue numbers at all, so this is its whole world.
mixed_head="$("$PY" - <<'PYEOF'
from registry.model import ExternalRef, Task, by_priority

# Ids chosen so ALPHABETICAL order (aaa, mmm, zzz) is the exact reverse of the
# intended one. Sorting by id alone — the behaviour being replaced — cannot
# produce the expected line.
# Input order is mmm, zzz, aaa — deliberately NOT the expected output order.
# `sorted` is stable, so leaving the two unnumbered tasks in input order would
# also print the expected line if the final `task.id` tie-break were dropped.
tasks = [
    Task(id="mmm", title="Mmm", external=ExternalRef("github", "not-a-number", "u")),
    Task(id="zzz", title="Zzz", external=ExternalRef("github", "7", "u")),
    Task(id="aaa", title="Aaa", external=None),
]
print(",".join(task.id for task in sorted(tasks, key=by_priority)))
PYEOF
)"
assert_eq "zzz,aaa,mmm" "$mixed_head" \
  "AC3: an unnumbered task sorts after every numbered one, by id — no crash, no ambiguity"


finish
