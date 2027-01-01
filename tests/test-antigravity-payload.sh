#!/usr/bin/env bash
. "$(dirname "$0")/lib.sh"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
under_test .agents/skills >/dev/null

POST=.agents/skills/sync/references/post-sync.md
MAIN=.agents/skills/sync/SKILL.md
assert_file_exists "$POST" "payload: post-sync reference exists"
for heading in '### Step 6 — Post-Sync' '### Step 6.4 — Vendored Copy Removal' \
               '### Step 6.5 — Unmigrated Learning Store Check' \
               '### Step 6.5.1 — Old Task-File Layout Check' \
               '### Step 6.6 — Project-File Migration' '### Step 6.7 — Retire the Weekly Sync Caller' \
               '### Step 6.8 — Commit the Sync' '### Step 7 — Optional: Re-wire graphify' '## Edge Cases'; do
  assert_file_contains "$POST" "$heading" "payload: reference carries $heading"
  assert_file_contains "$MAIN" "$heading" "payload: main skill retains link for $heading"
done
bytes="$(wc -c < "$MAIN" | tr -d ' ')"
assert_true "payload: sync main body is within 24,000 UTF-8 bytes" -- test "$bytes" -le 24000
while IFS= read -r skill; do
  size="$(wc -c < "$skill" | tr -d ' ')"
  assert_true "payload: $skill is within 24,000 UTF-8 bytes" -- test "$size" -le 24000
done < <(find .agents/skills -mindepth 2 -maxdepth 2 -name SKILL.md -type f | sort)

BOX="$(fixture_dir)"
mkdir -p "$BOX/bin" "$BOX/package-parent"
cat > "$BOX/bin/agy" <<'STUB'
#!/usr/bin/env bash
printf '{\"findings\":[]}\n'
STUB
chmod +x "$BOX/bin/agy"
exe_shim "$BOX/bin/agy"
PACKAGE="$BOX/package-parent/payload"
PATH="$BOX/bin:$PATH" "$TEST_PYTHON" scripts/install-antigravity.py --package "$PACKAGE" >/dev/null
assert_eq 0 "$?" "payload: generated native package succeeds with validator stub"
"$TEST_PYTHON" - "$PACKAGE" <<'PAYLOAD_PY'
from pathlib import Path
import sys
root=Path(sys.argv[1])
for source in Path('.agents/skills').rglob('*'):
    if source.is_file():
        packaged=root/'skills'/source.relative_to('.agents/skills')
        assert packaged.read_bytes()==source.read_bytes(), source
PAYLOAD_PY
assert_eq 0 "$?" "payload: package delivers every canonical skill byte unchanged"

finish
