#!/usr/bin/env bash
. "$(dirname "$0")/lib.sh"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
under_test scripts/install-antigravity.py >/dev/null
BOX="$(fixture_dir)"
mkdir -p "$BOX/bin" "$BOX/workspace/.agents/skills/personal" "$BOX/workspace/.agents/plugins"
cat > "$BOX/bin/agy" <<'STUB'
#!/usr/bin/env bash
if [ "$1" = plugin ] && [ "$2" = list ]; then printf '[]\n'; else printf '{"findings":[]}\n'; fi
STUB
chmod +x "$BOX/bin/agy"
exe_shim "$BOX/bin/agy"
PROJECT="$BOX/workspace"
git -C "$PROJECT" init -q
printf 'owned skill\n' > "$PROJECT/.agents/skills/personal/SKILL.md"
printf '{"teamPlugin":true}\n' > "$PROJECT/.agents/plugins.json"
printf '{"teamSkill":true}\n' > "$PROJECT/.agents/skills.json"
printf '{"hooks":{"team":[]}}\n' > "$PROJECT/.agents/hooks.json"
printf '# team Gemini guidance\n' > "$PROJECT/GEMINI.md"
printf 'Project-specific rules\n' > "$PROJECT/AGENTS.md"
cp -a "$PROJECT/.agents" "$BOX/agents-before"
cp "$PROJECT/GEMINI.md" "$BOX/gemini-before"
cp "$PROJECT/AGENTS.md" "$BOX/agents-md-before"
PATH="$BOX/bin:$PATH" "$TEST_PYTHON" scripts/install-antigravity.py --workspace "$PROJECT" >/dev/null
assert_eq 0 "$?" "workspace: explicit bundle install succeeds"
BUNDLE="$PROJECT/.agents/plugins/jplugin"
for path in skills/slice/scripts/slice.py skills/visual-plan/scripts/plan_render.py \
            references hooks/session-start.sh hooks/session-stop.sh git-hooks/pre-push \
            hooks/graphify.pin graphify.pin hooks/antigravity.py hooks.json; do
  assert_file_exists "$BUNDLE/$path" "workspace: relocated runtime contains $path"
done
(cd "$PROJECT" && "$TEST_PYTHON" "$BUNDLE/skills/slice/scripts/slice.py" --help >/dev/null)
assert_eq 0 "$?" "workspace: relocated /slice executes at project root"
(cd "$PROJECT/nested" 2>/dev/null || mkdir -p "$PROJECT/nested" && cd "$PROJECT/nested" && "$TEST_PYTHON" "$BUNDLE/skills/visual-plan/scripts/plan_render.py" --help >/dev/null)
assert_eq 0 "$?" "workspace: relocated plan renderer executes from nested CWD"

USER_HOME="$BOX/user-home"
mkdir -p "$USER_HOME" "$BOX/independent-project/nested"
INDEPENDENT="$BOX/independent-project"
git -C "$INDEPENDENT" init -q
USERPROFILE="$(native_path "$USER_HOME")" HOME="$USER_HOME" PATH="$BOX/bin:$PATH" "$TEST_PYTHON" scripts/install-antigravity.py >/dev/null
assert_eq 0 "$?" "workspace: isolated user-scope install succeeds"
USER_BUNDLE="$USER_HOME/.gemini/config/plugins/jplugin"
assert_file_exists "$USER_BUNDLE/plugin.json" "workspace: user bundle uses native user-scope target"
assert_file_absent "$INDEPENDENT/.agents" "workspace: independent project has no .agents before runtime check"
(cd "$INDEPENDENT" && "$TEST_PYTHON" "$USER_BUNDLE/skills/slice/scripts/slice.py" --help >/dev/null)
assert_eq 0 "$?" "workspace: user-scope /slice runs without project .agents"
(cd "$INDEPENDENT/nested" && "$TEST_PYTHON" "$USER_BUNDLE/skills/visual-plan/scripts/plan_render.py" --help >/dev/null)
assert_eq 0 "$?" "workspace: user-scope plan renderer runs without project .agents"
assert_file_absent "$INDEPENDENT/.agents" "workspace: user runtime creates no project .agents"
assert_file_contains "$PROJECT/.agents/skills/personal/SKILL.md" 'owned skill' "workspace: project skill survives"
cmp "$BOX/agents-before/plugins.json" "$PROJECT/.agents/plugins.json" >/dev/null
assert_eq 0 "$?" "workspace: native plugins manifest is byte-identical"
cmp "$BOX/agents-before/skills.json" "$PROJECT/.agents/skills.json" >/dev/null
assert_eq 0 "$?" "workspace: native skills manifest is byte-identical"
cmp "$BOX/agents-before/hooks.json" "$PROJECT/.agents/hooks.json" >/dev/null
assert_eq 0 "$?" "workspace: native hook registry is byte-identical"
assert_eq "$(cat "$BOX/gemini-before")" "$(cat "$PROJECT/GEMINI.md")" "workspace: GEMINI.md remains project-owned"
assert_eq "$(cat "$BOX/agents-md-before")" "$(cat "$PROJECT/AGENTS.md")" "workspace: installer does not edit instructions"
assert_file_exists "$PROJECT/.agents/plugins/jplugin/.jplugin-install.json" "workspace: only target is under native plugin directory"
assert_file_absent "$PROJECT/.gemini" "workspace: installer writes no native trust or enablement settings"

for source in .agents/skills/sync/SKILL.md .agents/skills/sync/references/post-sync.md project-template/AGENTS.md; do
  assert_file_contains "$source" 'Antigravity' "workspace setup docs: $source names the native harness"
done
assert_file_contains .agents/skills/sync/SKILL.md '.agents/plugins/jplugin' "workspace setup docs: sync describes workspace bundle ownership"
assert_file_contains .agents/skills/sync/references/post-sync.md '.agents/hooks.json' "workspace setup docs: post-sync protects native hook registry"
assert_file_contains project-template/AGENTS.md 'scripts/install-antigravity.py --workspace' "workspace setup docs: scaffold seed gives explicit install command"
assert_precedes "$(cat .agents/skills/sync/SKILL.md)" '.agents/plugins/jplugin' '## Syncable Paths' 'workspace setup docs: native note stays outside parsed roots'
finish
