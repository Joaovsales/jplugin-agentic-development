#!/usr/bin/env bash
# Tests for the visual-recap renderer (visual-render.py): the recap page uses
# the shared jplugin page design (#283), colours diff lines and groups
# keychange sections into a tab set.
set -u

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

RENDER_SCRIPT="$(under_test .agents/skills/visual-recap/scripts)/visual-render.py"

TMP="$(fixture_dir)"

FIXTURE="$TMP/model.json"
OUT="$TMP/out.html"

cat >"$FIXTURE" <<'JSON'
{
  "title": "Visual Render Test",
  "subtitle": "fixture",
  "takeaway": "Testing diff coloring and keychange tabs.",
  "meta": {},
  "summary_cards": [],
  "sections": [
    {
      "id": "overview",
      "title": "Overview",
      "icon": "",
      "body_md": "A normal section with plain text."
    },
    {
      "id": "the-diff",
      "title": "The Diff",
      "icon": "",
      "body_md": "```diff\n+added line\n-removed line\n context line\n```"
    },
    {
      "id": "keychange-1",
      "title": "Key Change 1",
      "icon": "",
      "body_md": "First key change."
    },
    {
      "id": "keychange-2",
      "title": "Key Change 2",
      "icon": "",
      "body_md": "Second key change."
    }
  ],
  "code_blocks": [],
  "references": [],
  "reflection": ""
}
JSON

assert_exit 0 "visual-render.py exits 0" -- "$TEST_PYTHON" "$RENDER_SCRIPT" --input "$FIXTURE" -o "$OUT"

HEAD="$(sed '/<\/head>/q' "$OUT" 2>/dev/null)"
PAGE="$(cat "$OUT" 2>/dev/null)"
THEME="$(under_test .agents/references/jplugin-theme.css)"
SKILLS="$(under_test .agents/skills)"

# 1. #283: the recap is the shared jplugin page design, not the legacy html-presentation template
run "$TEST_PYTHON" -c 'import sys; page, theme = (open(p, encoding="utf-8").read() for p in sys.argv[1:]); sys.exit(0 if theme in page else 1)' "$OUT" "$THEME"
assert_eq 0 "$status" "shared design: the page inlines .agents/references/jplugin-theme.css verbatim"
assert_contains "$PAGE" '<header class="masthead">' "shared design: the plan page masthead"
assert_contains "$PAGE" '<nav class="toc" aria-label="Contents">' "shared design: the plan page contents navigation"
assert_contains "$PAGE" 'var planReview' "shared design: the plan page script (navigation, deep links, disclosure) is inlined"
assert_not_contains "$PAGE" 'toggleTheme' "shared design: no legacy theme toggle"
assert_not_contains "$PAGE" 'nav-sidebar' "shared design: no legacy sidebar"
assert_not_contains "$PAGE" '--accent-2' "shared design: no legacy html-presentation tokens"

# 2. diff colouring is rendered into the markup, line by line
assert_contains "$PAGE" '<span class="diff-add">+added line</span>' "diff: + line marked as an addition"
assert_contains "$PAGE" '<span class="diff-del">-removed line</span>' "diff: - line marked as a removal"
assert_contains "$PAGE" '<span class="diff-ctx"> context line</span>' "diff: context line marked as context"
assert_contains "$HEAD" ".diff-add" "diff: colours are styled in <head>"

# 3. consecutive keychange-* sections become one keyboard-reachable tab set
assert_contains "$PAGE" 'role="tablist" aria-label="Key changes"' "tabs: one tablist for the key changes"
assert_contains "$PAGE" 'role="tab" id="tab-keychange-1" aria-controls="keychange-1" aria-selected="true" tabindex="0"' "tabs: the first tab is selected and focusable"
assert_contains "$PAGE" 'aria-controls="keychange-2" aria-selected="false" tabindex="-1"' "tabs: the second tab is roving-tabindex"
assert_contains "$PAGE" '<section class="tab-panel" id="keychange-2" role="tabpanel"' "tabs: each key change keeps its id as a panel, so deep links still land"
assert_contains "$PAGE" "ArrowRight" "tabs: arrow keys move between tabs"
assert_contains "$PAGE" '<a href="#key-changes">Key changes</a>' "tabs: the contents names the tab set once"

# 4. no network refs in <head>
assert_not_contains "$HEAD" "http://" "head has no http:// references"
assert_not_contains "$HEAD" "https://" "head has no https:// references"
assert_not_contains "$HEAD" " src=" "head has no external src= attributes"

# 5. source links keep their behaviour; a script URL never becomes a link
LINKS="$TMP/links.json"
cat >"$LINKS" <<'JSON'
{"title": "Links", "sections": [],
 "references": [{"title": "Upstream", "url": "https://example.com/pr/1"},
                {"title": "Sneaky", "url": "javascript:alert(1)"}]}
JSON
assert_exit 0 "links: renders" -- "$TEST_PYTHON" "$RENDER_SCRIPT" --input "$LINKS" -o "$TMP/links.html"
LPAGE="$(cat "$TMP/links.html" 2>/dev/null)"
assert_contains "$LPAGE" '<a href="https://example.com/pr/1" target="_blank" rel="noopener">Upstream</a>' "links: a reference opens in a new tab"
assert_not_contains "$LPAGE" 'javascript:' "links: a javascript: URL is dropped"

assert_eq "" "$(find "$SKILLS/visual-recap" "$SKILLS/visual-plan" "$SKILLS/html-presentation" -name __pycache__)" \
  "render: importing the shared shell leaves no __pycache__ in the skill tree"

# 6. a tree without the shared theme fails loudly instead of falling back to another design
BARE="$TMP/bare"
mkdir -p "$BARE/.agents/skills"
cp -r "$SKILLS/visual-recap" "$SKILLS/visual-plan" "$SKILLS/html-presentation" "$BARE/.agents/skills/"
run "$TEST_PYTHON" "$BARE/.agents/skills/visual-recap/scripts/visual-render.py" --input "$FIXTURE" -o "$TMP/bare.html"
assert_eq 1 "$status" "missing theme: the render fails"
assert_contains "$output" "jplugin-theme.css" "missing theme: the error names the missing theme"

# --- Group E: acceptance-criteria smoke tests ---

# (AC1) visual-plan-shaped model: narrative + file map (with a NEW file) + open questions.
PLAN_FIXTURE="$TMP/plan-model.json"
PLAN_OUT="$TMP/plan-out.html"

cat >"$PLAN_FIXTURE" <<'JSON'
{
  "title": "Widget Export Visual Plan",
  "subtitle": "spec walkthrough",
  "takeaway": "Adds a CSV export button to the widget dashboard.",
  "meta": {},
  "summary_cards": [],
  "sections": [
    {
      "id": "narrative",
      "title": "Narrative",
      "icon": "",
      "body_md": "This plan adds a CSV export button to the widget dashboard so operators can download the current view without leaving the page."
    },
    {
      "id": "file-map",
      "title": "File Map",
      "icon": "",
      "body_md": "- `src/widgets/export.py` — NEW: export handler\n- `src/widgets/dashboard.py` — wires the export button into the toolbar"
    },
    {
      "id": "open-questions",
      "title": "Open Questions",
      "icon": "",
      "body_md": "Should the export include archived widgets, or only active ones? This is hard to reverse once external tooling depends on the CSV shape."
    }
  ],
  "code_blocks": [],
  "references": [],
  "reflection": ""
}
JSON

assert_exit 0 "(AC1) plan fixture renders exit 0" -- "$TEST_PYTHON" "$RENDER_SCRIPT" --input "$PLAN_FIXTURE" -o "$PLAN_OUT"
assert_file_contains "$PLAN_OUT" "CSV export button to the widget dashboard" "(AC1) narrative text present"
assert_file_contains "$PLAN_OUT" "src/widgets/export.py" "(AC1) file-map filename present"
assert_file_contains "$PLAN_OUT" "NEW" "(AC1) file-map NEW marker present"
assert_file_contains "$PLAN_OUT" "archived widgets" "(AC1) open-questions text present"
assert_file_contains "$PLAN_OUT" 'prefers-color-scheme: dark' "(AC1) dark theme follows the system"
assert_file_contains "$PLAN_OUT" '[data-theme="light"]' "(AC1) light-theme CSS signal present"

# (AC3/AC7) recap fixture: file-tree body lists exactly three known entries from
# a --name-status-style list — renderer must neither invent nor drop entries.
RECAP_FIXTURE="$TMP/recap-model.json"
RECAP_OUT="$TMP/recap-out.html"

cat >"$RECAP_FIXTURE" <<'JSON'
{
  "title": "Recap Fixture",
  "subtitle": "faithful rendering",
  "takeaway": "Three files changed.",
  "meta": {},
  "summary_cards": [],
  "sections": [
    {
      "id": "file-tree",
      "title": "File Tree",
      "icon": "",
      "body_md": "A  src/added.py\nM  src/changed.py\nD  src/removed.py"
    }
  ],
  "code_blocks": [],
  "references": [],
  "reflection": ""
}
JSON

assert_exit 0 "(AC3/AC7) recap fixture renders exit 0" -- "$TEST_PYTHON" "$RENDER_SCRIPT" --input "$RECAP_FIXTURE" -o "$RECAP_OUT"
assert_file_contains "$RECAP_OUT" "src/added.py" "(AC3/AC7) added file present"
assert_file_contains "$RECAP_OUT" "src/changed.py" "(AC3/AC7) changed file present"
assert_file_contains "$RECAP_OUT" "src/removed.py" "(AC3/AC7) removed file present"
assert_not_contains "$(cat "$RECAP_OUT")" "src/PHANTOM_NOT_IN_DIFF.py" \
  "(AC3/AC7) renderer invents no entries not in the diff"

# (AC6) checksum guard: the base generator is untouched by post-processor renders.
GEN_AGENTS="$(under_test .agents/skills/html-presentation/scripts)/generate-presentation.py"
CKSUM_AGENTS_BEFORE="$(cksum "$GEN_AGENTS")"

run "$TEST_PYTHON" "$RENDER_SCRIPT" --input "$FIXTURE" -o "$TMP/cksum-guard-out.html"

CKSUM_AGENTS_AFTER="$(cksum "$GEN_AGENTS")"
assert_eq "$CKSUM_AGENTS_BEFORE" "$CKSUM_AGENTS_AFTER" "(AC6) .agents generate-presentation.py untouched by render"

finish
