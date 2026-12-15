#!/bin/bash
# tests/test-citations.sh — every file or skill section citation resolves.
#
# WHY THIS EXISTS
#
# Protocol text moved out of CLAUDE.md into .agents/references/ so that each
# rule has exactly one home (specs/single-instruction-file.md § Constraints,
# "Every removed rule keeps exactly one home"). The skills and personas that
# used to say `CLAUDE.md` § *Finding Model* now cite the reference file and a
# heading inside it. A citation is a promise that the reader can go there and
# find the section; a heading renamed or a file moved turns that promise into a
# dead pointer, and nothing else notices — the skill still runs, it just sends
# the agent to a section that is not there.
#
# The checker recognizes file citations (spec § Component contracts,
# "Reference files") and skill citations:
#
#   `<path>.md` § *<Heading>*
#   `/<skill>` § *<Heading>*  →  .agents/skills/<skill>/SKILL.md, else .claude/skills/<skill>/SKILL.md
#
# The target must exist and hold a `## <Heading>` or
# `### <Heading>` line — or a line that opens with a bold `**<Heading>**` or
# `**<Heading>.**` label, the shape the AGENTS.md block's Core Principles use
# for their sub-rules (Observability Discipline, No Silent Failures, Code Graph
# First), which the skills cite by that name. Headings are compared with
# whitespace collapsed, because the prose is hard-wrapped and a citation can
# straddle a line break.
#
# Scope: every Markdown file under .agents/ and .claude/agents/, plus AGENTS.md
# — the files the spec names as citing sites. File paths resolve from the repo
# root first, then relative to the citing file's directory (a skill citing its
# own references/x.md). `<this skill>/…` resolves from the citing skill's
# directory and `<jplugin root>/…` from .agents/, the install root here. Other
# placeholders (`<`, `*`, `?` in the path) are skipped: they are templates for
# the reader to fill, not pointers.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

scan_citations() (
cd "$1" || exit
"$TEST_PYTHON" - <<'PY'
import os
import re
from pathlib import Path

CITE = re.compile(r"`([^`\n]+\.md|/[a-z0-9-]+)`\s+§\s+\*([^*]+?)\*")
HEADING = re.compile(r"^#{2,3} (.+?)\s*$|^\*\*([^*\n]+?)\.?\*\*", re.M)
FENCE = re.compile(r"^ {0,3}(`{3,}|~{3,})(.*)$")
COMMENT = re.compile(r"^ {0,3}<!--")

def collapse(s):
    return re.sub(r"\s+", " ", s).strip()

def visible_lines(text):
    fence = ""
    in_comment = False
    for line in text.splitlines():
        if in_comment:
            in_comment = "-->" not in line
            continue
        marker = FENCE.match(line)
        if fence:
            if marker and marker[1].startswith(fence) and not marker[2].strip():
                fence = ""
        elif marker and (marker[1].startswith("~") or "`" not in marker[2]):
            fence = marker[1]
        elif COMMENT.match(line):
            in_comment = "-->" not in line
        else:
            yield line

files = [p for p in Path(".agents").rglob("*.md") if ".claude/worktrees" not in p.as_posix()]
files += list(Path(".claude/agents").glob("*.md"))
files += [Path("AGENTS.md")]
headings = {}
def headings_of(path):
    if path not in headings:
        text = path.read_text(encoding="utf-8", errors="replace")
        visible_text = "\n".join(visible_lines(text))
        headings[path] = {collapse(m.group(1) or m.group(2)) for m in HEADING.finditer(visible_text)}
    return headings[path]

count = 0
for f in files:
    text = f.read_text(encoding="utf-8", errors="replace")
    for m in CITE.finditer(text):
        target, heading = m.group(1), collapse(m.group(2))
        # Harness text names a file from the install (specs/plugin-resolved-payload.md);
        # in this tree the install root is .agents/ and a skill's directory holds it.
        parts = f.parts
        if target.startswith("<this skill>/") and parts[:2] == (".agents", "skills") and len(parts) > 3:
            target = os.path.normpath("/".join(parts[:3]) + "/" + target[len("<this skill>/"):])
        elif target.startswith("<jplugin root>/"):
            target = ".agents/" + target[len("<jplugin root>/"):]
        if any(ch in target for ch in "<*?"):
            continue
        count += 1
        if target.endswith(".md"):
            candidates = [Path(target), f.parent / target]
        else:
            # .claude/skills/ holds the skills only this repository runs (#565).
            candidates = [Path(root) / target[1:] / "SKILL.md" for root in (".agents/skills", ".claude/skills")]
        found = next((c for c in candidates if c.is_file()), None)
        line = text.count("\n", 0, m.start()) + 1
        if found is None:
            print(f"FAIL {f.as_posix()}:{line} cites `{target}` § *{heading}* — file not found")
            continue
        if heading not in headings_of(found):
            print(f"FAIL {f.as_posix()}:{line} cites `{target}` § *{heading}* — no such heading in {found.as_posix()}")
print(f"COUNT {count}")
PY
)

fixture="$(fixture_dir)"
mkdir -p "$fixture/.agents/skills/citation-example"
cat > "$fixture/.agents/skills/citation-example/SKILL.md" <<'MD'
```an inline code span```

## Main heading
### 5. A wrapped heading
```markdown
## Example heading
```
<!--
## Commented heading
-->
**Bold label.** More text.
MD
cat > "$fixture/.agents/skills/citation-example/guide.md" <<'MD'
`/citation-example` § *5. A
wrapped heading*
`/citation-example`
§ *Missing heading*
`/missing-skill` §
*Main heading*
`SKILL.md` § *Bold label*
`/citation-example` § *Example heading*
`/citation-example` § *Commented heading*
MD
cat > "$fixture/AGENTS.md" <<'MD'
`.agents/skills/citation-example/SKILL.md` § *Main heading*
MD
expected="$(cat <<'REPORT'
FAIL .agents/skills/citation-example/guide.md:3 cites `/citation-example` § *Missing heading* — no such heading in .agents/skills/citation-example/SKILL.md
FAIL .agents/skills/citation-example/guide.md:5 cites `/missing-skill` § *Main heading* — file not found
FAIL .agents/skills/citation-example/guide.md:8 cites `/citation-example` § *Example heading* — no such heading in .agents/skills/citation-example/SKILL.md
FAIL .agents/skills/citation-example/guide.md:9 cites `/citation-example` § *Commented heading* — no such heading in .agents/skills/citation-example/SKILL.md
COUNT 7
REPORT
)"
assert_eq "$expected" "$(scan_citations "$fixture" | tr -d '\r')" \
  "Citations: scanner resolves valid skill and path citations and reports invalid skill citations"

report="$(scan_citations "$REPO")"

failures="$(printf '%s\n' "$report" | grep '^FAIL' || true)"
count="$(printf '%s\n' "$report" | sed -n 's/^COUNT //p')"

# Non-vacuity: the scanner must have seen the citations it exists to check.
# Anchored on a floor, not an exact count, so adding a citation never forces a
# test edit.
assert_eq "yes" "$([ "${count:-0}" -ge 20 ] && echo yes || echo "no ($count found)")" \
  "Citations: scanner found at least 20 § citations (not a no-op)"

assert_eq "" "$failures" \
  "Citations: every file or skill section citation resolves"

# The three reference files exist with their fixed heading sets, in order
# (spec § Data models, "Reference files — fixed headings").
check_headings() {  # check_headings <file> <heading>...
  f="$1"; shift
  actual="$(grep -E '^## ' "$f" | sed 's/^## //' | tr -d '\r' | paste -sd'|' -)"
  expected="$(printf '%s|' "$@" | sed 's/|$//')"
  assert_eq "$expected" "$actual" "Citations: $f carries its fixed ## headings in order"
}
check_headings .agents/references/finding-model.md \
  "Four axes" "Emission format" "Expected load" "Confidence anchors" "Gates" \
  "Deferrals" "Resolving an anchor-75 finding"
check_headings .agents/references/review-dispatch-contract.md \
  "The seven items" "Fresh context, never a fork" "Empty is not absent" "Bounded items" "Repo-survey dispatch" \
  "Share intent, withhold conclusions"
check_headings .agents/references/model-routing.md \
  "Tiers" "Ceiling" "Floors" "Agents" "Rules"

# The moved sections have one home: no skill or persona cites CLAUDE.md for them.
stale="$(grep -rnE 'CLAUDE\.md` § \*?(Finding Model|Review Dispatch Contract|Model Routing|Independence Accounting)' \
  .agents .claude/agents 2>/dev/null | grep -vF '.claude/worktrees' || true)"
assert_eq "" "$stale" \
  "Citations: no skill or persona still cites CLAUDE.md for a moved section
${stale}"

finish
