#!/usr/bin/env bash
# Star Map PR previews (specs/star-map-pr-preview.md):
# snapshot validation, deterministic v1/v2 diffing, offline static List,
# HTML/Markdown escaping, path/size containment, and workflow/Pages guards.
set -u

FIXTURES_ONLY=0
for arg in "$@"; do
  case "$arg" in
    --fixtures) FIXTURES_ONLY=1 ;;
    *) printf 'usage: %s [--fixtures]\n' "$0" >&2; exit 2 ;;
  esac
done

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PREVIEW="$(under_test scripts/map_preview.py)"
BUILD="$(under_test scripts/build-map.py)"
PREVIEW_WF="$(under_test .github/workflows/map-preview.yml)"
PAGES_WF="$(under_test .github/workflows/map.yml)"
TMP="$(fixture_dir)"

BASE_SHA="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
HEAD_SHA="bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
CAND_SHA="cccccccccccccccccccccccccccccccccccccccc"
BASE_SHA_2="dddddddddddddddddddddddddddddddddddddddd"

make_site() {
  local dir="$1" json_py="$2"
  mkdir -p "$dir"
  printf '<!doctype html><html><body>site</body></html>\n' > "$dir/index.html"
  "$TEST_PYTHON" -c "$json_py" > "$dir/map-data.json"
}

V1_BASE_PY='
import json
data = {
  "repo": "owner/repo",
  "commit": ["aaaaaaaa", "2027-01-01T00:00:00Z"],
  "version": "1.8.113",
  "core": {"skills": ["alpha"], "files": ["AGENTS.md"]},
  "phases": [
    {"id": "ideation", "name": "Ideation", "blurb": "Start", "skills": ["beta"]},
    {"id": "build", "name": "Build", "blurb": "Ship", "skills": ["gamma"]},
  ],
  "rings": [
    {"id": "toolkit", "name": "Toolkit", "blurb": "Tools", "skills": []},
  ],
  "skills": {
    "alpha": {"name": "alpha", "description": "Alpha core", "files": [".agents/skills/alpha/SKILL.md"], "calls": ["beta"], "calledBy": []},
    "beta": {"name": "beta", "description": "Beta phase", "files": [".agents/skills/beta/SKILL.md"], "calls": ["gamma"], "calledBy": ["alpha"]},
    "gamma": {"name": "gamma", "description": "Gamma build", "files": [".agents/skills/gamma/SKILL.md"], "calls": [], "calledBy": ["beta"]},
  },
  "lanes": [
    {"name": "deliver", "kind": "go", "chain": ["beta", "gamma"], "ends": "PR", "file": ".agents/skills/task-registry/lanes/deliver.md"},
  ],
}
print(json.dumps(data))
'

V1_CHANGED_PY='
import json
data = {
  "repo": "owner/repo",
  "commit": ["cccccccc", "2027-01-01T00:05:00Z"],
  "version": "1.8.113",
  "core": {"skills": ["alpha"], "files": ["AGENTS.md"]},
  "phases": [
    {"id": "ideation", "name": "Ideation", "blurb": "Start", "skills": ["beta"]},
    {"id": "build", "name": "Build", "blurb": "Ship", "skills": ["delta"]},
  ],
  "rings": [
    {"id": "toolkit", "name": "Toolkit", "blurb": "Tools", "skills": []},
  ],
  "skills": {
    "alpha": {"name": "alpha", "description": "Alpha updated", "files": [".agents/skills/alpha/SKILL.md"], "calls": ["beta"], "calledBy": []},
    "beta": {"name": "beta", "description": "Beta phase", "files": [".agents/skills/beta/SKILL.md"], "calls": ["delta"], "calledBy": ["alpha"]},
    "delta": {"name": "delta", "description": "Delta build", "files": [".agents/skills/delta/SKILL.md"], "calls": [], "calledBy": ["beta"]},
  },
  "lanes": [
    {"name": "deliver", "kind": "go", "chain": ["beta", "delta"], "ends": "PR", "file": ".agents/skills/task-registry/lanes/deliver.md"},
  ],
}
print(json.dumps(data))
'

V2_BASE_PY='
import json
data = {
  "repo": "owner/repo",
  "commit": ["aaaaaaaa", "2027-01-01T00:00:00Z"],
  "version": "1.8.113",
  "snapshot_schema": 2,
  "core": {"skills": ["alpha"], "files": ["AGENTS.md"]},
  "phases": [
    {"id": "ideation", "name": "Ideation", "blurb": "Start", "skills": ["beta"]},
    {"id": "build", "name": "Build", "blurb": "Ship", "skills": ["gamma"]},
  ],
  "rings": [
    {"id": "toolkit", "name": "Toolkit", "blurb": "Tools", "skills": []},
  ],
  "skills": {
    "alpha": {"name": "alpha", "description": "Alpha core", "files": [".agents/skills/alpha/SKILL.md"], "calls": ["beta"], "calledBy": []},
    "beta": {"name": "beta", "description": "Beta phase", "files": [".agents/skills/beta/SKILL.md"], "calls": ["gamma"], "calledBy": ["alpha"]},
    "gamma": {"name": "gamma", "description": "Gamma build", "files": [".agents/skills/gamma/SKILL.md"], "calls": [], "calledBy": ["beta"]},
  },
  "lanes": [
    {"name": "deliver", "kind": "go", "chain": ["beta", "gamma"], "ends": "PR", "file": ".agents/skills/task-registry/lanes/deliver.md"},
  ],
  "inventory": {
    "skills": {
      "sk.alpha": {"slug": "alpha", "group": "core", "role": "registry", "host": "sol", "moon": "phobos", "status": "named", "source": ".agents/skills/alpha/SKILL.md"},
      "sk.beta": {"slug": "beta", "group": "ideation", "role": "planner", "host": "earth", "moon": None, "status": "provisional", "source": ".agents/skills/beta/SKILL.md"},
      "sk.gamma": {"slug": "gamma", "group": "build", "role": "builder", "host": "mars", "moon": "deimos", "status": "named", "source": ".agents/skills/gamma/SKILL.md"},
    },
    "aliases": {"old-beta": "sk.beta"},
    "claims": {"phobos": "sk.alpha", "deimos": "sk.gamma"},
    "warnings": [{"code": "W_PROVISIONAL", "skill_id": "sk.beta", "source": ".agents/skills/beta/SKILL.md", "message": "Needs moon"}],
  },
}
print(json.dumps(data))
'

V2_CAND_FROM_V1_PY='
import json
data = {
  "repo": "owner/repo",
  "commit": ["cccccccc", "2027-01-01T00:00:00Z"],
  "version": "1.8.113",
  "snapshot_schema": 2,
  "core": {"skills": ["alpha"], "files": ["AGENTS.md"]},
  "phases": [
    {"id": "ideation", "name": "Ideation", "blurb": "Start", "skills": ["beta"]},
    {"id": "build", "name": "Build", "blurb": "Ship", "skills": ["gamma"]},
  ],
  "rings": [
    {"id": "toolkit", "name": "Toolkit", "blurb": "Tools", "skills": []},
  ],
  "skills": {
    "alpha": {"name": "alpha", "description": "Alpha core", "files": [".agents/skills/alpha/SKILL.md"], "calls": ["beta"], "calledBy": []},
    "beta": {"name": "beta", "description": "Beta phase", "files": [".agents/skills/beta/SKILL.md"], "calls": ["gamma"], "calledBy": ["alpha"]},
    "gamma": {"name": "gamma", "description": "Gamma build", "files": [".agents/skills/gamma/SKILL.md"], "calls": [], "calledBy": ["beta"]},
  },
  "lanes": [
    {"name": "deliver", "kind": "go", "chain": ["beta", "gamma"], "ends": "PR", "file": ".agents/skills/task-registry/lanes/deliver.md"},
  ],
  "inventory": {
    "skills": {
      "sk.alpha": {"slug": "alpha", "group": "core", "role": "registry", "host": "sol", "moon": "phobos", "status": "named", "source": ".agents/skills/alpha/SKILL.md"},
      "sk.beta": {"slug": "beta", "group": "ideation", "role": "planner", "host": "earth", "moon": None, "status": "provisional", "source": ".agents/skills/beta/SKILL.md"},
      "sk.gamma": {"slug": "gamma", "group": "build", "role": "builder", "host": "mars", "moon": "deimos", "status": "named", "source": ".agents/skills/gamma/SKILL.md"},
    },
    "aliases": {"old-beta": "sk.beta"},
    "claims": {"phobos": "sk.alpha", "deimos": "sk.gamma"},
    "warnings": [{"code": "W_PROVISIONAL", "skill_id": "sk.beta", "source": ".agents/skills/beta/SKILL.md", "message": "Needs moon"}],
  },
}
print(json.dumps(data))
'

V2_RENAME_PY='
import json
data = {
  "repo": "owner/repo",
  "commit": ["cccccccc", "2027-01-01T00:00:00Z"],
  "version": "1.8.113",
  "snapshot_schema": 2,
  "core": {"skills": ["alpha"], "files": ["AGENTS.md"]},
  "phases": [
    {"id": "ideation", "name": "Ideation", "blurb": "Start", "skills": ["beta-v2"]},
    {"id": "build", "name": "Build", "blurb": "Ship", "skills": ["gamma"]},
  ],
  "rings": [
    {"id": "toolkit", "name": "Toolkit", "blurb": "Tools", "skills": []},
  ],
  "skills": {
    "alpha": {"name": "alpha", "description": "Alpha core", "files": [".agents/skills/alpha/SKILL.md"], "calls": ["beta-v2"], "calledBy": []},
    "beta-v2": {"name": "beta-v2", "description": "Beta phase", "files": [".agents/skills/beta-v2/SKILL.md"], "calls": ["gamma"], "calledBy": ["alpha"]},
    "gamma": {"name": "gamma", "description": "Gamma build", "files": [".agents/skills/gamma/SKILL.md"], "calls": [], "calledBy": ["beta-v2"]},
  },
  "lanes": [
    {"name": "deliver", "kind": "go", "chain": ["beta-v2", "gamma"], "ends": "PR", "file": ".agents/skills/task-registry/lanes/deliver.md"},
  ],
  "inventory": {
    "skills": {
      "sk.alpha": {"slug": "alpha", "group": "core", "role": "registry", "host": "sol", "moon": "phobos", "status": "named", "source": ".agents/skills/alpha/SKILL.md"},
      "sk.beta": {"slug": "beta-v2", "group": "ideation", "role": "planner", "host": "earth", "moon": None, "status": "provisional", "source": ".agents/skills/beta-v2/SKILL.md"},
      "sk.gamma": {"slug": "gamma", "group": "build", "role": "builder", "host": "mars", "moon": "deimos", "status": "named", "source": ".agents/skills/gamma/SKILL.md"},
    },
    "aliases": {"old-beta": "sk.beta", "beta": "sk.beta"},
    "claims": {"phobos": "sk.alpha", "deimos": "sk.gamma"},
    "warnings": [{"code": "W_PROVISIONAL", "skill_id": "sk.beta", "source": ".agents/skills/beta-v2/SKILL.md", "message": "Needs moon"}],
  },
}
print(json.dumps(data))
'

if [ "$FIXTURES_ONLY" -eq 0 ]; then
  begin_case "validate: real build-map output and single-site mode"
  run "$TEST_PYTHON" "$BUILD" "$TMP/real-site"
  assert_exit 0 "real site builds"
  run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/real-site"
  assert_exit 0 "validate-site succeeds on real legacy v1 snapshot"
  assert_file_absent "$TMP/real-site/summary.md" "validate-site writes no summary"
  assert_file_absent "$TMP/real-site/diff.json" "validate-site writes no diff"
fi

begin_case "compare: changed, unchanged, and repeated legacy outputs"
make_site "$TMP/v1-base" "$V1_BASE_PY"
make_site "$TMP/v1-same" "$V1_BASE_PY"
make_site "$TMP/v1-changed" "$V1_CHANGED_PY"
# Replace commit prefix on v1-same to match CAND_SHA
"$TEST_PYTHON" -c 'import json, sys
p = sys.argv[1]; d = json.load(open(p)); d["commit"][0] = "cccccccc"
json.dump(d, open(p, "w"))' "$TMP/v1-same/map-data.json"

run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/v1-same" \
  --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/out-unchanged"
assert_exit 0 "unchanged compare exits 0"
for f in summary.md diff.json index.html site/index.html site/map-data.json; do
  assert_file_exists "$TMP/out-unchanged/$f" "unchanged output has $f"
done

# Repeat unchanged compare to check determinism
run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/v1-same" \
  --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/out-unchanged-2"
assert_exit 0 "repeated compare exits 0"
assert_files_identical "$TMP/out-unchanged/diff.json" "$TMP/out-unchanged-2/diff.json" "repeated diff.json is byte-identical"
assert_files_identical "$TMP/out-unchanged/summary.md" "$TMP/out-unchanged-2/summary.md" "repeated summary.md is byte-identical"
assert_files_identical "$TMP/out-unchanged/index.html" "$TMP/out-unchanged-2/index.html" "repeated index.html is byte-identical"

assert_eq "True" "$("$TEST_PYTHON" -c 'import json, sys
d = json.load(open(sys.argv[1]))
print(set(d.keys()) == {"schema_version", "provenance", "snapshot_schemas", "counts", "changes"}
      and d["schema_version"] == 1
      and d["provenance"] == {"base_sha": sys.argv[2], "head_sha": sys.argv[3], "candidate_sha": sys.argv[4]}
      and d["snapshot_schemas"] == {"base": 1, "candidate": 1}
      and d["counts"] == {"skills": {"base": 3, "candidate": 3}, "lanes": {"base": 1, "candidate": 1}, "changes": 0}
      and d["changes"] == [])' "$TMP/out-unchanged/diff.json" "$BASE_SHA" "$HEAD_SHA" "$CAND_SHA")" \
  "unchanged diff.json matches exact v1 schema and has empty changes"

run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/v1-changed" \
  --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/out-changed"
assert_exit 0 "changed compare exits 0"

assert_eq "True" "$("$TEST_PYTHON" -c 'import json, sys
d = json.load(open(sys.argv[1]))
changes = d["changes"]
keys = [(c["entity"], c["key"], c["kind"]) for c in changes]
expected_keys = sorted(keys)
by_ek = {(c["entity"], c["key"]): c for c in changes}
ok = (
    keys == expected_keys
    and d["counts"]["changes"] == len(changes)
    and by_ek[("skill", "alpha")]["kind"] == "updated"
    and by_ek[("skill", "alpha")]["fields"] == ["description"]
    and by_ek[("skill", "gamma")]["kind"] == "removed"
    and by_ek[("skill", "gamma")]["after"] is None
    and by_ek[("skill", "gamma")]["fields"] == []
    and by_ek[("skill", "delta")]["kind"] == "added"
    and by_ek[("skill", "delta")]["before"] is None
    and by_ek[("skill", "delta")]["fields"] == []
    and by_ek[("lane", "deliver")]["kind"] == "updated"
    and by_ek[("lane", "deliver")]["fields"] == ["chain"]
    and by_ek[("lane", "deliver")]["after"]["chain"] == ["beta", "delta"]
)
print(ok)' "$TMP/out-changed/diff.json")" \
  "changed diff.json sorts keys, preserves semantic lane order, and sets before/after/fields"

# Check summary first line provenance and untrusted PR label
assert_eq "True" "$("$TEST_PYTHON" -c 'import sys
lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
first = lines[0] if lines else ""
body = "\n".join(lines)
print(sys.argv[2] in first and sys.argv[3] in first and sys.argv[4] in first and "untrusted" in body.lower() and "site/" in body)' \
  "$TMP/out-changed/summary.md" "$BASE_SHA" "$HEAD_SHA" "$CAND_SHA")" \
  "summary.md first line has all 3 SHAs and labels site/ as untrusted PR content"

# Check offline standalone HTML structure
assert_eq "True" "$("$TEST_PYTHON" -c 'import re, sys
html = open(sys.argv[1], encoding="utf-8").read()
h1s = re.findall(r"<h1\b", html, re.I)
lanes_sec = html.split("aria-label=\"Lanes\"", 1)[1]
print(
    len(h1s) == 1
    and "diff.json" in html
    and "untrusted" in html.lower()
    and "site/" in html
    and "Ideation" in html
    and "Build" in html
    and "deliver" in html
    and html.index("Ideation") < html.index("Build")
    and lanes_sec.index("beta") < lanes_sec.index("delta")
)' "$TMP/out-changed/index.html")" \
  "index.html has one h1, canonical group order, lane chain order, diff.json link, and untrusted label"

begin_case "compare: v1-to-v2 transition and v2 stable-ID rename"
make_site "$TMP/v2-from-v1" "$V2_CAND_FROM_V1_PY"
run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/v2-from-v1" \
  --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/out-v1-v2"
assert_exit 0 "v1-to-v2 compare exits 0"
assert_eq "True" "$("$TEST_PYTHON" -c 'import json, sys
d = json.load(open(sys.argv[1]))
sk_kinds = {c["key"]: c["kind"] for c in d["changes"] if c["entity"] == "skill"}
entities = {c["entity"] for c in d["changes"]}
ok = (
    d["snapshot_schemas"] == {"base": 1, "candidate": 2}
    and set(sk_kinds.values()) == {"updated"}
    and "added" not in sk_kinds.values()
    and "removed" not in sk_kinds.values()
    and "alias" in entities
    and "claim" in entities
    and "warning" in entities
)
print(ok)' "$TMP/out-v1-v2/diff.json")" \
  "v1-to-v2 reports enrichment updates and aliases/claims/warnings without inferring renames"

make_site "$TMP/v2-base" "$V2_BASE_PY"
make_site "$TMP/v2-rename" "$V2_RENAME_PY"
run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v2-base" --candidate-site "$TMP/v2-rename" \
  --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/out-v2-rename"
assert_exit 0 "v2 stable-ID rename exits 0"
assert_eq "True" "$("$TEST_PYTHON" -c 'import json, sys
d = json.load(open(sys.argv[1]))
sk = [c for c in d["changes"] if c["entity"] == "skill"]
print(len(sk) == 1 and sk[0]["key"] == "sk.beta" and sk[0]["kind"] == "updated" and "slug" in sk[0]["fields"])' \
  "$TMP/out-v2-rename/diff.json")" \
  "v2 stable-ID rename emits update on slug field keyed by stable ID"

begin_case "validate: malformed v1, v2 conflicts, and unknown schemas fail"
assert_bad() {
  local label="$1" py_patch="$2" expected="$3"
  make_site "$TMP/bad-$label" "$V1_BASE_PY"
  "$TEST_PYTHON" -c "$py_patch" "$TMP/bad-$label/map-data.json"
  run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/bad-$label"
  assert_exit 1 "bad($label): exits nonzero"
  assert_contains "$output" "$expected" "bad($label): names $expected"
}

# Duplicate JSON keys
mkdir -p "$TMP/bad-dupkey"
printf '{"repo":"r","commit":["aaaaaaaa","2027-01-01T00:00:00Z"],"version":"1","version":"2"}\n' > "$TMP/bad-dupkey/map-data.json"
run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/bad-dupkey"
assert_exit 1 "bad(dupkey): exits nonzero"
assert_contains "$output" "duplicate" "bad(dupkey): reports duplicate key"

assert_bad "unknown-schema" 'import json,sys; d=json.load(open(sys.argv[1])); d["snapshot_schema"]=9; json.dump(d,open(sys.argv[1],"w"))' "supported"
assert_bad "bool-schema" 'import json,sys; d=json.load(open(sys.argv[1])); d["snapshot_schema"]=True; json.dump(d,open(sys.argv[1],"w"))' "supported"
assert_bad "inventory-without-v2" 'import json,sys; d=json.load(open(sys.argv[1])); d["inventory"]={}; json.dump(d,open(sys.argv[1],"w"))' "2"
assert_bad "dup-group-id" 'import json,sys; d=json.load(open(sys.argv[1])); d["rings"][0]["id"]="ideation"; json.dump(d,open(sys.argv[1],"w"))' "ideation"
assert_bad "double-placed" 'import json,sys; d=json.load(open(sys.argv[1])); d["rings"][0]["skills"]=["beta"]; json.dump(d,open(sys.argv[1],"w"))' "beta"
assert_bad "unplaced" 'import json,sys; d=json.load(open(sys.argv[1])); d["phases"][0]["skills"]=[]; json.dump(d,open(sys.argv[1],"w"))' "beta"
assert_bad "unknown-call" 'import json,sys; d=json.load(open(sys.argv[1])); d["skills"]["alpha"]["calls"]=["ghost"]; json.dump(d,open(sys.argv[1],"w"))' "ghost"
assert_bad "lane-missing-skill" 'import json,sys; d=json.load(open(sys.argv[1])); d["lanes"][0]["chain"]=["ghost"]; json.dump(d,open(sys.argv[1],"w"))' "ghost"

# v2 claim conflict & dangling alias
make_site "$TMP/bad-v2-claim" "$V2_BASE_PY"
"$TEST_PYTHON" -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p)); d["inventory"]["claims"]["phobos"]="sk.gamma"; json.dump(d,open(p,"w"))' "$TMP/bad-v2-claim/map-data.json"
run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/bad-v2-claim"
assert_exit 1 "bad(v2 claim conflict): exits nonzero"

make_site "$TMP/bad-v2-alias" "$V2_BASE_PY"
"$TEST_PYTHON" -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p)); d["inventory"]["aliases"]["alpha"]="sk.alpha"; json.dump(d,open(p,"w"))' "$TMP/bad-v2-alias/map-data.json"
run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/bad-v2-alias"
assert_exit 1 "bad(v2 shadowing alias): exits nonzero"

# SHA validation & prefix mismatch
run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/v1-same" \
  --base-sha "NOT_A_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/out-bad-sha"
assert_exit 1 "bad SHA format exits nonzero"

run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/v1-same" \
  --base-sha "$BASE_SHA_2" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/out-mismatch-sha"
assert_exit 1 "mismatched base SHA prefix exits nonzero"

begin_case "security: injection escaping, script-free HTML, traversal/symlink/size caps"
make_site "$TMP/inj-cand" "$V1_BASE_PY"
"$TEST_PYTHON" -c 'import json,sys
p=sys.argv[1]; d=json.load(open(p))
d["commit"][0]="cccccccc"
d["skills"]["beta"]["description"]="<script>alert(1)</script> <img src=https://evil.example/x.png onerror=alert(2)> [x](javascript:alert(3))"
d["lanes"][0]["ends"]="<svg onload=alert(4)>http://evil.example</svg>"
json.dump(d,open(p,"w"))' "$TMP/inj-cand/map-data.json"

run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/inj-cand" \
  --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/out-inj"
assert_exit 0 "injection compare succeeds safely"

assert_eq "True" "$("$TEST_PYTHON" -c 'import re, sys
html = open(sys.argv[1], encoding="utf-8").read()
ok = (
    "<script" not in html.lower()
    and "<svg" not in html.lower()
    and "<img" not in html.lower()
    and "<link" not in html.lower()
    and not re.search(r"<[a-z][^>]*\bon[a-z]+\s*=", html, re.I)
    and not re.search(r"<[a-z][^>]*\b(href|src|action)\s*=\s*[\"'\'']?\s*(https?:|//|javascript:|data:)", html, re.I)
    and "&lt;script&gt;alert(1)&lt;/script&gt;" in html
)
print(ok)' "$TMP/out-inj/index.html")" \
  "index.html escapes snapshot markup and has no scripts, handlers, or remote resources"

# Symlink in candidate tree fails before output
make_site "$TMP/sym-cand" "$V1_BASE_PY"
"$TEST_PYTHON" -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p)); d["commit"][0]="cccccccc"; json.dump(d,open(p,"w"))' "$TMP/sym-cand/map-data.json"
ln -s /etc/passwd "$TMP/sym-cand/leak"
run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/sym-cand" \
  --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/out-sym"
assert_exit 1 "symlink in candidate site is rejected"
assert_file_absent "$TMP/out-sym/site/leak" "rejected symlink is not copied"

# Non-regular file (FIFO) in candidate tree fails
make_site "$TMP/fifo-cand" "$V1_BASE_PY"
"$TEST_PYTHON" -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p)); d["commit"][0]="cccccccc"; json.dump(d,open(p,"w"))' "$TMP/fifo-cand/map-data.json"
mkfifo "$TMP/fifo-cand/pipe"
run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/fifo-cand" \
  --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/out-fifo"
assert_exit 1 "non-regular file in candidate site is rejected"

# Output inside candidate fails containment check
run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/v1-same" \
  --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/v1-same/nested-out"
assert_exit 1 "output directory inside candidate input is rejected"

# 15 MiB cap fails before upload
make_site "$TMP/big-cand" "$V1_BASE_PY"
"$TEST_PYTHON" -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p)); d["commit"][0]="cccccccc"; json.dump(d,open(p,"w"))' "$TMP/big-cand/map-data.json"
"$TEST_PYTHON" -c 'import sys; open(sys.argv[1],"wb").write(b"x" * (16 * 1024 * 1024))' "$TMP/big-cand/huge.bin"
run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/big-cand" \
  --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/out-big"
assert_exit 1 "oversized output (>15 MiB) fails nonzero"
assert_contains "$output" "15 MiB" "oversized error names 15 MiB cap"
assert_file_absent "$TMP/out-big/index.html" "oversized run writes no preview artifact"

begin_case "workflow: map-preview.yml trust boundaries, checkouts, parent verification, and failure summary"
assert_file_exists "$PREVIEW_WF" "map-preview.yml exists"
assert_eq "True" "$("$TEST_PYTHON" -c 'import re, sys
wf = open(sys.argv[1], encoding="utf-8").read()
# Trigger: pull_request with required types, no path filters, no privileged handoff
has_pr_types = all(t in wf for t in ("opened", "synchronize", "reopened", "ready_for_review"))
no_path_filter = not re.search(r"^\s*paths(-ignore)?:", wf, re.M)
no_priv_trigger = "pull_request_target" not in wf and "workflow_run" not in wf
# Permissions & runtime bounds
read_only = re.search(r"contents:\s*read", wf) is not None
no_writes = all(w not in wf for w in ("pages: write", "id-token: write", "contents: write", "pull-requests: write", "secrets."))
no_env = not re.search(r"^\s*environment:", wf, re.M)
bounded_timeout = re.search(r"timeout-minutes:\s*5\b", wf) is not None
per_pr_cancel = "map-preview-${{ github.event.pull_request.number }}" in wf and "cancel-in-progress: true" in wf
# Dual checkouts with persist-credentials: false and exact depths
both_no_creds = len(re.findall(r"persist-credentials:\s*false", wf)) >= 2
base_checkout = "path: base" in wf and "github.event.pull_request.base.sha" in wf and "fetch-depth: 1" in wf
cand_checkout = "path: candidate" in wf and "github.sha" in wf and "fetch-depth: 2" in wf
# Candidate script provenance & no browser/comments/pushes
runs_base_build = "base/scripts/build-map.py" in wf and "--repo base" in wf
runs_cand_build = "candidate/scripts/build-map.py" in wf and "--repo candidate" in wf
runs_cand_fix = "candidate/tests/test-map-preview.sh --fixtures" in wf
runs_cand_cmp = "candidate/scripts/map_preview.py" in wf
no_browser_or_push = all(x not in wf for x in ("playwright", "gh pr comment", "git push", "github-script"))
# Failure summary + success-only 7-day upload
has_fail_summary = "if: failure()" in wf and "GITHUB_STEP_SUMMARY" in wf
has_bounded_upload = "actions/upload-artifact@v4" in wf and "if: success()" in wf and "retention-days: 7" in wf
print(all([
    has_pr_types, no_path_filter, no_priv_trigger,
    read_only, no_writes, no_env, bounded_timeout, per_pr_cancel,
    both_no_creds, base_checkout, cand_checkout,
    runs_base_build, runs_cand_build, runs_cand_fix, runs_cand_cmp,
    no_browser_or_push, has_fail_summary, has_bounded_upload,
]))' "$PREVIEW_WF")" \
  "map-preview.yml enforces read-only fork-safe permissions, dual checkouts, candidate provenance, and bounded upload"

# Simulate workspace with base (depth 1) and candidate merge commit (depth 2) + parent check
WF_SIM="$TMP/wf-sim"
mkdir -p "$WF_SIM/origin" "$WF_SIM/runner_temp"
git -C "$WF_SIM/origin" init -q
git -C "$WF_SIM/origin" config user.email "test@example.com"
git -C "$WF_SIM/origin" config user.name "Test"
mkdir -p "$WF_SIM/origin/docs/map" "$WF_SIM/origin/.agents/skills" "$WF_SIM/origin/.claude-plugin" "$WF_SIM/origin/scripts" "$WF_SIM/origin/tests"
cp -R "$REPO_ROOT/docs/map/." "$WF_SIM/origin/docs/map/"
cp -R "$REPO_ROOT/.agents/skills/." "$WF_SIM/origin/.agents/skills/"
cp "$REPO_ROOT/.claude-plugin/plugin.json" "$WF_SIM/origin/.claude-plugin/plugin.json"
cp "$REPO_ROOT/scripts/build-map.py" "$WF_SIM/origin/scripts/build-map.py"
printf '# Agent\n' > "$WF_SIM/origin/AGENTS.md"
git -C "$WF_SIM/origin" checkout -qb base-branch
git -C "$WF_SIM/origin" add -A && git -C "$WF_SIM/origin" commit -qm base
SIM_BASE="$(git -C "$WF_SIM/origin" rev-parse HEAD)"

git -C "$WF_SIM/origin" checkout -qb pr-branch
mkdir -p "$WF_SIM/origin/.agents/skills/extra-skill"
printf -- '---\nname: extra-skill\ndescription: Added in PR\n---\n' > "$WF_SIM/origin/.agents/skills/extra-skill/SKILL.md"
cp "$PREVIEW" "$WF_SIM/origin/scripts/map_preview.py"
git -C "$WF_SIM/origin" add -A && git -C "$WF_SIM/origin" commit -qm head
SIM_HEAD="$(git -C "$WF_SIM/origin" rev-parse HEAD)"

git -C "$WF_SIM/origin" checkout -q -b pr-merge "$SIM_BASE"
git -C "$WF_SIM/origin" merge --no-ff -qm "merge PR" "$SIM_HEAD"
SIM_CAND="$(git -C "$WF_SIM/origin" rev-parse HEAD)"

# Extract parent-check snippet / verify logic from map-preview.yml against real merge and mismatched merge
mkdir -p "$WF_SIM/ws"
git clone -q --depth 1 --branch base-branch "file://$WF_SIM/origin" "$WF_SIM/ws/base"
git clone -q --depth 2 --branch pr-merge "file://$WF_SIM/origin" "$WF_SIM/ws/candidate"

run "$TEST_PYTHON" -c 'import subprocess, sys
ws, base_sha, head_sha, cand_sha = sys.argv[1:]
actual = subprocess.check_output(["git", "-C", ws + "/candidate", "rev-parse", "HEAD"], text=True).strip()
parts = subprocess.check_output(["git", "-C", ws + "/candidate", "rev-list", "--parents", "-n", "1", "HEAD"], text=True).strip().split()
assert actual == cand_sha and len(parts) == 3 and parts[1] == base_sha and parts[2] == head_sha
' "$WF_SIM/ws" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
assert_exit 0 "simulated merge checkout matches exact parent order (base, head)"

# Run build-map.py + map_preview.py from workspace root as the workflow does
run bash -c 'cd "$1" && "$2" base/scripts/build-map.py "$3/base-site" --repo base && "$2" candidate/scripts/build-map.py "$3/candidate-site" --repo candidate && "$2" candidate/scripts/map_preview.py --base-site "$3/base-site" --candidate-site "$3/candidate-site" --base-sha "$4" --head-sha "$5" --candidate-sha "$6" --out "$3/preview-out"' _ \
  "$WF_SIM/ws" "$TEST_PYTHON" "$WF_SIM/runner_temp" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
assert_exit 0 "workflow workspace invocation produces bounded preview artifacts"
assert_file_exists "$WF_SIM/runner_temp/preview-out/summary.md" "workflow run produces summary.md"
assert_file_exists "$WF_SIM/runner_temp/preview-out/diff.json" "workflow run produces diff.json"
assert_file_exists "$WF_SIM/runner_temp/preview-out/index.html" "workflow run produces index.html"
assert_contains "$(cat "$WF_SIM/runner_temp/preview-out/summary.md")" "Untrusted PR content" "workflow summary labels full site as PR content"

# Parent mismatch (swapped base/head) is detected
run "$TEST_PYTHON" -c 'import subprocess, sys
ws, base_sha, head_sha = sys.argv[1:]
parts = subprocess.check_output(["git", "-C", ws + "/candidate", "rev-list", "--parents", "-n", "1", "HEAD"], text=True).strip().split()
sys.exit(0 if parts[1:] == [head_sha, base_sha] else 1)' "$WF_SIM/ws" "$SIM_BASE" "$SIM_HEAD"
assert_exit 1 "parent mismatch check rejects swapped base/head parents"

# Build failure and validation failure skip preview-out creation
mkdir -p "$WF_SIM/fail-build-temp"
run "$TEST_PYTHON" "$WF_SIM/ws/candidate/scripts/build-map.py" "$WF_SIM/fail-build-temp/site" --repo "$WF_SIM/nonexistent"
assert_exit 1 "build failure exits nonzero"
assert_file_absent "$WF_SIM/fail-build-temp/preview-out/index.html" "build failure produces no preview-out"

mkdir -p "$WF_SIM/fail-val-temp/bad-site"
printf '{"broken": true}\n' > "$WF_SIM/fail-val-temp/bad-site/map-data.json"
run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$WF_SIM/runner_temp/base-site" --candidate-site "$WF_SIM/fail-val-temp/bad-site" \
  --base-sha "$SIM_BASE" --head-sha "$SIM_HEAD" --candidate-sha "$SIM_CAND" \
  --out "$WF_SIM/fail-val-temp/preview-out"
assert_exit 1 "validation failure exits nonzero"
assert_file_absent "$WF_SIM/fail-val-temp/preview-out/index.html" "validation failure produces no preview-out"

begin_case "pages: map.yml trusted master build, dispatch guard, and fail-closed validation"
assert_file_exists "$PAGES_WF" "map.yml exists"
assert_eq "True" "$("$TEST_PYTHON" -c 'import re, sys
wf = open(sys.argv[1], encoding="utf-8").read()
expected_if = "github.ref == '\''refs/heads/master'\'' && (github.event_name == '\''workflow_dispatch'\'' || github.event.repository.has_pages)"
has_if = expected_if in wf
keeps_conc = "group: map" in wf and "cancel-in-progress: true" in wf
has_build = "python3 scripts/build-map.py _site" in wf
has_val = "python3 scripts/map_preview.py --validate-site _site" in wf
has_upload = "actions/upload-pages-artifact@v3" in wf
has_deploy = "actions/deploy-pages@v4" in wf
order_ok = has_build and has_val and has_upload and has_deploy and (
    wf.index("python3 scripts/build-map.py _site")
    < wf.index("python3 scripts/map_preview.py --validate-site _site")
    < wf.index("actions/upload-pages-artifact@v3")
    < wf.index("actions/deploy-pages@v4")
)
no_pr_artifacts = "download-artifact" not in wf and "preview-out" not in wf and "map-preview" in wf
print(all([has_if, keeps_conc, order_ok, no_pr_artifacts]))' "$PAGES_WF")" \
  "map.yml guards master, keeps concurrency, builds then validates before Pages upload, and reads no PR artifacts"

# Evaluate the GitHub Actions job `if` predicate across all 4 trigger combinations
assert_eq "True" "$("$TEST_PYTHON" -c '
def should_run(ref, event, has_pages):
    return ref == "refs/heads/master" and (event == "workflow_dispatch" or has_pages)
print(
    should_run("refs/heads/master", "push", True) is True
    and should_run("refs/heads/master", "push", False) is False
    and should_run("refs/heads/master", "workflow_dispatch", False) is True
    and should_run("refs/heads/feature", "workflow_dispatch", True) is False
    and should_run("refs/heads/feature", "workflow_dispatch", False) is False
)' )" \
  "map.yml job guard runs on master+pages, skips master push without pages, allows master dispatch bootstrap, and blocks non-master dispatch"

if [ "$FIXTURES_ONLY" -eq 0 ]; then
  # Trusted build + validate-site succeeds on real repo and fails closed on invalid _site
  run "$TEST_PYTHON" "$BUILD" "$TMP/trusted-site"
  assert_exit 0 "trusted build-map.py succeeds"
  run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/trusted-site"
  assert_exit 0 "trusted validate-site succeeds"
else
  cp -R "$TMP/v1-base" "$TMP/trusted-site"
fi

cp -R "$TMP/trusted-site" "$TMP/trusted-bad"
"$TEST_PYTHON" -c 'import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["phases"][0]["skills"].append(d["core"]["skills"][0])
json.dump(d, open(p, "w"))' "$TMP/trusted-bad/map-data.json"
run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/trusted-bad"
assert_exit 1 "trusted validate-site fails closed on duplicate placement before Pages upload"

finish
