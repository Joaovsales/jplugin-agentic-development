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

assert_eq "True" "$("$TEST_PYTHON" -c 'import sys
lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
first = lines[0] if lines else ""
body = "\n".join(lines)
print(
    sys.argv[2] in first and sys.argv[3] in first and sys.argv[4] in first
    and "entire preview artifact" in body.lower()
    and "untrusted pr content" in body.lower()
    and "index.html" in body and "diff.json" in body and "site/" in body
)' "$TMP/out-changed/summary.md" "$BASE_SHA" "$HEAD_SHA" "$CAND_SHA")" \
  "summary.md first line has all 3 SHAs and labels entire preview artifact as untrusted PR content"

assert_eq "True" "$("$TEST_PYTHON" -c 'import re, sys
html = open(sys.argv[1], encoding="utf-8").read()
h1s = re.findall(r"<h1\b", html, re.I)
lanes_sec = html.split("aria-label=\"Lanes\"", 1)[1]
print(
    len(h1s) == 1
    and "diff.json" in html
    and "entire preview artifact" in html.lower()
    and "untrusted pr content" in html.lower()
    and "site/" in html
    and "Ideation" in html
    and "Build" in html
    and "deliver" in html
    and html.index("Ideation") < html.index("Build")
    and lanes_sec.index("beta") < lanes_sec.index("delta")
)' "$TMP/out-changed/index.html")" \
  "index.html has one h1, canonical group order, lane chain order, diff.json link, and entire-artifact untrusted label"

begin_case "compare: v1-to-v2 transition and v2 stable-ID rename"
make_site "$TMP/v2-from-v1" "$V2_CAND_FROM_V1_PY"
run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/v2-from-v1" \
  --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/out-v1-v2"
assert_exit 0 "v1-to-v2 compare exits 0"
assert_eq "True" "$("$TEST_PYTHON" -c 'import json, sys
d = json.load(open(sys.argv[1]))
by_sk = {c["key"]: c for c in d["changes"] if c["entity"] == "skill"}
entities = {c["entity"] for c in d["changes"]}
ok = (
    d["snapshot_schemas"] == {"base": 1, "candidate": 2}
    and set(c["kind"] for c in by_sk.values()) == {"updated"}
    and "moon" in by_sk["beta"]["fields"]
    and "status" in by_sk["beta"]["fields"]
    and "added" not in (c["kind"] for c in by_sk.values())
    and "removed" not in (c["kind"] for c in by_sk.values())
    and "alias" in entities
    and "claim" in entities
    and "warning" in entities
)
print(ok)' "$TMP/out-v1-v2/diff.json")" \
  "v1-to-v2 reports enrichment updates including null moon on provisional skills without inferring renames"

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

begin_case "validate: malformed v1, v2 conflicts, missing index.html, and unknown schemas fail"
assert_bad() {
  local label="$1" py_patch="$2" expected="$3"
  make_site "$TMP/bad-$label" "$V1_BASE_PY"
  "$TEST_PYTHON" -c "$py_patch" "$TMP/bad-$label/map-data.json"
  run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/bad-$label"
  assert_exit 1 "bad($label): exits nonzero"
  assert_contains "$output" "$expected" "bad($label): names $expected"
}

mkdir -p "$TMP/bad-dupkey"
printf '<!doctype html><html></html>\n' > "$TMP/bad-dupkey/index.html"
printf '{"repo":"r","commit":["aaaaaaaa","2027-01-01T00:00:00Z"],"version":"1","version":"2"}\n' > "$TMP/bad-dupkey/map-data.json"
run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/bad-dupkey"
assert_exit 1 "bad(dupkey): exits nonzero"
assert_contains "$output" "duplicate" "bad(dupkey): reports duplicate key"

# Missing index.html fails both --validate-site and compare
make_site "$TMP/bad-no-index" "$V1_BASE_PY"
rm "$TMP/bad-no-index/index.html"
run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/bad-no-index"
assert_exit 1 "missing index.html fails --validate-site"
assert_contains "$output" "index.html" "missing index.html error names index.html"

assert_bad "unknown-schema" 'import json,sys; d=json.load(open(sys.argv[1])); d["snapshot_schema"]=9; json.dump(d,open(sys.argv[1],"w"))' "supported"
assert_bad "bool-schema" 'import json,sys; d=json.load(open(sys.argv[1])); d["snapshot_schema"]=True; json.dump(d,open(sys.argv[1],"w"))' "supported"
assert_bad "inventory-without-v2" 'import json,sys; d=json.load(open(sys.argv[1])); d["inventory"]={}; json.dump(d,open(sys.argv[1],"w"))' "2"
assert_bad "dup-group-id" 'import json,sys; d=json.load(open(sys.argv[1])); d["rings"][0]["id"]="ideation"; json.dump(d,open(sys.argv[1],"w"))' "ideation"
assert_bad "double-placed" 'import json,sys; d=json.load(open(sys.argv[1])); d["rings"][0]["skills"]=["beta"]; json.dump(d,open(sys.argv[1],"w"))' "beta"
assert_bad "unplaced" 'import json,sys; d=json.load(open(sys.argv[1])); d["phases"][0]["skills"]=[]; json.dump(d,open(sys.argv[1],"w"))' "beta"
assert_bad "unknown-call" 'import json,sys; d=json.load(open(sys.argv[1])); d["skills"]["alpha"]["calls"]=["ghost"]; json.dump(d,open(sys.argv[1],"w"))' "ghost"
assert_bad "lane-missing-skill" 'import json,sys; d=json.load(open(sys.argv[1])); d["lanes"][0]["chain"]=["ghost"]; json.dump(d,open(sys.argv[1],"w"))' "ghost"

make_site "$TMP/bad-v2-claim" "$V2_BASE_PY"
"$TEST_PYTHON" -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p)); d["inventory"]["claims"]["phobos"]="sk.gamma"; json.dump(d,open(p,"w"))' "$TMP/bad-v2-claim/map-data.json"
run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/bad-v2-claim"
assert_exit 1 "bad(v2 claim conflict): exits nonzero"

make_site "$TMP/bad-v2-alias" "$V2_BASE_PY"
"$TEST_PYTHON" -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p)); d["inventory"]["aliases"]["alpha"]="sk.alpha"; json.dump(d,open(p,"w"))' "$TMP/bad-v2-alias/map-data.json"
run "$TEST_PYTHON" "$PREVIEW" --validate-site "$TMP/bad-v2-alias"
assert_exit 1 "bad(v2 shadowing alias): exits nonzero"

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

make_site "$TMP/sym-cand" "$V1_BASE_PY"
"$TEST_PYTHON" -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p)); d["commit"][0]="cccccccc"; json.dump(d,open(p,"w"))' "$TMP/sym-cand/map-data.json"
if "$TEST_PYTHON" -c 'import os, sys; os.symlink(sys.argv[1], sys.argv[2])' "$TMP/v1-base/index.html" "$TMP/sym-cand/leak" 2>/dev/null && [ -L "$TMP/sym-cand/leak" ]; then
  run "$TEST_PYTHON" "$PREVIEW" \
    --base-site "$TMP/v1-base" --candidate-site "$TMP/sym-cand" \
    --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
    --out "$TMP/out-sym"
  assert_exit 1 "symlink in candidate site is rejected"
  assert_file_absent "$TMP/out-sym/site/leak" "rejected symlink is not copied"
else
  skip "symlinks are unavailable on this host"
fi

make_site "$TMP/fifo-cand" "$V1_BASE_PY"
"$TEST_PYTHON" -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p)); d["commit"][0]="cccccccc"; json.dump(d,open(p,"w"))' "$TMP/fifo-cand/map-data.json"
if "$TEST_PYTHON" -c 'import os, sys; os.mkfifo(sys.argv[1])' "$TMP/fifo-cand/pipe" 2>/dev/null; then
  run "$TEST_PYTHON" "$PREVIEW" \
    --base-site "$TMP/v1-base" --candidate-site "$TMP/fifo-cand" \
    --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
    --out "$TMP/out-fifo"
  assert_exit 1 "non-regular file in candidate site is rejected"
else
  skip "FIFOs (mkfifo) are unavailable on this platform"
fi

run "$TEST_PYTHON" "$PREVIEW" \
  --base-site "$TMP/v1-base" --candidate-site "$TMP/v1-same" \
  --base-sha "$BASE_SHA" --head-sha "$HEAD_SHA" --candidate-sha "$CAND_SHA" \
  --out "$TMP/v1-same/nested-out"
assert_exit 1 "output directory inside candidate input is rejected"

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

# Helper: parse GitHub Actions workflow using PyYAML safe_load when available, else stdlib fallback.
WF_PARSER_PY='
import json, re, sys

def _strip_yaml_comment(val):
    in_sq = False
    in_dq = False
    i = 0
    while i < len(val):
        ch = val[i]
        if ch == "\x27" and not in_dq:
            in_sq = not in_sq
        elif ch == "\"" and not in_sq:
            if not (i > 0 and val[i - 1] == "\\"):
                in_dq = not in_dq
        elif ch == "#" and not in_sq and not in_dq and (i == 0 or val[i - 1].isspace()):
            return val[:i].rstrip()
        i += 1
    return val.rstrip()

def _clean_scalar(val):
    val = _strip_yaml_comment(val.strip())
    if len(val) >= 2 and ((val[0] == "\x27" and val[-1] == "\x27") or (val[0] == "\"" and val[-1] == "\"")):
        return val[1:-1]
    return val

def parse_steps(lines, start_idx, base_indent):
    steps = []
    i = start_idx
    while i < len(lines):
        raw = lines[i]
        if not raw.strip() or raw.lstrip().startswith("#"):
            i += 1
            continue
        indent = len(raw) - len(raw.lstrip(" "))
        if indent < base_indent:
            break
        if indent == base_indent and raw.lstrip(" ").startswith("- "):
            step = {}
            rest = raw.lstrip(" ")[2:].strip()
            if ":" in rest:
                k, v = rest.split(":", 1)
                step[k.strip()] = _clean_scalar(v)
            i += 1
            item_indent = base_indent + 2
            while i < len(lines):
                r2 = lines[i]
                if not r2.strip() or r2.lstrip().startswith("#"):
                    i += 1
                    continue
                in2 = len(r2) - len(r2.lstrip(" "))
                if in2 < item_indent or (in2 == base_indent and r2.lstrip(" ").startswith("- ")):
                    break
                s2 = r2.strip()
                if re.match(r"run:\s*\|", s2):
                    i += 1
                    block = []
                    block_indent = None
                    while i < len(lines):
                        rb = lines[i]
                        if not rb.strip():
                            block.append("")
                            i += 1
                            continue
                        bin2 = len(rb) - len(rb.lstrip(" "))
                        if bin2 <= in2:
                            break
                        if block_indent is None:
                            block_indent = bin2
                        block.append(rb[block_indent:] if len(rb) >= block_indent else rb.lstrip())
                        i += 1
                    step["run"] = "\n".join(block) + "\n"
                    continue
                if ":" in s2:
                    k, v = s2.split(":", 1)
                    k = k.strip()
                    v = _strip_yaml_comment(v.strip())
                    if v == "" or v == ">":
                        i += 1
                        sub = {}
                        while i < len(lines):
                            rs = lines[i]
                            if not rs.strip() or rs.lstrip().startswith("#"):
                                i += 1
                                continue
                            sin = len(rs) - len(rs.lstrip(" "))
                            if sin <= in2:
                                break
                            ss = rs.strip()
                            if ":" in ss:
                                sk, sv = ss.split(":", 1)
                                sub[sk.strip()] = _clean_scalar(sv)
                            i += 1
                        step[k] = sub
                        continue
                    step[k] = _clean_scalar(v)
                i += 1
            steps.append(step)
            continue
        i += 1
    return steps

def parse_workflow(path):
    text = open(path, encoding="utf-8").read()
    try:
        import yaml
        doc = yaml.safe_load(text)
        if isinstance(doc, dict) and isinstance(doc.get("jobs"), dict):
            return doc["jobs"]
    except ImportError:
        pass
    lines = text.splitlines()
    jobs = {}
    in_jobs = False
    cur_job = None
    i = 0
    while i < len(lines):
        raw = lines[i]
        s = raw.strip()
        if not s or s.startswith("#"):
            i += 1
            continue
        indent = len(raw) - len(raw.lstrip(" "))
        if indent == 0:
            in_jobs = (s == "jobs:")
            cur_job = None
        elif in_jobs and indent == 2 and s.endswith(":"):
            cur_job = s[:-1]
            jobs[cur_job] = {"steps": []}
        elif in_jobs and cur_job and indent == 4:
            if s.startswith("if:"):
                jobs[cur_job]["if"] = _clean_scalar(s.split(":", 1)[1])
            elif s.startswith("continue-on-error:"):
                jobs[cur_job]["continue-on-error"] = _clean_scalar(s.split(":", 1)[1])
            elif s.startswith("timeout-minutes:"):
                jobs[cur_job]["timeout-minutes"] = int(_clean_scalar(s.split(":", 1)[1]))
            elif s == "steps:":
                jobs[cur_job]["steps"] = parse_steps(lines, i + 1, 6)
        i += 1
    return jobs
'

if [ "${_MAP_PREVIEW_SKIP_WF_SIM:-0}" -eq 0 ]; then
  begin_case "workflow: map-preview.yml executes real steps, enforces trust boundaries, and skips upload on failure"
  assert_file_exists "$PREVIEW_WF" "map-preview.yml exists"
  assert_eq "True" "$("$TEST_PYTHON" -c "$WF_PARSER_PY"'
wf_text = open(sys.argv[1], encoding="utf-8").read()
jobs = parse_workflow(sys.argv[1])
job = jobs["preview"]
steps = job["steps"]
by_name = {s.get("name", s.get("uses", f"step-{idx}")): s for idx, s in enumerate(steps)}
has_pr_types = all(t in wf_text for t in ("opened", "synchronize", "reopened", "ready_for_review"))
no_path_filter = not re.search(r"^\s*paths(-ignore)?:", wf_text, re.M)
no_priv = "pull_request_target" not in wf_text and "workflow_run" not in wf_text
read_only = re.search(r"^\s*contents:\s*read\b", wf_text, re.M) is not None
no_writes = all(w not in wf_text for w in ("pages: write", "id-token: write", "contents: write", "pull-requests: write")) and not re.search(r"\$\{\{\s*secrets\.", wf_text)
no_env = not re.search(r"^\s*environment:", wf_text, re.M)
per_pr_cancel = "map-preview-${{ github.event.pull_request.number }}" in wf_text and "cancel-in-progress: true" in wf_text
checkouts = [s for s in steps if s.get("uses") == "actions/checkout@v4"]
base_co = next(s["with"] for s in checkouts if s["with"]["path"] == "base")
cand_co = next(s["with"] for s in checkouts if s["with"]["path"] == "candidate")
upload = next(s for s in steps if s.get("uses") == "actions/upload-artifact@v4")
pub_ok = by_name["Publish job summary"]
pub_fail = by_name["Publish failure summary"]
print(all([
    has_pr_types, no_path_filter, no_priv, read_only, no_writes, no_env,
    int(job["timeout-minutes"]) == 5, per_pr_cancel,
    str(base_co["fetch-depth"]) == "1", str(base_co["persist-credentials"]).lower() == "false",
    base_co["ref"] == "${{ github.event.pull_request.base.sha }}",
    str(cand_co["fetch-depth"]) == "2", str(cand_co["persist-credentials"]).lower() == "false",
    cand_co["ref"] == "${{ github.sha }}",
    pub_ok.get("if") == "success()",
    pub_fail.get("if") == "failure()",
    upload.get("if") == "success()",
    str(upload["with"]["retention-days"]) == "7",
    upload["with"]["path"] == "${{ runner.temp }}/preview-out",
    all(x not in wf_text for x in ("playwright", "gh pr comment", "git push", "github-script")),
]))' "$PREVIEW_WF")" \
    "map-preview.yml declares read-only permissions, dual checkouts, per-step success/failure gates, and bounded upload"

  # Extract real step scripts from map-preview.yml into $WF_SIM/scripts/
  WF_SIM="$TMP/wf-sim"
  WF_ORIGIN="$(fixture_repo)"
  mkdir -p "$WF_SIM/scripts"
  "$TEST_PYTHON" -c "$WF_PARSER_PY"'
import pathlib, sys
steps = parse_workflow(sys.argv[1])["preview"]["steps"]
out = pathlib.Path(sys.argv[2])
for s in steps:
    if "name" in s and "run" in s:
        slug = re.sub(r"[^a-z0-9]+", "_", s["name"].lower()).strip("_")
        (out / f"{slug}.sh").write_text(s["run"], encoding="utf-8")
' "$PREVIEW_WF" "$WF_SIM/scripts"

  mkdir -p "$WF_ORIGIN/docs/map" "$WF_ORIGIN/.agents/skills" "$WF_ORIGIN/.claude-plugin" "$WF_ORIGIN/scripts" "$WF_ORIGIN/tests"
  cp -R "$REPO_ROOT/docs/map/." "$WF_ORIGIN/docs/map/"
  cp -R "$REPO_ROOT/.agents/skills/." "$WF_ORIGIN/.agents/skills/"
  cp "$REPO_ROOT/.claude-plugin/plugin.json" "$WF_ORIGIN/.claude-plugin/plugin.json"
  cp "$REPO_ROOT/scripts/build-map.py" "$WF_ORIGIN/scripts/build-map.py"
  for mod in map_assets.py map_inventory.py; do
    [ -f "$REPO_ROOT/scripts/$mod" ] && cp "$REPO_ROOT/scripts/$mod" "$WF_ORIGIN/scripts/$mod"
  done
  printf '# Agent\n' > "$WF_ORIGIN/AGENTS.md"
  git -C "$WF_ORIGIN" checkout -qb base-branch
  git -C "$WF_ORIGIN" add -A && git -C "$WF_ORIGIN" commit -qm base
  SIM_BASE="$(git -C "$WF_ORIGIN" rev-parse HEAD)"

  git -C "$WF_ORIGIN" checkout -qb pr-branch
  mkdir -p "$WF_ORIGIN/.agents/skills/extra-skill"
  printf -- '---\nname: extra-skill\ndescription: Added in PR\n---\n' > "$WF_ORIGIN/.agents/skills/extra-skill/SKILL.md"
  cp "$PREVIEW" "$WF_ORIGIN/scripts/map_preview.py"
  cp "$REPO_ROOT/tests/lib.sh" "$WF_ORIGIN/tests/lib.sh"
  cp "$REPO_ROOT/tests/test-map-preview.sh" "$WF_ORIGIN/tests/test-map-preview.sh"
  cp "$PREVIEW_WF" "$WF_ORIGIN/.github/workflows/map-preview.yml" 2>/dev/null || { mkdir -p "$WF_ORIGIN/.github/workflows"; cp "$PREVIEW_WF" "$WF_ORIGIN/.github/workflows/map-preview.yml"; }
  cp "$PAGES_WF" "$WF_ORIGIN/.github/workflows/map.yml"
  git -C "$WF_ORIGIN" add -A && git -C "$WF_ORIGIN" commit -qm head
  SIM_HEAD="$(git -C "$WF_ORIGIN" rev-parse HEAD)"

  git -C "$WF_ORIGIN" checkout -q -b pr-merge "$SIM_BASE"
  git -C "$WF_ORIGIN" merge --no-ff -qm "merge PR" "$SIM_HEAD"
  SIM_CAND="$(git -C "$WF_ORIGIN" rev-parse HEAD)"

  reset_ws() {
    local name="$1"
    rm -rf "$WF_SIM/$name"
    mkdir -p "$WF_SIM/$name/ws" "$WF_SIM/$name/rt"
    git clone -q --depth 1 --branch base-branch "file://$WF_ORIGIN" "$WF_SIM/$name/ws/base"
    git clone -q --depth 2 --branch pr-merge "file://$WF_ORIGIN" "$WF_SIM/$name/ws/candidate"
    : > "$WF_SIM/$name/summary.md"
  }

  run_wf_step() {
    local case_dir="$1" script_name="$2" base_sha="$3" head_sha="$4" cand_sha="$5"
    run env \
      RUNNER_TEMP="$WF_SIM/$case_dir/rt" \
      GITHUB_STEP_SUMMARY="$WF_SIM/$case_dir/summary.md" \
      BASE_SHA="$base_sha" \
      HEAD_SHA="$head_sha" \
      CANDIDATE_SHA="$cand_sha" \
      _MAP_PREVIEW_SKIP_WF_SIM=1 \
      bash -c 'cd "$1" && bash "$2"' _ "$WF_SIM/$case_dir/ws" "$WF_SIM/scripts/$script_name"
  }

  # 1. Happy path executing real Verify, Build (with --fixtures and artifact gate), and Publish job summary
  reset_ws "ok"
  run_wf_step "ok" "verify_candidate_merge_commit.sh" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
  assert_exit 0 "real Verify step passes for exact merge commit and parents"
  run_wf_step "ok" "build_snapshots_and_generate_preview.sh" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
  assert_exit 0 "real Build step (with --fixtures and artifact gate) succeeds"
  assert_contains "$output" "::stop-commands::" "Build step enables stop-commands guard around untrusted output"
  run_wf_step "ok" "publish_job_summary.sh" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
  assert_exit 0 "real Publish job summary step succeeds"
  assert_file_contains "$WF_SIM/ok/summary.md" "Event provenance" "job summary carries workflow-controlled provenance header"
  assert_file_contains "$WF_SIM/ok/summary.md" "Untrusted PR artifact" "job summary labels entire artifact as untrusted PR content"
  assert_file_exists "$WF_SIM/ok/rt/preview-out/index.html" "happy path produces preview-out/index.html for if:success upload"

  # 2. Parent mismatch via real Verify + Publish failure summary
  reset_ws "bad_parents"
  run_wf_step "bad_parents" "verify_candidate_merge_commit.sh" "$SIM_HEAD" "$SIM_BASE" "$SIM_CAND"
  assert_exit 1 "real Verify step fails on swapped base/head parents"
  run_wf_step "bad_parents" "publish_failure_summary.sh" "$SIM_HEAD" "$SIM_BASE" "$SIM_CAND"
  assert_exit 0 "failure summary runs after Verify failure"
  assert_file_contains "$WF_SIM/bad_parents/summary.md" "merge-verification" "failure summary names merge-verification stage"
  assert_file_absent "$WF_SIM/bad_parents/rt/preview-out/index.html" "parent mismatch skips preview-out creation"

  # 3. Base build failure + workflow command injection defense
  reset_ws "bad_base"
  printf 'import sys; print("::error::spoofed-from-base"); sys.exit(1)\n' > "$WF_SIM/bad_base/ws/base/scripts/build-map.py"
  run_wf_step "bad_base" "build_snapshots_and_generate_preview.sh" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
  assert_exit 1 "real Build step fails when base build fails"
  assert_contains "$output" "[cmd] ::error::spoofed-from-base" "runner command output from untrusted script is neutralized"
  run_wf_step "bad_base" "publish_failure_summary.sh" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
  assert_file_contains "$WF_SIM/bad_base/summary.md" "base-build" "failure summary names base-build stage"
  assert_file_absent "$WF_SIM/bad_base/rt/preview-out/index.html" "base build failure produces no preview-out"

  # 4. Candidate build failure
  reset_ws "bad_cand"
  printf 'import sys; sys.exit(1)\n' > "$WF_SIM/bad_cand/ws/candidate/scripts/build-map.py"
  run_wf_step "bad_cand" "build_snapshots_and_generate_preview.sh" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
  assert_exit 1 "real Build step fails when candidate build fails"
  run_wf_step "bad_cand" "publish_failure_summary.sh" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
  assert_file_contains "$WF_SIM/bad_cand/summary.md" "candidate-build" "failure summary names candidate-build stage"
  assert_file_absent "$WF_SIM/bad_cand/rt/preview-out/index.html" "candidate build failure produces no preview-out"

  # 5. Snapshot comparison/validation failure (candidate drops index.html)
  reset_ws "bad_val"
  rm "$WF_SIM/bad_val/ws/candidate/docs/map/index.html"
  git -C "$WF_SIM/bad_val/ws/candidate" add -A
  run_wf_step "bad_val" "build_snapshots_and_generate_preview.sh" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
  assert_exit 1 "real Build step fails when comparator rejects missing index.html"
  run_wf_step "bad_val" "publish_failure_summary.sh" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
  assert_file_contains "$WF_SIM/bad_val/summary.md" "snapshot-compare" "failure summary names snapshot-compare stage"
  assert_file_absent "$WF_SIM/bad_val/rt/preview-out/index.html" "validation failure produces no preview-out"

  # 6. Independent artifact-gate negative tests with already-generated invalid preview-out
  run_tampered_gate() {
    local case_name="$1" inject_py="$2"
    reset_ws "$case_name"
    cp "$WF_SIM/$case_name/ws/candidate/scripts/map_preview.py" "$WF_SIM/$case_name/ws/candidate/scripts/_real_map_preview.py"
    cat > "$WF_SIM/$case_name/ws/candidate/scripts/map_preview.py" <<PY
import os, pathlib, subprocess, sys
if "--out" not in sys.argv or pathlib.Path(sys.argv[sys.argv.index("--out") + 1]).name != "preview-out":
    real = str(pathlib.Path(__file__).with_name("_real_map_preview.py"))
    raise SystemExit(subprocess.call([sys.executable, real, *sys.argv[1:]]))
out = pathlib.Path(sys.argv[sys.argv.index("--out") + 1])
(out / "site").mkdir(parents=True, exist_ok=True)
for rel, text in (("summary.md", "ok\\n"), ("diff.json", "{}\\n"), ("index.html", "<html></html>\\n"), ("site/index.html", "<html></html>\\n"), ("site/map-data.json", "{}\\n")):
    (out / rel).write_text(text, encoding="utf-8")
$inject_py
PY
    run_wf_step "$case_name" "build_snapshots_and_generate_preview.sh" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
    assert_exit 1 "artifact-gate($case_name): Build step fails when preview-out violates gate"
    run_wf_step "$case_name" "publish_failure_summary.sh" "$SIM_BASE" "$SIM_HEAD" "$SIM_CAND"
    assert_file_contains "$WF_SIM/$case_name/summary.md" "artifact-gate" "artifact-gate($case_name): failure summary names artifact-gate stage"
    assert_file_contains "$WF_SIM/$case_name/summary.md" "Preview upload skipped" "artifact-gate($case_name): failure summary notes upload skipped"
    assert_file_absent "$WF_SIM/$case_name/rt/preview-out/index.html" "artifact-gate($case_name): removes invalid preview-out"
  }

  if "$TEST_PYTHON" -c 'import os, sys; os.symlink(sys.argv[1], sys.argv[2])' "$TMP/v1-base/index.html" "$TMP/probe-gate-link" 2>/dev/null && [ -L "$TMP/probe-gate-link" ]; then
    rm -f "$TMP/probe-gate-link"
    run_tampered_gate "gate_symlink" 'os.symlink("index.html", out / "leak")'
  else
    rm -f "$TMP/probe-gate-link"
    skip "artifact-gate(gate_symlink): symlinks are unavailable on this host"
  fi
  if "$TEST_PYTHON" -c 'import os, sys; sys.exit(0 if hasattr(os, "mkfifo") else 1)'; then
    run_tampered_gate "gate_fifo" 'os.mkfifo(out / "pipe")'
  else
    skip "artifact-gate(gate_fifo): FIFOs (mkfifo) are unavailable on this platform"
  fi
  run_tampered_gate "gate_oversized" '(out / "site" / "huge.bin").write_bytes(b"x" * (15 * 1024 * 1024 + 1))'
  run_tampered_gate "gate_missing_req" '(out / "site" / "index.html").unlink()'

  begin_case "pages: map.yml evaluates parsed job guard, enforces step propagation, and skips upload on failure"
  assert_file_exists "$PAGES_WF" "map.yml exists"
  assert_eq "True" "$("$TEST_PYTHON" -c "$WF_PARSER_PY"'
import subprocess
wf_text = open(sys.argv[1], encoding="utf-8").read()
job = parse_workflow(sys.argv[1])["deploy"]
if_expr = job["if"]

def eval_gha_if(expr, ref, event_name, has_pages):
    py_expr = (
        expr.replace("&&", " and ")
            .replace("||", " or ")
            .replace("github.ref", repr(ref))
            .replace("github.event_name", repr(event_name))
            .replace("github.event.repository.has_pages", repr(has_pages))
    )
    return bool(eval(py_expr, {"__builtins__": {}}, {}))

guard_ok = (
    eval_gha_if(if_expr, "refs/heads/master", "push", True) is True
    and eval_gha_if(if_expr, "refs/heads/master", "push", False) is False
    and eval_gha_if(if_expr, "refs/heads/master", "workflow_dispatch", False) is True
    and eval_gha_if(if_expr, "refs/heads/feature", "workflow_dispatch", True) is False
    and eval_gha_if(if_expr, "refs/heads/feature", "workflow_dispatch", False) is False
)

steps = job["steps"]
runs = [s.get("run", "").strip() for s in steps]
uses = [s.get("uses", "") for s in steps]
build_idx = runs.index("python3 scripts/build-map.py _site")
val_idx = runs.index("python3 scripts/map_preview.py --validate-site _site")
up_idx = uses.index("actions/upload-pages-artifact@v3")
dep_idx = uses.index("actions/deploy-pages@v4")

assert "continue-on-error" not in job, "deploy job must not set continue-on-error"
for idx, step in enumerate(steps):
    assert "continue-on-error" not in step, f"deploy step {idx} must omit continue-on-error"
assert "if" not in steps[up_idx] and "if" not in steps[dep_idx], "upload/deploy must keep default success() gating"
order_ok = build_idx < val_idx < up_idx < dep_idx
keeps_conc = "group: map" in wf_text and "cancel-in-progress: true" in wf_text
no_pr_artifacts = "download-artifact" not in wf_text and "preview-out" not in wf_text

import shutil, json, pathlib
bash_bin = shutil.which("bash") or "bash"

def simulate_deploy_job(repo_dir, mutate_after_build=None):
    job_failed = False
    scheduled_uses = []
    failures = []
    for idx, step in enumerate(steps):
        cond = step.get("if", "success()").strip()
        if cond in ("success()", "${{ success() }}"):
            should_step = not job_failed
        elif cond in ("always()", "${{ always() }}"):
            should_step = True
        elif cond in ("failure()", "${{ failure() }}"):
            should_step = job_failed
        else:
            should_step = False
        if not should_step:
            continue
        if "uses" in step:
            scheduled_uses.append(step["uses"])
        if "run" in step:
            res = subprocess.run([bash_bin, "-c", step["run"]], cwd=repo_dir, capture_output=True, text=True)
            if idx == build_idx and res.returncode == 0 and mutate_after_build is not None:
                mutate_after_build(repo_dir)
            if res.returncode != 0:
                job_failed = True
                failures.append((idx, step["run"].strip(), res.returncode, res.stderr.strip(), res.stdout.strip()))
    return job_failed, scheduled_uses, failures

sim_base = pathlib.Path(sys.argv[2])

# 1. Clean master run schedules upload and deploy
ok_dir = sim_base / "ok"
shutil.copytree(sys.argv[3], ok_dir)
failed_ok, uses_ok, failures_ok = simulate_deploy_job(str(ok_dir))
assert not failed_ok, f"deploy job failed unexpectedly: {failures_ok}"
assert "actions/upload-pages-artifact@v3" in uses_ok and "actions/deploy-pages@v4" in uses_ok

# 2. Missing index.html stops validate step and prevents upload/deploy scheduling
bad_idx_dir = sim_base / "bad_idx"
shutil.copytree(sys.argv[3], bad_idx_dir)
failed_idx, uses_idx, _ = simulate_deploy_job(str(bad_idx_dir), lambda d: (pathlib.Path(d) / "_site" / "index.html").unlink())
assert failed_idx, "validate-site must fail the job when index.html is missing"
assert "actions/upload-pages-artifact@v3" not in uses_idx and "actions/deploy-pages@v4" not in uses_idx

# 3. Duplicate skill placement stops validate step and prevents upload/deploy scheduling
bad_dup_dir = sim_base / "bad_dup"
shutil.copytree(sys.argv[3], bad_dup_dir)
def add_dup(d):
    p = pathlib.Path(d) / "_site" / "map-data.json"
    data = json.loads(p.read_text(encoding="utf-8"))
    data["phases"][0]["skills"].append(data["core"]["skills"][0])
    p.write_text(json.dumps(data), encoding="utf-8")
failed_dup, uses_dup, _ = simulate_deploy_job(str(bad_dup_dir), add_dup)
assert failed_dup, "validate-site must fail the job on duplicate placement"
assert "actions/upload-pages-artifact@v3" not in uses_dup and "actions/deploy-pages@v4" not in uses_dup

print(all([guard_ok, order_ok, keeps_conc, no_pr_artifacts]))' "$PAGES_WF" "$TMP/pages-sim-runs" "$WF_SIM/ok/ws/candidate")" \
    "map.yml parsed guard and job scheduler enforce master rules and prevent upload/deploy on validation failure"
fi

finish
