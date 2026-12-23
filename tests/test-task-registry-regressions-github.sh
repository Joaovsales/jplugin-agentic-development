#!/bin/bash
# tests/test-task-registry-regressions-github.sh — contract tests for the provider-agnostic task registry:
# regressions of the GitHub provider, the migration and the CLI.
#
# One of the contract files of the provider-agnostic task registry, split from the
# former tests/test-task-registry.sh at its section seams (specs/test-suite-aposd.md
# D4). Every piece declares the same artefact path, so tests/affected.sh selects all of
# them on a change under the registry. Each section is a case:
# TEST_CASE='<glob>' bash tests/test-task-registry-regressions-github.sh runs only the cases whose name matches.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SKILL="$REPO/.agents/skills/task-registry"
py_module .agents/skills/task-registry/scripts SCRIPTS
CLI="$SCRIPTS/task-registry.py"

PY="$TEST_PYTHON"   # resolved once in tests/lib.sh

# A project directory with the layout every scenario expects; registry_repo
# is the same inside a git repository, for scenarios that resolve their
# repository from `origin`.
registry_project() {
  local d
  d="$(fixture_dir)"
  mkdir -p "$d/tasks" "$d/specs" "$d/docs"
  printf '%s' "$d"
}
registry_repo() {
  local d
  d="$(fixture_repo)"
  mkdir -p "$d/tasks" "$d/specs" "$d/docs"
  printf '%s' "$d"
}

# Run the CLI the way a skill does.
reg() { "$PY" "$CLI" "$@"; }

# --- shared fixture content --------------------------------------------------
# The seed lives under tests/fixtures/task-registry/; these helpers only place it.

write_index() {
  fixture_copy task-registry/todo.md "$1/tasks/todo.md"
}

# The shared GitHub config plus the `[status]` stanza this file adds to it.
write_github_config() {
  fixture_copy task-registry/task-tracking-status.md "$1/docs/task-tracking.md"
}

# The gh mock first on PATH, with the shared labels and issues. The issue list
# also returns pull requests, marked by a `pull_request` key -- #45 is one,
# carrying a managed block so that a provider that fails to drop it would
# surface a fourth task.
install_gh_mock() {
  local d="$1"
  mkdir -p "$d/bin" "$d/ghdata"
  fixture_copy task-registry/gh "$d/bin/gh"
  chmod +x "$d/bin/gh"
  fixture_copy task-registry/labels.json "$d/ghdata/labels.json"
  fixture_copy task-registry/issues.json "$d/ghdata/issues.json"
  fixture_copy task-registry/issue-42.json "$d/ghdata/issue-42.json"
  fixture_copy task-registry/next-number "$d/ghdata/next-number"
}

# Extend the shared label vocabulary of a fixture with more names.
add_labels() {
  local f="$1/ghdata/labels.json" name
  shift
  for name in "$@"; do sed -i "s/\]\$/,{\"name\":\"$name\"}]/" "$f"; done
}

git_init_github_remote() {
  git -C "$1" remote add origin https://github.com/fixture-owner/fixture-repo.git
}

# The GitHub fixture of test-task-registry-providers.sh § 7: the index, the GitHub
# configuration, the gh mock and a remote.
F_GH="$(registry_repo)"
write_index "$F_GH"
write_github_config "$F_GH"
install_gh_mock "$F_GH"
git_init_github_remote "$F_GH"
# A local row deliberately sharing issue #44's title, with a different id and no
# link: if anything ever matches on title, this row silently disappears.
printf -- '- [ ] Decide on dither strategy <!-- task-id: local.dither-note --> — different task, same words\n' \
  >> "$F_GH/tasks/todo.md"

MIGRATE="$REPO/scripts/migrate-task-registry.py"

# --- github: argv hardening, label creation, truncation ----------------------
if begin_case "12. github: argv hardening, label creation, truncation"; then
gh_reg="$(cd "$F_GH" && PATH="$F_GH/bin:$PATH" GH_MOCK_DIR="$F_GH/ghdata" \
  GH_MOCK_LOG="$F_GH/gh-reg.log" "$PY" - <<'EOF'
from registry.config import load_config
from registry.model import ExternalRef, Task
from registry.providers import build_provider
from registry.providers.base import ProviderError, WriteGate

config = load_config(".")
provider = build_provider("github", config, WriteGate(apply=True, require_approval=False))
try:
    provider.get_task(ExternalRef("github", "--body-file=/etc/passwd", ""))
    print("crafted-ref=accepted")
except ProviderError as exc:
    print("crafted-ref-refused=" + str(exc))

# A legitimate number still round-trips — and the mock refuses any positional
# that did not arrive after a `--`, so this call also pins the separator.
fetched = provider.get_task(ExternalRef("github", "42", ""))
print("legit-ref=" + fetched.id)

# An unmapped label is reported and dropped while creation is off.
provider.create_task(Task(id="lbl.one", title="Needs a new label", labels=("brand-new-label",)))
print("creation-off=" + str(any("allow_label_creation is off" in n for n in provider.limitations)))
EOF
)"
assert_contains "$gh_reg" "crafted-ref-refused=github:" \
  "GitHub: a reference that is not an issue number never reaches gh"
assert_contains "$gh_reg" "legit-ref=" \
  "GitHub: a legitimate issue number is still fetched after the guard"
assert_contains "$gh_reg" "creation-off=True" \
  "GitHub: an unknown label is reported and omitted while creation is off"
assert_contains "$(cat "$F_GH/gh-reg.log")" "api repos/fixture-owner/fixture-repo/issues/42" \
  "GitHub: one issue is read through the REST issues route, the number in the path"
assert_contains "$(cat "$F_GH/gh-reg.log")" 'api --method POST repos/fixture-owner/fixture-repo/issues --input - {"body":' \
  "GitHub (AC3): an issue is created through POST /issues, the payload on stdin"
assert_not_contains "$(grep -- '--method POST' "$F_GH/gh-reg.log")" "brand-new-label" \
  "GitHub (AC7): an unknown label is filtered before the write reaches the API"

# A listing is complete when GitHub advertises no next page, not when a count is
# reached: exactly 500 issues is a whole repository, read in five requests with
# no sixth. A page that fails mid-listing leaves the pool partial, and `select`
# refuses rather than claim from it.
F_PAGE="$(registry_project)"
write_index "$F_PAGE"
write_github_config "$F_PAGE"
install_gh_mock "$F_PAGE"
add_labels "$F_PAGE" in-progress needs-investigation
"$PY" - "$F_PAGE/ghdata/issues.json" <<'PY'
import io, json, sys
issues = [
    {"number": n, "title": f"Issue {n}", "state": "open", "body": "",
     "html_url": f"https://github.com/fixture-owner/fixture-repo/issues/{n}",
     "labels": [{"name": "enhancement"}], "assignees": [],
     "created_at": "2026-08-01T00:00:00Z", "updated_at": "2026-08-01T00:00:00Z"}
    for n in range(1, 501)
]
io.open(sys.argv[1], "w", encoding="utf-8", newline="\n").write(json.dumps(issues))
PY
page_out="$(cd "$F_PAGE" && PATH="$F_PAGE/bin:$PATH" GH_MOCK_DIR="$F_PAGE/ghdata" \
  GH_MOCK_LOG="$F_PAGE/gh.log" GH_MOCK_FAIL_ISSUE_PAGE=4 reg select --routine fix --repo "$F_PAGE" 2>&1)"; page_code=$?
assert_eq "1" "$page_code" \
  "GitHub (AC5): a listing cut short by a failing page makes select refuse"
assert_contains "$page_out" "could not complete the issue listing" \
  "GitHub (AC5): the refusal says the listing was not completed"
assert_contains "$(cat "$F_PAGE/gh.log")" "issues?state=all&per_page=100&page=1" \
  "GitHub (AC5): the issue list is paged from page 1, 100 per page"
assert_not_contains "$(cat "$F_PAGE/gh.log")" "page=5" \
  "GitHub (AC5): the read stops at the failing page instead of paging past it"
page_whole="$(cd "$F_PAGE" && PATH="$F_PAGE/bin:$PATH" GH_MOCK_DIR="$F_PAGE/ghdata" \
  GH_MOCK_LOG="$F_PAGE/gh-whole.log" reg select --routine fix --repo "$F_PAGE" 2>&1)"; page_whole_code=$?
assert_eq "0" "$page_whole_code" "GitHub (AC5): exactly 500 issues is a whole repository and select succeeds"
assert_contains "$page_whole" "candidate:     none" "GitHub (AC5): the whole 500-issue listing is read and answered"
assert_contains "$(cat "$F_PAGE/gh-whole.log")" "per_page=100&page=5" \
  "GitHub (AC5): the fifth and last page is read"
assert_not_contains "$(cat "$F_PAGE/gh-whole.log")" "page=6" \
  "GitHub (AC5): a full last page with no next link ends the listing without another read"
page_fifth="$(cd "$F_PAGE" && PATH="$F_PAGE/bin:$PATH" GH_MOCK_DIR="$F_PAGE/ghdata" \
  GH_MOCK_LOG="$F_PAGE/gh-fifth.log" GH_MOCK_FAIL_ISSUE_PAGE=5 reg select --routine fix --repo "$F_PAGE" 2>&1)"; page_fifth_code=$?
assert_eq "1" "$page_fifth_code" "GitHub (AC5): a failing fifth page of the exact-500 listing is refused, not skipped"

F_LBL="$(registry_project)"
write_index "$F_LBL"
mkdir -p "$F_LBL/bin" "$F_LBL/lbldata"
fixture_copy task-registry/gh "$F_LBL/bin/gh"
chmod +x "$F_LBL/bin/gh"
fixture_copy task-registry/issues-empty.json "$F_LBL/lbldata/issues.json"
printf '[{"name":"bug"}]\n' > "$F_LBL/lbldata/labels.json"
cat > "$F_LBL/docs/task-tracking.md" <<'EOF'
# Tracking

```ini
[tracker]
provider = github
repository = fixture-owner/fixture-repo
allow_label_creation = true
EOF
printf '```\n' >> "$F_LBL/docs/task-tracking.md"
lbl_out="$(cd "$F_LBL" && PATH="$F_LBL/bin:$PATH" GH_MOCK_DIR="$F_LBL/lbldata" \
  GH_MOCK_LOG="$F_LBL/gh.log" "$PY" - <<'EOF'
from registry.config import load_config
from registry.model import Task
from registry.providers import build_provider
from registry.providers.base import WriteGate

provider = build_provider("github", load_config("."), WriteGate(apply=True, require_approval=False))
provider.create_task(Task(id="lbl.two", title="Needs a new label", labels=("area/render",)))
print("created-note=" + str(any("created label" in n for n in provider.limitations)))
EOF
)"
assert_contains "$lbl_out" "created-note=True" \
  "GitHub: allow_label_creation actually creates the missing label"
assert_contains "$(cat "$F_LBL/gh.log")" 'api --method POST repos/fixture-owner/fixture-repo/labels --input - {"name": "area/render"}' \
  "GitHub (AC3): label creation is POST /labels with the name on stdin, not a silent skip"
assert_file_contains "$F_LBL/lbldata/labels.json" "area/render" \
  "GitHub: the created label is really added to the repository vocabulary"
fi
end_case

# --- github (AC7): the mock refuses a label the repository lacks ------------
if begin_case "12. github (AC7): the mock refuses a label the repository lacks"; then
# REST `POST /issues` silently CREATES an unknown label, so the provider's
# known-label filter is the only guard; the mock fails where the API would stay
# quiet, which is what makes the filter assertions above worth anything.
slipped_out="$(cd "$F_GH" && printf '%s' '{"labels":["not-in-vocabulary"]}' \
  | PATH="$F_GH/bin:$PATH" GH_MOCK_DIR="$F_GH/ghdata" GH_MOCK_LOG="$F_GH/gh-slipped.log" \
    gh api --method POST repos/fixture-owner/fixture-repo/issues/42/labels --input - 2>&1)"
slipped_code=$?
assert_eq "1" "$slipped_code" \
  "GitHub (AC7): a write naming a label absent from labels.json exits 1"
assert_contains "$slipped_out" "not-in-vocabulary" \
  "GitHub (AC7): the refusal names the label"
assert_contains "$(cat "$F_GH/gh-slipped.log")" '--input - {"labels": ["not-in-vocabulary"]}' \
  "GitHub (AC7, Decision 10): the log line carries the parsed stdin body"
fi
end_case

# --- github (AC3, AC8): update is PATCH then POST labels; close and comment --
if begin_case "12. github (AC3, AC8): update is PATCH then POST labels; close and comment"; then
# REST has no single call that edits a body and adds labels, so the second write
# can fail after the first landed. GH_MOCK_FAIL_ROUTE fails only the label add.
upd_out="$(cd "$F_GH" && PATH="$F_GH/bin:$PATH" GH_MOCK_DIR="$F_GH/ghdata" \
  GH_MOCK_LOG="$F_GH/gh-update.log" GH_MOCK_FAIL_ROUTE=issues/42/labels "$PY" - <<'EOF'
from registry.config import load_config
from registry.model import ExternalRef
from registry.providers import build_provider
from registry.providers.base import ProviderError, WriteGate

provider = build_provider("github", load_config("."), WriteGate(apply=True, require_approval=False))
current = provider.get_task(ExternalRef("github", "42", ""))
try:
    provider.update_task(current.with_(labels=current.labels + ("bug",)))
    print("update=ok")
except ProviderError as exc:
    print("update-error=" + str(exc))
EOF
)"
assert_contains "$upd_out" "update-error=github: issue #42: body written, but adding label(s) bug failed" \
  "GitHub (AC8): a label add that fails after the PATCH names the body as already written"
upd_writes="$(grep -- '--method' "$F_GH/gh-update.log")"
assert_contains "$(printf '%s\n' "$upd_writes" | sed -n '1p')" 'api --method PATCH repos/fixture-owner/fixture-repo/issues/42 --input - {"body": "' \
  "GitHub (AC8): the body goes first, through PATCH /issues/{n} with the payload on stdin"
assert_contains "$(printf '%s\n' "$upd_writes" | sed -n '2p')" 'api --method POST repos/fixture-owner/fixture-repo/issues/42/labels --input - {"labels": ["bug"]}' \
  "GitHub (AC8): the new label follows, through POST /issues/{n}/labels"
assert_eq "2" "$(printf '%s\n' "$upd_writes" | grep -c .)" \
  "GitHub (AC8): an update is exactly those two writes"

life_out="$(cd "$F_GH" && PATH="$F_GH/bin:$PATH" GH_MOCK_DIR="$F_GH/ghdata" \
  GH_MOCK_LOG="$F_GH/gh-life.log" "$PY" - <<'EOF'
from registry.config import load_config
from registry.model import ExternalRef
from registry.providers import build_provider
from registry.providers.base import WriteGate

provider = build_provider("github", load_config("."), WriteGate(apply=True, require_approval=False))
task = provider.get_task(ExternalRef("github", "42", ""))
provider.update_task(task)
provider.comment(task, "Reviewed over REST")
print("closed=" + provider.close_task(task, "cancelled").status)
EOF
)"
assert_contains "$life_out" "closed=cancelled" \
  "GitHub (AC3): close_task answers the terminal status"
assert_contains "$(cat "$F_GH/gh-life.log")" 'api --method POST repos/fixture-owner/fixture-repo/issues/42/comments --input - {"body": "Reviewed over REST"}' \
  "GitHub (AC3): a comment is POST /issues/{n}/comments, the body on stdin"
assert_contains "$(cat "$F_GH/gh-life.log")" 'api --method PATCH repos/fixture-owner/fixture-repo/issues/42 --input - {"state": "closed", "state_reason": "not_planned"}' \
  "GitHub (AC3): a cancelled close is PATCH /issues/{n} with state closed and state_reason not_planned"
assert_eq "0" "$(grep -c 'issues/42/labels' "$F_GH/gh-life.log")" \
  "GitHub (AC3): an update with nothing new to label makes no label write"
assert_eq "0" "$(cat "$F_GH"/gh-*.log | grep -cvE '^api (--method [A-Z]+ )?(user|repos/fixture-owner/fixture-repo[/?])')" \
  "GitHub (AC2): every gh call in the lifecycle logs is gh api on user or repos/<owner>/<repo>/..."
fi
end_case

# --- migrate: id collisions, block-bounded specs, dependency rewrites --------
if begin_case "12. migrate: id collisions, block-bounded specs, dependency rewrites"; then
F_MIG2="$(registry_project)"
cat > "$F_MIG2/tasks/todo.md" <<'EOF'
# Task Plan

## Plan: Alpha
> Spec: specs/alpha.md

- [ ] Shared title <!-- task-id: alpha.shared-title --> — already has the id a mint would pick
- [ ] Shared title — the second one, which must not steal the same id

## Plan: Beta

- [ ] Beta work — no spec of its own, and must not inherit Alpha's
- [ ] Waits on the other one (blocked-by: Beta work)
EOF
printf '# Alpha\n' > "$F_MIG2/specs/alpha.md"
mig2_dry="$("$PY" "$MIGRATE" --repo "$F_MIG2" 2>&1)"
assert_contains "$mig2_dry" "beta.beta-work" "Migrate: a second plan block mints under its own group"
mig2_ids="$(printf '%s\n' "$mig2_dry" | grep -o 'alpha\.shared-title[^ ]*' | sort -u | tr '\n' ' ')"
assert_contains "$mig2_ids" "alpha.shared-title-2" \
  "Migrate: a minted id never collides with an id already in the index"
assert_contains "$mig2_dry" "Dependency references to rewrite" \
  "Migrate: a dependency written as prose is resolved to the minted id"
"$PY" "$MIGRATE" --repo "$F_MIG2" --apply >/dev/null 2>&1
assert_file_contains "$F_MIG2/tasks/todo.md" "blocked-by: beta.beta-work" \
  "Migrate: --apply rewrites the dependency to the id it minted"
# `frontier` used to answer this by resolving the dependency graph; it went with
# the sync engine. The property it pinned -- that the rewritten `blocked-by`
# names a task that actually exists -- is checked directly against the index,
# which is where the answer lived all along.
mig2_after="$("$PY" - <<PYEOF
from registry.index import load_index
index = load_index("$F_MIG2/tasks/todo.md", "tasks/todo.md")
ids = {row.task.id for row in index.rows}
blockers = {b for row in index.rows for b in row.task.depends_on}
print("dangling=" + ",".join(sorted(blockers - ids)) if blockers - ids else "dangling=none")
print("blockers=" + ",".join(sorted(blockers)))
PYEOF
)"
assert_contains "$mig2_after" "dangling=none" \
  "Migrate: after --apply the rewritten dependency resolves to a task in the index"
assert_contains "$mig2_after" "blockers=beta.beta-work" \
  "Migrate: the rewritten dependency is the minted id, not the original prose"
mig2_spec="$(printf '%s\n' "$mig2_dry" | grep 'beta.beta-work')"
assert_not_contains "$mig2_spec" "specs/alpha.md" \
  "Migrate: a spec lookback never crosses into the previous plan block"

F_MARK="$(registry_project)"
cat > "$F_MARK/tasks/todo.md" <<'EOF'
# Task Plan

## Plan: Shipped work

- [x] Done row
- [ ] Left open when the plan closed

## Retrospective — 2026-08-13
- what happened
EOF
cat > "$F_MARK/docs/task-tracking.md" <<'EOF'
# Tracking

```ini
[tracker]
provider = local
closed_plan_marker = Retrospective
EOF
printf '```\n' >> "$F_MARK/docs/task-tracking.md"
mark_out="$("$PY" "$MIGRATE" --repo "$F_MARK" --closed-plan-marker Retrospective 2>&1)"
assert_contains "$mark_out" "stale (open in a closed plan): 1" \
  "Migrate: a project's own closed-plan heading is honoured"
# ... and without the flag the same repository reads that block as still open,
# which is what makes the assertion above about the flag rather than the fixture.
mark_default="$("$PY" "$MIGRATE" --repo "$F_MARK" 2>&1)"
assert_contains "$mark_default" "stale (open in a closed plan): 0" \
  "Migrate: the default marker does not silently match a project's own heading"
F_NOMARK="$(registry_project)"
printf '# Task Plan\n\n## Plan: Ongoing\n\n- [ ] Still open\n' > "$F_NOMARK/tasks/todo.md"
nomark_out="$("$PY" "$MIGRATE" --repo "$F_NOMARK" 2>&1)"
assert_contains "$nomark_out" "no 'Session Summary' heading found" \
  "Migrate: an index with no closed-plan marker says so instead of guessing"
fi
end_case

# --- CLI: unexpected failures are redacted, exit codes are honest ------------
if begin_case "12. CLI: unexpected failures are redacted, exit codes are honest"; then
F_CRASH="$(registry_project)"
printf '# Plan\n\n- [ ]\n' > "$F_CRASH/tasks/todo.md"
crash_code=0
"$PY" "$MIGRATE" --repo "$F_CRASH" --apply >/dev/null 2>&1 || crash_code=$?
assert_eq "1" "$crash_code" \
  "Migrate: --apply still exits non-zero when rows could not be read"

crash_out="$("$PY" - "$CLI" <<'EOF' 2>&1
import importlib.util, sys

spec = importlib.util.spec_from_file_location("task_registry_cli", sys.argv[1])
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


def explode(*args, **kwargs):
    raise RuntimeError("boom: Authorization: Basic ZmFrZTpsZWFrZWR0b2tlbnZhbHVl")


module._run = explode
print("exit=" + str(module.main([])))
EOF
)"
assert_contains "$crash_out" "exit=1" "CLI: an unexpected failure exits non-zero"
assert_contains "$crash_out" "credentials masked" \
  "CLI: an unexpected failure says the trace was scrubbed"
assert_not_contains "$crash_out" "ZmFrZTpsZWFrZWR0b2tlbnZhbHVl" \
  "CLI: an Authorization header in a traceback never reaches the terminal"

# link_parent on GitHub (#329): a native sub-issue, made with the child's
# integer REST id; a GitHub without sub-issues (404) stores `parent:` metadata
# and says the link is inferred; an update never copies a native link it read
# into the body's metadata block.
"$PY" - "$F_GH/ghdata" <<'EOF'
import io, json, os, sys
API = "https://api.github.com/repos/fixture-owner/fixture-repo/issues/"
BLOCK = "<!-- task-registry:begin -->\ntask-id: {id}\nkind: task\n<!-- task-registry:end -->"
for number, task_id, parent in ((142, "links.child", None), (143, "links.epic", None), (144, "links.done", 143)):
    issue = {"id": 9000 + number, "number": number, "title": task_id, "state": "open",
             "url": API + str(number),
             "html_url": f"https://github.com/fixture-owner/fixture-repo/issues/{number}",
             "labels": [], "assignees": [], "body": BLOCK.format(id=task_id),
             "parent_issue_url": API + str(parent) if parent else None,
             "issue_dependencies_summary": {"blocked_by": 1 if number == 142 else 0, "blocking": 0,
                                            "total_blocked_by": 1 if number == 142 else 0,
                                            "total_blocking": 0}}
    io.open(os.path.join(sys.argv[1], f"issue-{number}.json"), "w", encoding="utf-8").write(json.dumps(issue))
io.open(os.path.join(sys.argv[1], "blocked-by-142.json"), "w", encoding="utf-8").write(json.dumps(
    [{"number": 143, "state": "open", "url": API + "143"}]))
EOF
gh_link_script='
from registry.config import load_config
from registry.model import ExternalRef
from registry.providers import build_provider
from registry.providers.base import WriteGate

provider = build_provider("github", load_config("."), WriteGate(apply=True, require_approval=False))
child = provider.get_task(ExternalRef("github", "142"))
epic = provider.get_task(ExternalRef("github", "143"))
done = provider.get_task(ExternalRef("github", "144"))
print("read-deps=" + ",".join(child.depends_on))
link = provider.link_parent(child, epic)
print("native=" + str(link.native))
print("render=" + link.render())
print("again-native=" + str(provider.link_parent(done, epic).native))
provider.update_task(child)
print("limitations=" + "|".join(provider.limitations))
'
gh_links="$(cd "$F_GH" && PATH="$F_GH/bin:$PATH" GH_MOCK_DIR="$F_GH/ghdata" \
  GH_MOCK_LOG="$F_GH/gh-links.log" "$PY" -c "$gh_link_script" 2>&1)"
assert_contains "$gh_links" "read-deps=#143" "GitHub: an open native blocker is read into depends_on"
assert_contains "$gh_links" "native=True" "GitHub: link_parent makes a native sub-issue"
assert_contains "$gh_links" "render=parent: links.child -> links.epic [native]" \
  "GitHub: the rendered link names both ends and says it is native"
assert_file_contains "$F_GH/gh-links.log" 'issues/143/sub_issues --input - {"sub_issue_id": 9142}' \
  "GitHub: the sub-issue POST names the child by its integer REST id"
assert_contains "$gh_links" "again-native=True" "GitHub: a child already under the parent is reported native"
assert_eq "1" "$(grep -c 'sub_issues' "$F_GH/gh-links.log")" \
  "GitHub: a child already under the parent costs no second sub-issue write"
assert_file_not_matches "$F_GH/gh-links.log" 'depends-on: #143|parent: links' \
  "GitHub: an update never copies native links into the body's metadata"

gh_fallback="$(cd "$F_GH" && PATH="$F_GH/bin:$PATH" GH_MOCK_DIR="$F_GH/ghdata" GH_MOCK_NO_SUB_ISSUES=1 \
  GH_MOCK_LOG="$F_GH/gh-fallback.log" "$PY" -c "$gh_link_script" 2>&1)"
assert_contains "$gh_fallback" "native=False" "GitHub: with no sub-issues the link is declared non-native"
assert_contains "$gh_fallback" "inferred (stored in task metadata)" \
  "GitHub: a degraded link renders as inferred, naming where the relationship went"
assert_contains "$gh_fallback" "this GitHub has no sub-issues" "GitHub: the limitation is surfaced, not swallowed"
assert_file_contains "$F_GH/gh-fallback.log" 'parent: links.epic' \
  "GitHub: the fallback writes the parent as metadata"
assert_file_not_matches "$F_GH/gh-fallback.log" 'depends-on: #143' \
  "GitHub: the fallback writes only the parent, never the native blockers it read"

gh_conflict="$(cd "$F_GH" && PATH="$F_GH/bin:$PATH" GH_MOCK_DIR="$F_GH/ghdata" GH_MOCK_FAIL_ROUTE=issues/143/sub_issues \
  GH_MOCK_LOG="$F_GH/gh-conflict.log" "$PY" -c "$gh_link_script" 2>&1)"
assert_contains "$gh_conflict" "making #142 a sub-issue of #143 failed" \
  "GitHub: a refusal other than 404 raises instead of falling back"
assert_file_not_matches "$F_GH/gh-conflict.log" 'parent: links.epic' \
  "GitHub: a refused sub-issue write leaves the body untouched"

assert_file_contains "$SKILL/templates/task-tracking.md" "## Naming conventions" \
  "Template: projects get a stub for provider-facing title and label conventions"
assert_file_contains "$SKILL/templates/task-tracking.md" "Never publish raw plan text" \
  "Template: legacy implementation clauses are documented as provider body content"
assert_not_contains "$(cat "$SKILL/templates/task-tracking.md")" '<PLAN-ID> —' \
  "Template: the recommended title separator cannot collide with row summary serialization"
fi
end_case

# --- tracker index: a declared GitHub provider keeps no tasks/todo.md ---------
# specs/tracker-owned-index.md AC1, AC2, AC7: under `provider = github` declared
# in the configuration, an upsert writes the issue (or a pending details file)
# and never a row; `--plan` makes the new issue a sub-issue of the feature issue.
if begin_case "tracker index: upsert writes issues and pending files, never rows"; then
tracker_fixture() {
  local d approval="$1"
  d="$(registry_repo)"
  printf '# Tracking\n\n```ini\n[tracker]\nprovider = github\nrepository = fixture-owner/fixture-repo\nrequire_write_approval = %s\n```\n' \
    "$approval" > "$d/docs/task-tracking.md"
  install_gh_mock "$d"
  git_init_github_remote "$d"
  mkdir -p "$d/tasks/plans"
  printf '%s' "$d"
}
treg() { local d="$1"; shift; (cd "$d" && PATH="$d/bin:$PATH" GH_MOCK_DIR="$d/ghdata" GH_MOCK_LOG="$d/gh.log" reg "$@" --repo "$d"); }

# Approval is required unless the operator trusts project policy, so writes pass --approve.
T="$(tracker_fixture true)"
out="$(treg "$T" upsert tracker.new-task --title "A new task" --apply --approve 2>&1)"
assert_contains "$out" "created tracker.new-task (external); no index row (the tracker is the index)" \
  "tracker (AC1): a new task becomes an issue and no row"
assert_file_contains "$T/gh.log" "api --method POST repos/fixture-owner/fixture-repo/issues --input -" \
  "tracker (AC1): the issue is created through POST /issues"
assert_file_absent "$T/tasks/todo.md" "tracker (AC1): tasks/todo.md stays absent after an upsert"
assert_file_absent "$T/tasks/details/tracker.new-task.md" "tracker (AC1): a published task leaves no details file"

P="$(tracker_fixture true)"
out="$(treg "$P" upsert tracker.pending --title "Needs approval" --summary "Kept until approved." --apply 2>&1)"
assert_contains "$out" "created tracker.pending (local-pending); no index row (the tracker is the index)" \
  "tracker (AC1): with approval required the task is a pending details file and no row"
assert_contains "$out" "external publication pending" "tracker (AC1): the pending publication is reported"
assert_file_exists "$P/tasks/details/tracker.pending.md" "tracker (AC1): the pending record is written"
assert_file_absent "$P/tasks/todo.md" "tracker (AC1): tasks/todo.md stays absent for a pending task"
assert_file_not_matches "$P/gh.log" "--method POST" "tracker (AC1): a pending task makes no tracker write"

# AC7: the same task published later loses its pending file once the issue reads back.
out="$(treg "$P" upsert tracker.pending --title "Needs approval" --apply --approve 2>&1)"
assert_contains "$out" "created tracker.pending (external)" "tracker (AC7): the approved upsert publishes the pending task"
assert_contains "$out" "removed its pending record tasks/details/tracker.pending.md" \
  "tracker (AC7): the published task's pending record is removed after the readback"
assert_file_absent "$P/tasks/details/tracker.pending.md" "tracker (AC7): no details file is left for a published task"
assert_file_contains "$P/gh.log" "Kept until approved." "tracker (AC7): the issue is created from the pending record's body"

# AC2: a deferral recorded with --plan adds no plan row and becomes a sub-issue
# of the plan's `> Issue:` feature issue.
printf '## Plan: feat\n> Spec: specs/feat.md\n> Issue: #42\n\n### Slice 1/1 — only\n- [ ] only — the slice\n' \
  > "$T/tasks/plans/feat.md"
before="$(cat "$T/tasks/plans/feat.md")"
out="$(treg "$T" upsert feat.deferral --title "Deferred from feat" --plan tasks/plans/feat.md --apply --approve 2>&1)"
assert_eq "$before" "$(cat "$T/tasks/plans/feat.md")" "tracker (AC2): --plan adds no row to the plan file"
assert_contains "$out" "linked feat.deferral under #42 (sub-issue)" "tracker (AC2): the deferral is linked under the feature issue"
assert_file_contains "$T/gh.log" "api --method POST repos/fixture-owner/fixture-repo/issues/42/sub_issues" \
  "tracker (AC2): the link is a native sub-issue POST on the feature issue"

# AC2: a deferral recorded while publication waits for approval keeps its feature
# issue as `parent:`, and the later publishing upsert links it with no --plan.
printf '## Plan: feat\n> Spec: specs/feat.md\n> Issue: #42\n\n### Slice 1/1 — only\n- [ ] only — the slice\n' \
  > "$P/tasks/plans/feat.md"
out="$(treg "$P" upsert feat.later --title "Deferred, approved later" --plan tasks/plans/feat.md --apply 2>&1)"
assert_contains "$out" "external publication pending" "tracker (AC2): the deferral waits for approval"
assert_file_contains "$P/tasks/details/feat.later.md" "parent: #42" "tracker (AC2): the pending deferral records its feature issue"
: > "$P/gh.log"
out="$(treg "$P" upsert feat.later --title "Deferred, approved later" --apply --approve 2>&1)"
assert_contains "$out" "linked feat.later under #42 (sub-issue)" "tracker (AC2): publishing the pending deferral links it under the feature issue"
assert_file_contains "$P/gh.log" "api --method POST repos/fixture-owner/fixture-repo/issues/42/sub_issues" \
  "tracker (AC2): the late link is a native sub-issue POST"

# D1: a --provider override changes the tracker a run writes to, never the index.
O="$(registry_repo)"
printf '# Tracking\n\n```ini\n[tracker]\nrepository = fixture-owner/fixture-repo\nrequire_write_approval = true\n```\n' > "$O/docs/task-tracking.md"
install_gh_mock "$O"
git_init_github_remote "$O"
out="$(treg "$O" upsert override.task --title "Override run" --provider github --apply --approve 2>&1)"
assert_contains "$out" "created override.task (external)" "tracker (D1): the override writes the issue"
assert_not_contains "$out" "no index row" "tracker (D1): an override run still syncs the file index"
assert_file_contains "$O/tasks/todo.md" "task-id: override.task" "tracker (D1): the override run's task gets its tasks/todo.md row"

# AC2: the feature's own upsert still refreshes its feature row with the new link.
printf '## Plan: solo\n> Spec: specs/solo.md\n- [ ] solo <!-- task-id: plan.solo -->\n\n### Slice 1/1 — only\n- [ ] only — the slice\n' \
  > "$T/tasks/plans/solo.md"
out="$(treg "$T" upsert plan.solo --title "solo" --spec specs/solo.md --apply --approve 2>&1)"
assert_contains "$out" "row refreshed" "tracker (AC2): the feature's own upsert refreshes its feature row"
assert_file_contains "$T/tasks/plans/solo.md" "github.com/fixture-owner/fixture-repo/issues/" \
  "tracker (AC2): the feature row carries the issue link"
assert_eq "6" "$(wc -l < "$T/tasks/plans/solo.md" | tr -d ' ')" "tracker (AC2): the plan file gains no row"
assert_file_absent "$T/tasks/todo.md" "tracker (AC2): no command of this case writes tasks/todo.md"

# An update to an issue that already exists, with no row anywhere, adds none.
out="$(treg "$T" upsert render.dither-strategy --title "Dither decided" --apply --approve 2>&1)"
assert_contains "$out" "updated render.dither-strategy (external); no index row (the tracker is the index)" \
  "tracker (AC1): updating an existing issue reports no index row"
assert_file_absent "$T/tasks/todo.md" "tracker (AC1): updating an existing issue never recreates tasks/todo.md"

# The escalation path (preserve_existing) publishes a pending record and removes it too.
E="$(tracker_fixture true)"
treg "$E" upsert esc.pending --title "Escalated later" --summary "Held body." --apply >/dev/null 2>&1
assert_file_exists "$E/tasks/details/esc.pending.md" "tracker (AC7): the escalation fixture starts pending"
esc="$(cd "$E" && PATH="$E/bin:$PATH" GH_MOCK_DIR="$E/ghdata" GH_MOCK_LOG="$E/gh.log" "$PY" - <<'PYEOF'
from registry.config import FILE_INDEX, TRACKER_INDEX, load_config
from registry.detail import Registry
from registry.model import Task
from registry.providers import build_provider
from registry.providers.base import WriteGate
from registry import upsert

config = load_config(".")
provider = build_provider("github", config, WriteGate(apply=True, require_approval=True, approved=True))
result = upsert.upsert_task_result(Registry(config, provider, index_owner=TRACKER_INDEX),
                                   Task(id="esc.pending", title="Escalated later"), apply=True)
print("disposition=" + str(result.disposition), "code=" + str(result.code))
print("\n".join(result.lines))
PYEOF
)"
assert_contains "$esc" "disposition=external code=0" "tracker (AC7): the escalation path publishes the pending record"
assert_contains "$esc" "removed its pending record tasks/details/esc.pending.md" \
  "tracker (AC7): the escalation path removes the published task's pending record"
assert_file_absent "$E/tasks/details/esc.pending.md" "tracker (AC7): no escalated task is both published and pending"
assert_file_contains "$E/gh.log" "Held body." "tracker (AC7): the escalated issue keeps the pending record's body"

# D1: an auto-detected GitHub provider keeps the file index and its rows.
A="$(registry_repo)"
install_gh_mock "$A"
git_init_github_remote "$A"
out="$(treg "$A" upsert auto.task --title "Auto-detected" --apply --approve 2>&1)"
assert_contains "$out" "row added" "tracker (D1): an auto-detected GitHub provider still adds the index row"
assert_file_contains "$A/tasks/todo.md" "task-id: auto.task" "tracker (D1): the row lands in tasks/todo.md"
fi
end_case

finish
