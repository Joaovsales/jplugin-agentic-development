#!/usr/bin/env bash
. "$(dirname "$0")/lib.sh"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
under_test scripts/install-antigravity.py >/dev/null
under_test scripts/verify-antigravity.sh >/dev/null
BOX="$(fixture_dir)"
mkdir -p "$BOX/bin" "$BOX/output-parent"
cat > "$BOX/bin/agy" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$AGY_CALLS"
if [ "$1" = plugin ] && [ "$2" = list ]; then
  [ "${AGY_MODE:-clean}" != inventory-failed ] || { printf 'inventory unavailable\n' >&2; exit 7; }
  printf '%s\n' "${AGY_INVENTORY:-[]}"
  exit 0
fi
case "${AGY_MODE:-clean}" in
  warning) printf '{"findings":[{"severity":"warning","message":"fixture warning"}]}\n' ;;
  error) printf '{"findings":[{"severity":"error","message":"fixture error"}]}\n' ;;
  malformed) printf 'not-json\n' ;;
  failed) printf 'validator failed\n' >&2; exit 7 ;;
  *) printf '{"findings":[]}\n' ;;
esac
STUB
chmod +x "$BOX/bin/agy"
exe_shim "$BOX/bin/agy"
export AGY_CALLS="$BOX/calls"
PATH="$BOX/bin:$PATH"
TARGET="$BOX/output-parent/package with spaces"
"$TEST_PYTHON" scripts/install-antigravity.py --package "$TARGET"
RC=$?
assert_eq 0 "$RC" "package: valid package mode succeeds"
assert_file_exists "$TARGET/plugin.json" "package: projected manifest exists"
assert_file_exists "$TARGET/hooks.json" "package: native hook declarations are at root"
assert_file_exists "$TARGET/hooks/antigravity.py" "package: native adapter is in hook sibling"
assert_file_exists "$TARGET/.jplugin-install.json" "package: exact ownership record exists"
PIN="$(cat .agents/graphify.pin)"
mkdir -p "$BOX/graphify-bin"
cat > "$BOX/graphify-bin/graphify" <<'GRAPHIFY'
#!/usr/bin/env bash
case "$1" in --help) exit 0 ;; --version) printf 'graphify %s\n' "$GRAPHIFY_VERSION" ;; *) exit 0 ;; esac
GRAPHIFY
chmod +x "$BOX/graphify-bin/graphify"
exe_shim "$BOX/graphify-bin/graphify"
GRAPH_PROJECT="$BOX/graphify-project"; mkdir -p "$GRAPH_PROJECT/nested"; git -C "$GRAPH_PROJECT" init -q
GRAPH_OUT="$(cd "$GRAPH_PROJECT/nested" && PATH="$BOX/graphify-bin:$PATH" HOME="$BOX/graph-home" GRAPHIFY_VERSION="$PIN" JPLUGIN_ROOT="$TARGET" bash "$TARGET/hooks/session-start.sh" 2>&1)"
assert_not_contains "$GRAPH_OUT" 'code graph: broken' "package: relocated graphify pin resolves in installed runtime"
assert_not_contains "$GRAPH_OUT" 'code graph: version drift' "package: matching graphify CLI version is accepted"
"$TEST_PYTHON" - "$TARGET" <<'PY'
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
"$TEST_PYTHON" scripts/install-antigravity.py --package "$TARGET" >/dev/null 2>&1
assert_eq 1 "$?" "package: existing destination is refused"
assert_file_exists "$TARGET/plugin.json" "package: refused rerun leaves package intact"

AGY_MODE=warning; export AGY_MODE
BAD="$BOX/output-parent/rejected"
"$TEST_PYTHON" scripts/install-antigravity.py --package "$BAD" >/dev/null 2>&1
assert_eq 1 "$?" "package: validator warning rejects staging"
assert_file_absent "$BAD" "package: failed validation leaves no destination"
for mode in error malformed failed; do
  AGY_MODE="$mode"; export AGY_MODE
  BAD="$BOX/output-parent/rejected-$mode"
  "$TEST_PYTHON" scripts/install-antigravity.py --package "$BAD" >/dev/null 2>&1
  assert_eq 1 "$?" "package: validator $mode response rejects staging"
  assert_file_absent "$BAD" "package: validator $mode response leaves no destination"
done
"$TEST_PYTHON" - "$REPO/scripts/install-antigravity.py" "$TARGET" <<'TIMEOUT_PY'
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

AGY_MODE=clean; export AGY_MODE
WORKSPACE="$BOX/workspace"
mkdir -p "$WORKSPACE/.agents" "$WORKSPACE/subdir"
git -C "$WORKSPACE" init -q
git -C "$WORKSPACE" -c user.name=Fixture -c user.email=fixture@example.invalid commit --allow-empty -qm fixture
printf 'personal skill\n' > "$WORKSPACE/.agents/skills-mine"
printf '{"thirdParty":true}\n' > "$WORKSPACE/.agents/plugins.json"
printf '{"hooks":{"other":[],"third-party-hook":[{"type":"command","command":"keep-me"}]}}\n' > "$WORKSPACE/.agents/hooks.json"
printf '{"skills":{"third-party-skill":"keep-me"}}\n' > "$WORKSPACE/.agents/skills.json"
printf '{"thirdPartyConfig":true}\n' > "$WORKSPACE/.agents/config.json"
printf 'project instructions\n' > "$WORKSPACE/AGENTS.md"
cp -a "$WORKSPACE/.agents" "$BOX/agents-before"
cp "$WORKSPACE/AGENTS.md" "$BOX/agents-md-before"
AGY_INVENTORY='[]'; export AGY_INVENTORY
OUT="$("$TEST_PYTHON" scripts/install-antigravity.py --workspace "$WORKSPACE" --preview 2>&1)"; RC=$?
assert_eq 0 "$RC" "scope: preview succeeds with seeded registries"
for registry in plugins.json hooks.json skills.json config.json; do
  assert_files_identical "$BOX/agents-before/$registry" "$WORKSPACE/.agents/$registry" "scope: preview leaves $registry byte-identical"
done
"$TEST_PYTHON" scripts/install-antigravity.py --workspace "$WORKSPACE"
assert_eq 0 "$?" "scope: explicit Git workspace installs successfully"
assert_file_exists "$WORKSPACE/.agents/plugins/jplugin/plugin.json" "scope: bundle is rooted under .agents/plugins/jplugin"
assert_file_contains "$WORKSPACE/.agents/skills-mine" 'personal skill' "scope: neighboring project skill survives"
assert_file_contains "$WORKSPACE/.agents/plugins.json" 'thirdParty' "scope: project plugin registry survives"
assert_file_contains "$WORKSPACE/.agents/hooks.json" 'other' "scope: project hook registry survives"
assert_file_contains "$WORKSPACE/.agents/hooks.json" 'third-party-hook' "scope: named third-party hook survives"
for registry in plugins.json hooks.json skills.json config.json; do
  assert_files_identical "$BOX/agents-before/$registry" "$WORKSPACE/.agents/$registry" "scope: install leaves $registry byte-identical"
done
assert_eq "$(cat "$BOX/agents-md-before")" "$(cat "$WORKSPACE/AGENTS.md")" "scope: installation leaves instructions unchanged"
BEFORE_RECORD="$(sha256sum "$WORKSPACE/.agents/plugins/jplugin/.jplugin-install.json" | cut -d' ' -f1)"
"$TEST_PYTHON" scripts/install-antigravity.py --workspace "$WORKSPACE" >/dev/null
assert_eq 0 "$?" "scope: identical reinstall succeeds"
assert_eq "$BEFORE_RECORD" "$(sha256sum "$WORKSPACE/.agents/plugins/jplugin/.jplugin-install.json" | cut -d' ' -f1)" "scope: identical reinstall writes no changed record"
for registry in plugins.json hooks.json skills.json config.json; do
  assert_files_identical "$BOX/agents-before/$registry" "$WORKSPACE/.agents/$registry" "scope: reinstall leaves $registry byte-identical"
done
"$TEST_PYTHON" scripts/install-antigravity.py --workspace "$WORKSPACE/subdir" >/dev/null 2>&1
assert_eq 1 "$?" "scope: nested workspace argument is refused"
USERPROFILE="$(native_path "$BOX/user-home")" HOME="$BOX/user-home" "$TEST_PYTHON" scripts/install-antigravity.py >/dev/null
assert_eq 0 "$?" "scope: no scope flag installs in user scope"
assert_file_exists "$BOX/user-home/.gemini/config/plugins/jplugin/plugin.json" "scope: default target is user plugin directory"

PREVIEW="$BOX/preview-workspace"
mkdir -p "$PREVIEW"
git -C "$PREVIEW" init -q
OUT="$("$TEST_PYTHON" scripts/install-antigravity.py --workspace "$PREVIEW" --preview 2>&1)"; RC=$?
assert_eq 0 "$RC" "scope: preview succeeds"
assert_contains "$OUT" 'preview: create' "scope: preview reports create without validation claim"
assert_file_absent "$PREVIEW/.agents/plugins" "scope: preview creates no target or parent"

"$TEST_PYTHON" scripts/install-antigravity.py --unknown >/dev/null 2>&1
assert_eq 2 "$?" "scope: unknown CLI option exits 2"
"$TEST_PYTHON" scripts/install-antigravity.py --package "$BOX/output-parent/conflict" --workspace "$WORKSPACE" >/dev/null 2>&1
assert_eq 2 "$?" "scope: package and workspace conflict exits 2"
NON_GIT="$BOX/non-git"; mkdir -p "$NON_GIT"
"$TEST_PYTHON" scripts/install-antigravity.py --workspace "$NON_GIT" >/dev/null 2>&1
assert_eq 1 "$?" "scope: non-Git workspace is refused"

AGY_INVENTORY='malformed'; export AGY_INVENTORY
BAD_INVENTORY="$BOX/bad-inventory"
mkdir -p "$BAD_INVENTORY"; git -C "$BAD_INVENTORY" init -q
"$TEST_PYTHON" scripts/install-antigravity.py --workspace "$BAD_INVENTORY" >/dev/null 2>&1
assert_eq 1 "$?" "scope: malformed inventory is a hard error"
assert_file_absent "$BAD_INVENTORY/.agents/plugins" "scope: bad inventory fails before target mutation"
AGY_INVENTORY='[]'; export AGY_INVENTORY

COLLISION="$BOX/collision"; mkdir -p "$COLLISION/.agents/plugins/jplugin"
printf 'keep me\n' > "$COLLISION/.agents/plugins/jplugin/personal"
git -C "$COLLISION" init -q
"$TEST_PYTHON" scripts/install-antigravity.py --workspace "$COLLISION" >/dev/null 2>&1
assert_eq 1 "$?" "scope: unowned target collision is refused"
assert_file_contains "$COLLISION/.agents/plugins/jplugin/personal" 'keep me' "scope: collision leaves personal target data unchanged"

for kind in extra missing symlink nested-record unknown-schema; do
  GUARD_WS="$BOX/guard-$kind"; mkdir -p "$GUARD_WS/.agents/plugins"; git -C "$GUARD_WS" init -q
  cp -a "$TARGET" "$GUARD_WS/.agents/plugins/jplugin"
  case "$kind" in
    extra) printf 'private payload\n' > "$GUARD_WS/.agents/plugins/jplugin/extra" ;;
    missing) rm "$GUARD_WS/.agents/plugins/jplugin/skills/slice/SKILL.md" ;;
    symlink)
      ln -s "$TARGET/plugin.json" "$GUARD_WS/.agents/plugins/jplugin/extra-link" 2>/dev/null
      if [ ! -L "$GUARD_WS/.agents/plugins/jplugin/extra-link" ]; then
        skip "scope: symlink guard requires symlink support"
        continue
      fi ;;
    nested-record) mkdir -p "$GUARD_WS/.agents/plugins/jplugin/skills/slice"; printf 'personal nested record\n' > "$GUARD_WS/.agents/plugins/jplugin/skills/slice/.jplugin-install.json" ;;
    unknown-schema) "$TEST_PYTHON" - "$GUARD_WS/.agents/plugins/jplugin/.jplugin-install.json" <<'PY'
import json, sys
from pathlib import Path
p=Path(sys.argv[1]); obj=json.loads(p.read_text()); obj['schema']='jplugin-antigravity/99'; p.write_text(json.dumps(obj))
PY
    ;;
  esac
  "$TEST_PYTHON" scripts/install-antigravity.py --workspace "$GUARD_WS" >/dev/null 2>&1
  assert_eq 1 "$?" "scope: owned update refuses $kind target"
  case "$kind" in
    extra) assert_file_contains "$GUARD_WS/.agents/plugins/jplugin/extra" 'private payload' "scope: extra file survives refusal" ;;
    missing) assert_file_absent "$GUARD_WS/.agents/plugins/jplugin/skills/slice/SKILL.md" "scope: refusal does not recreate missing payload" ;;
    symlink) assert_true "scope: symlink survives refusal" -- test -L "$GUARD_WS/.agents/plugins/jplugin/extra-link" ;;
    nested-record) assert_file_contains "$GUARD_WS/.agents/plugins/jplugin/skills/slice/.jplugin-install.json" 'personal nested record' "scope: nested ownership-named file survives refusal" ;;
    unknown-schema) assert_file_contains "$GUARD_WS/.agents/plugins/jplugin/.jplugin-install.json" 'jplugin-antigravity/99' "scope: unknown ownership schema stays untouched" ;;
  esac
done

FAILED_INVENTORY="$BOX/failed-inventory"; mkdir -p "$FAILED_INVENTORY"; git -C "$FAILED_INVENTORY" init -q
AGY_MODE=inventory-failed "$TEST_PYTHON" scripts/install-antigravity.py --workspace "$FAILED_INVENTORY" >/dev/null 2>&1
assert_eq 1 "$?" "scope: failed agy plugin list is a hard error"
assert_file_absent "$FAILED_INVENTORY/.agents/plugins" "scope: failed inventory leaves target untouched"
EMPTY_PATH="$BOX/empty-python-path"; mkdir -p "$EMPTY_PATH"
PATH="$EMPTY_PATH" python3 scripts/install-antigravity.py --workspace "$FAILED_INVENTORY" >/dev/null 2>&1
assert_eq 127 "$?" "scope: missing Python launcher fails explicitly"
assert_file_absent "$FAILED_INVENTORY/.agents/plugins" "scope: missing Python launcher leaves target untouched"

printf 'edited\n' >> "$WORKSPACE/.agents/plugins/jplugin/plugin.json"
"$TEST_PYTHON" scripts/install-antigravity.py --workspace "$WORKSPACE" >/dev/null 2>&1
assert_eq 1 "$?" "scope: edited owned snapshot is refused"
assert_file_contains "$WORKSPACE/.agents/plugins/jplugin/plugin.json" 'edited' "scope: refusal preserves edited user data"
BACKUP_WS="$BOX/backup-workspace"; mkdir -p "$BACKUP_WS/.agents/plugins"
git -C "$BACKUP_WS" init -q
mkdir "$BACKUP_WS/.agents/plugins/.jplugin.jplugin-backup"
printf 'backup data\n' > "$BACKUP_WS/.agents/plugins/.jplugin.jplugin-backup/keep"
"$TEST_PYTHON" scripts/install-antigravity.py --workspace "$BACKUP_WS" >/dev/null 2>&1
assert_eq 1 "$?" "scope: pending recovery backup refuses install"
assert_file_contains "$BACKUP_WS/.agents/plugins/.jplugin.jplugin-backup/keep" 'backup data' "scope: recovery backup remains untouched"

WARNING_WS="$BOX/warning-workspace"; mkdir -p "$WARNING_WS"; git -C "$WARNING_WS" init -q
AGY_INVENTORY='[{"name":"jplugin","path":"/unmanaged/jplugin","enabled":true}]'; export AGY_INVENTORY
OUT="$("$TEST_PYTHON" scripts/install-antigravity.py --workspace "$WARNING_WS" 2>&1)"; RC=$?
assert_eq 0 "$RC" "scope: possible imported copy warning does not fail install"
assert_contains "$OUT" 'possible Claude-import or unmanaged jplugin' "scope: inventory warns without asserting provenance"
AGY_INVENTORY='[]'; export AGY_INVENTORY

ORIGIN="$BOX/worktree-origin"; mkdir -p "$ORIGIN"; git -C "$ORIGIN" init -q
 git -C "$ORIGIN" -c user.name=Fixture -c user.email=fixture@example.invalid commit --allow-empty -qm fixture
LINKED="$BOX/linked-worktree"; git -C "$ORIGIN" worktree add -qb linked "$LINKED"
"$TEST_PYTHON" scripts/install-antigravity.py --workspace "$LINKED" >/dev/null
assert_eq 0 "$?" "scope: linked Git worktree root is accepted"
assert_file_exists "$LINKED/.agents/plugins/jplugin/plugin.json" "scope: linked worktree receives project snapshot"

# Isolate prerequisite discovery without depending on Windows DLLs or symlinks.
"$TEST_PYTHON" - "$REPO/scripts/install-antigravity.py" "$BOX/prereq-workspace" <<'PREREQ_PY'
import contextlib, importlib.util, io, sys
from pathlib import Path
spec = importlib.util.spec_from_file_location('installer', sys.argv[1])
module = importlib.util.module_from_spec(spec); spec.loader.exec_module(module)
repo = Path(sys.argv[1]).parent.parent
target = Path(sys.argv[2]) / '.agents/plugins/jplugin'
real_which = module.shutil.which
for missing, diagnostic in (
    ('agy', 'native validation and inventory not checked'),
    ('bash', 'actual installation would fail'),
):
    module.shutil.which = lambda name: None if name == missing else real_which(name)
    stdout, stderr = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
        assert module.preview(repo, target) == 0
    assert 'preview: create' in stdout.getvalue(), stdout.getvalue()
    assert f'preview: {missing} unavailable' in stderr.getvalue(), stderr.getvalue()
    assert diagnostic in stderr.getvalue(), stderr.getvalue()
    assert not target.exists()
    try:
        module.install_scoped(repo, target)
    except module.InstallError as exc:
        assert missing in str(exc)
    else:
        raise AssertionError(f'missing {missing} accepted')
    assert not target.exists()
module.shutil.which = real_which
PREREQ_PY
assert_eq 0 "$?" "scope: missing agy and Bash are advisory in preview and refuse installation before mutation"

"$TEST_PYTHON" - "$REPO" "$BOX/transaction-source" "$BOX/transaction-workspace/.agents/plugins/jplugin" <<'TRANSACTION_PY'
import importlib.util, json, os, shutil, sys
from pathlib import Path
repo, source, target = map(Path, sys.argv[1:])
source.mkdir()
shutil.copytree(repo/'.agents', source/'.agents')
registry_bytes = {
    'plugins.json': b'{"thirdParty":true}\n',
    'hooks.json': b'{"hooks":{"third-party-hook":[]}}\n',
    'skills.json': b'{"thirdPartySkill":true}\n',
    'config.json': b'{"thirdPartyConfig":true}\n',
}
target.parent.parent.mkdir(parents=True)
for name, content in registry_bytes.items():
    (target.parent.parent/name).write_bytes(content)
shutil.copytree(repo/'antigravity', source/'antigravity')
(source/'.claude-plugin').mkdir()
shutil.copyfile(repo/'.claude-plugin/plugin.json', source/'.claude-plugin/plugin.json')
spec=importlib.util.spec_from_file_location('installer', repo/'scripts/install-antigravity.py')
module=importlib.util.module_from_spec(spec); spec.loader.exec_module(module)
module.inventory=lambda: []
module.validate=lambda root: None
module.install_scoped(source, target)
assert all((target.parent.parent/name).read_bytes()==content for name,content in registry_bytes.items())
pin=source/'.agents/graphify.pin'
old_pin=pin.read_bytes()
pin.write_bytes(b'9.9.1\n')
real_rename=os.rename
failed=False
def fail_promotion(src, dst):
    global failed
    if Path(dst)==target and Path(src).name.startswith('.jplugin.jplugin-stage-') and not failed:
        failed=True
        raise OSError('injected promotion failure')
    return real_rename(src,dst)
module.os.rename=fail_promotion
try:
    module.install_scoped(source,target)
except module.InstallError as exc:
    assert 'promotion failed' in str(exc)
else:
    raise AssertionError('promotion failure was not returned')
finally:
    module.os.rename=real_rename
assert (target/'graphify.pin').read_bytes()==old_pin
assert not (target.parent/'.transaction-target.jplugin-backup').exists()
# A subsequent retry performs the exact owned update.
module.install_scoped(source,target)
assert (target/'graphify.pin').read_text()=='9.9.1\n'
assert all((target.parent.parent/name).read_bytes()==content for name,content in registry_bytes.items())
assert json.loads((target/'.jplugin-install.json').read_text())['files']['graphify.pin']==module.hashlib.sha256(b'9.9.1\n').hexdigest()

# A promotion and its rollback can both fail; the old backup must remain recoverable.
restore_target = target.parent/'restore-failure'
module.install_scoped(source, restore_target)
old_manifest = (restore_target/'plugin.json').read_bytes()
pin.write_bytes(b'10.0.0\n')
restore_backup = restore_target.parent/'.restore-failure.jplugin-backup'
real_rename = os.rename
def fail_promotion_and_restore(src, dst):
    if Path(dst) == restore_target and Path(src).name.startswith('.restore-failure.jplugin-stage-'):
        raise OSError('injected promotion failure')
    if Path(src) == restore_backup and Path(dst) == restore_target:
        raise OSError('injected restoration failure')
    return real_rename(src, dst)
module.os.rename = fail_promotion_and_restore
try:
    module.install_scoped(source, restore_target)
except module.InstallError as exc:
    assert str(restore_backup) in str(exc)
    assert 'restore failed' in str(exc)
else:
    raise AssertionError('restoration failure was not returned')
finally:
    module.os.rename = real_rename
assert (restore_backup/'plugin.json').read_bytes() == old_manifest
TRANSACTION_PY
assert_eq 0 "$?" "scope: owned update rolls back a failed promotion then updates cleanly"
assert_file_exists "$BOX/transaction-workspace/.agents/plugins/.restore-failure.jplugin-backup/.jplugin-install.json" "scope: failed restoration preserves named recovery backup"
DRIVER_FIXTURE="$BOX/empty-live-fixture"; mkdir "$DRIVER_FIXTURE"
OUT="$(bash scripts/verify-antigravity.sh "$DRIVER_FIXTURE" 2>&1)"; RC=$?
assert_eq 2 "$RC" "live driver: an unprepared isolated fixture blocks"
assert_contains "$OUT" 'BLOCKED: prepared fixture is missing workspace-home' "live driver: missing authenticated home is named as BLOCKED"
assert_file_absent "$DRIVER_FIXTURE/results" "live driver: blocked preflight writes no raw results or host state"
finish
