#!/usr/bin/env bash
. "$(dirname "$0")/lib.sh"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
under_test scripts/install-antigravity.py >/dev/null
BOX="$(fixture_dir)"
mkdir -p "$BOX/bin" "$BOX/output-parent"
cat > "$BOX/bin/agy" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$AGY_CALLS"
case "${AGY_MODE:-clean}" in
  warning) printf '{"findings":[{"severity":"warning","message":"fixture warning"}]}\n' ;;
  error) printf '{"findings":[{"severity":"error","message":"fixture error"}]}\n' ;;
  malformed) printf 'not-json\n' ;;
  failed) printf 'validator failed\n' >&2; exit 7 ;;
  *) printf '{"findings":[]}\n' ;;
esac
STUB
chmod +x "$BOX/bin/agy"
export AGY_CALLS="$BOX/calls"
export PATH="$BOX/bin:$PATH"
TARGET="$BOX/output-parent/package with spaces"
python3 scripts/install-antigravity.py --package "$TARGET"
RC=$?
assert_eq 0 "$RC" "package: valid package mode succeeds"
assert_file_exists "$TARGET/plugin.json" "package: projected manifest exists"
assert_file_exists "$TARGET/hooks.json" "package: native hook declarations are at root"
assert_file_exists "$TARGET/hooks/antigravity.py" "package: native adapter is in hook sibling"
assert_file_exists "$TARGET/.jplugin-install.json" "package: exact ownership record exists"
python3 - "$TARGET" <<'PY'
import hashlib, json, os, sys
from pathlib import Path
root=Path(sys.argv[1])
manifest=json.load(open(root/'plugin.json', encoding='utf-8'))
source=json.load(open('.claude-plugin/plugin.json', encoding='utf-8'))
source.pop('skills')
assert manifest == source
record=json.load(open(root/'.jplugin-install.json', encoding='utf-8'))
assert set(record)=={'schema','plugin','version','files'}
assert record['schema']=='jplugin-antigravity/1' and record['plugin']=='jplugin'
assert record['version']==manifest['version']
actual={p.relative_to(root).as_posix() for p in root.rglob('*') if p.is_file() and p.name!='.jplugin-install.json'}
assert set(record['files'])==actual
for rel,digest in record['files'].items():
    assert hashlib.sha256((root/rel).read_bytes()).hexdigest()==digest
assert (root/'graphify.pin').read_bytes()==Path('.agents/graphify.pin').read_bytes()
assert (root/'hooks/graphify.pin').read_bytes()==Path('.agents/graphify.pin').read_bytes()
for src in Path('.agents/skills').rglob('*'):
    if src.is_file(): assert (root/'skills'/src.relative_to('.agents/skills')).read_bytes()==src.read_bytes()
PY
assert_eq 0 "$?" "package: runtime bytes, metadata, record and both pins match"
assert_file_contains "$AGY_CALLS" 'plugin validate' "package: strict native validator is invoked"
assert_file_contains "$AGY_CALLS" '--strict --json' "package: validator uses strict JSON mode"
python3 scripts/install-antigravity.py --package "$TARGET" >/dev/null 2>&1
assert_eq 1 "$?" "package: existing destination is refused"
assert_file_exists "$TARGET/plugin.json" "package: refused rerun leaves package intact"

AGY_MODE=warning; export AGY_MODE
BAD="$BOX/output-parent/rejected"
python3 scripts/install-antigravity.py --package "$BAD" >/dev/null 2>&1
assert_eq 1 "$?" "package: validator warning rejects staging"
assert_file_absent "$BAD" "package: failed validation leaves no destination"
for mode in error malformed failed; do
  AGY_MODE="$mode"; export AGY_MODE
  BAD="$BOX/output-parent/rejected-$mode"
  python3 scripts/install-antigravity.py --package "$BAD" >/dev/null 2>&1
  assert_eq 1 "$?" "package: validator $mode response rejects staging"
  assert_file_absent "$BAD" "package: validator $mode response leaves no destination"
done
python3 - "$REPO/scripts/install-antigravity.py" "$TARGET" <<'TIMEOUT_PY'
import importlib.util
import subprocess
import sys
from pathlib import Path
spec=importlib.util.spec_from_file_location("installer", sys.argv[1])
module=importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
module.shutil.which=lambda name: "/fixture/agy" if name=="agy" else "/bin/bash"
module.subprocess.run=lambda *args, **kwargs: (_ for _ in ()).throw(subprocess.TimeoutExpired("agy", 30))
try:
    module.validate(Path(sys.argv[2]))
except module.InstallError as exc:
    assert "timed out" in str(exc)
else:
    raise AssertionError("validator timeout was not rejected")
TIMEOUT_PY
assert_eq 0 "$?" "package: validator timeout rejects without hanging"
finish
