#!/usr/bin/env bash
. "$(dirname "$0")/lib.sh"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
under_test antigravity/antigravity.py >/dev/null

BOX="$(fixture_dir)"
ROOT="$BOX/bundle"
PROJECT="$BOX/project"
mkdir -p "$ROOT/hooks" "$PROJECT/nested"
git -C "$PROJECT" init -q
git -C "$PROJECT" -c user.name=Fixture -c user.email=fixture@example.invalid commit --allow-empty -qm fixture
cp antigravity/antigravity.py "$ROOT/hooks/antigravity.py"
cat > "$ROOT/hooks/session-start.sh" <<'CHILD'
#!/usr/bin/env bash
input="$(cat)"
printf '%s\n%s\n%s\n%s\n%s\n' "$(if command -v cygpath >/dev/null; then cygpath -m "$PWD"; else printf '%s' "$PWD"; fi)" "$(if command -v cygpath >/dev/null; then cygpath -m "$JPLUGIN_ROOT"; else printf '%s' "$JPLUGIN_ROOT"; fi)" "$JPLUGIN_HARNESS" "$JPLUGIN_AGY_WORKSPACE_OWNED" "$input" > "$JPLUGIN_TEST_LOG"
printf 'shared banner'
CHILD
cat > "$ROOT/hooks/session-stop.sh" <<'CHILD'
#!/usr/bin/env bash
printf '%s\n%s\n%s\n' "$(if command -v cygpath >/dev/null; then cygpath -m "$PWD"; else printf '%s' "$PWD"; fi)" "$(if command -v cygpath >/dev/null; then cygpath -m "$JPLUGIN_ROOT"; else printf '%s' "$JPLUGIN_ROOT"; fi)" "$JPLUGIN_HARNESS" > "$JPLUGIN_TEST_LOG"
printf 'advisory warning\n' >&2
CHILD
chmod +x "$ROOT/hooks/session-start.sh" "$ROOT/hooks/session-stop.sh"
export JPLUGIN_TEST_LOG="$BOX/child.log"
"$TEST_PYTHON" -c 'import json; h=json.load(open("antigravity/hooks.json")); assert set(h)=={"jplugin"} and set(h["jplugin"])=={"SessionStart","Stop"} and all(v==[{"type":"command","command":"python3 hooks/antigravity.py","timeout":20}] for v in h["jplugin"].values())'
assert_eq 0 "$?" "hook: plugin-root declarations register only SessionStart and Stop"

NATIVE_PROJECT="$(native_path "$PROJECT")"
NATIVE_BOX="$(native_path "$BOX")"
run_event() { printf '%s' "$1" | JPLUGIN_ROOT=wrong JPLUGIN_HARNESS=wrong JPLUGIN_AGY_WORKSPACE_OWNED=1 "$TEST_PYTHON" "$ROOT/hooks/antigravity.py"; }
OUT="$(run_event "{\"hookEventName\":\"SessionStart\",\"conversationId\":\"conversation-123\",\"cwd\":\"$NATIVE_PROJECT/nested\",\"futureKey\":true}")"; RC=$?
assert_eq 0 "$RC" "hook: valid SessionStart succeeds"
assert_eq '{"injectSteps":[{"systemMessage":{"systemMessage":"shared banner"}}]}' "$OUT" "hook: SessionStart emits only the exact native envelope"
assert_contains "$(cat "$JPLUGIN_TEST_LOG")" "$(native_path "$PROJECT")" "hook: nested CWD resolves to project root"
assert_contains "$(cat "$JPLUGIN_TEST_LOG")" '"session_id":"conversation-123"' "hook: conversation ID is normalized for the shared guard"
assert_contains "$(cat "$JPLUGIN_TEST_LOG")" "$(native_path "$ROOT")" "hook: plugin root overrides ambient value"
assert_contains "$(cat "$JPLUGIN_TEST_LOG")" 'antigravity' "hook: harness is set explicitly"
assert_contains "$(cat "$JPLUGIN_TEST_LOG")" $'antigravity\n0' "hook: ownership hint defaults to zero"

OUT="$(run_event "{\"hookEventName\":\"SessionStart\",\"conversationId\":\"c2\",\"workspacePaths\":[\"$NATIVE_PROJECT\"]}")"; RC=$?
assert_eq 0 "$RC" "hook: one workspace path supplies absent CWD"
assert_eq '{"injectSteps":[{"systemMessage":{"systemMessage":"shared banner"}}]}' "$OUT" "hook: fallback workspace invokes shared hook"

OWNED="$PROJECT/.agents/plugins/jplugin"
mkdir -p "$OWNED"
printf '{"name":"jplugin","version":"1.0.0"}\n' > "$OWNED/plugin.json"
printf '{"schema":"jplugin-antigravity/1","plugin":"jplugin","version":"1.0.0","files":{"file":"%064d"}}\n' 0 > "$OWNED/.jplugin-install.json"
OUT="$(run_event "{\"hookEventName\":\"SessionStart\",\"conversationId\":\"owned\",\"cwd\":\"$NATIVE_PROJECT\"}")"
assert_eq 0 "$?" "hook: valid workspace ownership record succeeds"
assert_contains "$(cat "$JPLUGIN_TEST_LOG")" $'antigravity\n1' "hook: valid record projects the owned hint"
printf '{' > "$OWNED/.jplugin-install.json"
OUT="$(run_event "{\"hookEventName\":\"SessionStart\",\"conversationId\":\"bad-record\",\"cwd\":\"$NATIVE_PROJECT\"}" 2>"$BOX/record-error")"
assert_eq 0 "$?" "hook: malformed record stays advisory"
assert_contains "$(cat "$JPLUGIN_TEST_LOG")" $'antigravity\n0' "hook: malformed record cannot enable adoption"
assert_file_contains "$BOX/record-error" 'invalid ownership record JSON' "hook: malformed record is diagnosed"
printf '{"schema":"jplugin-antigravity/99","plugin":"jplugin","version":"1.0.0","files":{}}\n' > "$OWNED/.jplugin-install.json"
OUT="$(run_event "{\"hookEventName\":\"SessionStart\",\"conversationId\":\"unknown-schema\",\"cwd\":\"$NATIVE_PROJECT\"}" 2>"$BOX/unknown-schema.err")"
assert_eq 0 "$?" "hook: unknown workspace ownership schema remains advisory"
assert_contains "$(cat "$JPLUGIN_TEST_LOG")" $'antigravity\n0' "hook: unknown schema cannot enable adoption"

cat > "$ROOT/hooks/session-start.sh" <<'CHILD'
#!/usr/bin/env bash
printf 'snowman ☃\r\n'
CHILD
chmod +x "$ROOT/hooks/session-start.sh"
OUT="$(printf '%s' "{\"hookEventName\":\"SessionStart\",\"conversationId\":\"utf8\",\"cwd\":\"$NATIVE_PROJECT\"}" | PYTHONIOENCODING=cp1252 JPLUGIN_ROOT=wrong "$TEST_PYTHON" "$ROOT/hooks/antigravity.py")"; RC=$?
assert_eq 0 "$RC" "hook: adapter ignores locale encoding for streams"
assert_eq '{"injectSteps":[{"systemMessage":{"systemMessage":"snowman ☃"}}]}' "$OUT" "hook: non-ASCII banner is emitted as valid UTF-8 JSON"
OUT="$(printf '\377' | "$TEST_PYTHON" "$ROOT/hooks/antigravity.py" 2>"$BOX/invalid-utf8.err")"; RC=$?
assert_eq 1 "$RC" "hook: invalid UTF-8 input is rejected"
assert_file_contains "$BOX/invalid-utf8.err" 'utf-8' "hook: invalid UTF-8 input has a diagnostic"

ACTUAL="$BOX/shared-hook-project"
mkdir -p "$ACTUAL/.agents/skills/personal"
git -C "$ACTUAL" init -q
printf 'Project rules\n' > "$ACTUAL/AGENTS.md"
printf 'personal skill\n' > "$ACTUAL/.agents/skills/personal/SKILL.md"
run_shared_hook() { (cd "$ACTUAL" && HOME="$BOX/shared-home" JPLUGIN_ROOT="$REPO/.agents" JPLUGIN_HARNESS="$1" JPLUGIN_AGY_WORKSPACE_OWNED="$2" CCW_SESSION_GUARD=0 bash "$REPO/.agents/hooks/session-start.sh" <<< '{"source":"startup","session_id":"shared-hook"}'); }
SHARED_OUT="$(run_shared_hook antigravity 0)"
assert_not_contains "$SHARED_OUT" 'AGENTS.md has no jplugin-agentic-development managed block' "adoption: personal native skills alone do not adopt jplugin"
SHARED_OUT="$(run_shared_hook antigravity 1)"
assert_contains "$SHARED_OUT" 'AGENTS.md has no jplugin-agentic-development managed block' "adoption: owned workspace bundle enables managed-block warning"
printf '<!-- jplugin-agentic-development:begin -->\n' > "$ACTUAL/AGENTS.md"
SHARED_OUT="$(run_shared_hook antigravity 0)"
assert_not_contains "$SHARED_OUT" 'AGENTS.md has no jplugin-agentic-development managed block' "adoption: managed block enables adoption without ownership hint"
printf 'Project rules\n' > "$ACTUAL/AGENTS.md"
SHARED_OUT="$(run_shared_hook codex 0)"
assert_contains "$SHARED_OUT" 'AGENTS.md has no jplugin-agentic-development managed block' "adoption: non-Antigravity skills path remains adopting"

OUT="$(run_event "{\"hookEventName\":\"Stop\",\"conversationId\":\"c3\",\"cwd\":\"$NATIVE_PROJECT\"}" 2>"$BOX/stop.err")"; RC=$?
assert_eq 0 "$RC" "hook: Stop succeeds"
assert_eq '{"decision":""}' "$OUT" "hook: Stop returns an empty decision"
assert_file_contains "$BOX/stop.err" 'advisory warning' "hook: Stop advisory goes to stderr"

REAL_STOP="$BOX/real-stop-project"
mkdir -p "$REAL_STOP"
git -C "$REAL_STOP" init -q
printf 'tracked\n' > "$REAL_STOP/tracked"
git -C "$REAL_STOP" add tracked
git -C "$REAL_STOP" -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm fixture
REAL_ROOT="$BOX/real-bundle"; mkdir -p "$REAL_ROOT"
cp -a .agents/. "$REAL_ROOT/"
cp antigravity/antigravity.py "$REAL_ROOT/hooks/antigravity.py"
OUT="$(printf '%s' "{\"hookEventName\":\"Stop\",\"conversationId\":\"real-stop\",\"cwd\":\"$(native_path "$REAL_STOP")\"}" | "$TEST_PYTHON" "$REAL_ROOT/hooks/antigravity.py" 2>"$BOX/real-stop.err")"
assert_eq '{"decision":""}' "$OUT" "hook: real shared Stop hook keeps stdout to empty native decision"
assert_file_contains "$BOX/real-stop.err" 'SESSION END: branch' "hook: real shared Stop stdout advisory reaches native stderr"

for payload in '{' '{"hookEventName":"Other","conversationId":"c"}' \
               '{"hookEventName":"SessionStart","conversationId":""}' \
               "{\"hookEventName\":\"SessionStart\",\"conversationId\":\"c\",\"cwd\":\"$NATIVE_BOX/missing\"}" \
               "{\"hookEventName\":\"SessionStart\",\"conversationId\":\"c\",\"cwd\":\"$NATIVE_BOX/missing\",\"workspacePaths\":[\"$NATIVE_PROJECT\"]}" \
               "{\"hookEventName\":\"SessionStart\",\"conversationId\":\"c\",\"workspacePaths\":[\"$NATIVE_PROJECT\",\"$NATIVE_BOX\"]}"; do
  OUT="$(run_event "$payload" 2>"$BOX/error")"; RC=$?
  assert_eq 1 "$RC" "hook: invalid or ambiguous event fails"
  assert_eq '' "$OUT" "hook: invalid event emits no successful JSON"
  assert_file_contains "$BOX/error" 'antigravity hook:' "hook: invalid event has actionable stderr"
done

"$TEST_PYTHON" - "$ROOT/hooks/antigravity.py" "$PROJECT" <<'TIMEOUT_PY'
import importlib.util
import subprocess
import sys
from pathlib import Path
spec = importlib.util.spec_from_file_location("agy_adapter", sys.argv[1])
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
original = module.subprocess.run
original_which = module.shutil.which
module.shutil.which = lambda name: '/fixture/git-bash.exe' if name == 'bash' else original_which(name)
def resolved_bash(argv, **kwargs):
    assert argv[0] == '/fixture/git-bash.exe', argv
    assert '\\' not in kwargs['env']['JPLUGIN_ROOT']
    return subprocess.CompletedProcess(argv, 0, b'banner\r\n', b'')
module.subprocess.run = resolved_bash
try:
    assert module.run_shared('SessionStart', 'c', Path(sys.argv[2])) == 'banner\r\n'
finally:
    module.subprocess.run = original
    module.shutil.which = original_which
def timed_out(*args, **kwargs):
    raise subprocess.TimeoutExpired("child", 10)
module.subprocess.run = timed_out
try:
    module.run_shared("SessionStart", "c", Path(sys.argv[2]))
except RuntimeError as exc:
    assert "timed out" in str(exc)
else:
    raise AssertionError("timeout was not rejected")
finally:
    module.subprocess.run = original
TIMEOUT_PY
assert_eq 0 "$?" "hook: timed-out child is a visible non-success"
finish
