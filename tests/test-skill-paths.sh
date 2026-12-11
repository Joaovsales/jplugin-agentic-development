#!/bin/bash
# tests/test-skill-paths.sh — harness text names harness files from the install,
# never from the project (specs/plugin-resolved-payload.md, AC 1, Decision 9).
#
# A skill runs from wherever the harness loaded it: the Claude Code plugin, a
# Codex or Pi install under ~/.agents, or this repository. A project that no
# longer vendors `.agents/` has nothing at a project-relative
# `.agents/skills/<name>/scripts/x.py`, so such a path in skill text works only
# where the project still carries a copy, and then it runs the copy's release,
# not the skill's. Two placeholders replace it:
#
#   <this skill>    the directory the harness loaded the skill from; skill
#                   text reaches its own files as `<this skill>/scripts/x.py`,
#                   another skill's as `<this skill>/../<name>/…` and the
#                   shared references as `<this skill>/../../references/…`
#   <jplugin root>  the install root, `<this skill>/../..`, for text that is
#                   not inside a skill: shared references, personas and the
#                   AGENTS.md managed block
#
# Two failures, both reported as file:line:
#
#   1. a project-relative `.agents/…` path naming a file the install ships;
#      a directory (`/sync` listing vendored `.agents/skills/` copies) or a
#      glob describes the tree and is not a call;
#   2. a placeholder path that resolves to no file or directory in the
#      install, so a rewrite to a bare or misspelt path cannot pass, and a
#      `<this skill>` outside a skill, where it has no meaning.
#
# The template's own tests/ and scripts/ run from this repository and are not
# scanned.
#
# ALLOWLIST names the files whose project-relative paths a later slice of the
# spec removes. It may only shrink: an allowlisted file with no offence left
# fails, so the entry goes when its file is fixed, and the list goes with it.
ALLOWLIST=".agents/skills/sync/SKILL.md"
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
under_test .agents/skills >/dev/null
under_test .agents/references >/dev/null
under_test .agents/agents >/dev/null

# scan <root> — print one `<file>:<line>: <reason>` per offence under <root>,
# a tree shaped like this repository (`.agents/`, `.claude/agents/`, AGENTS.md).
scan() {
  python3 -I - "$1" "${2:-}" <<'PY'
import os, re, sys

root = sys.argv[1]
allow = set(sys.argv[2].split())
allowed_hits = set()
R = os.path.join(root, ".agents")
PROJECT = re.compile(r"(?<![\w./>-])\.agents/(?:skills|references|hooks|git-hooks|agents)/[\w.\-/*{}<>]*[\w\-/*}]")
PLACE = re.compile(r"<(this skill|jplugin root)>(/[\w.\-/*{}<>]*[\w\-/*}>])?")


def files():
    for base in (".agents/skills", ".agents/references", ".agents/agents", ".claude/agents"):
        for d, _, names in os.walk(os.path.join(root, base)):
            for n in sorted(names):
                if n.endswith(".md"):
                    yield os.path.relpath(os.path.join(d, n), root)
    if os.path.isfile(os.path.join(root, "AGENTS.md")):
        yield "AGENTS.md"


def lines(rel):
    with open(os.path.join(root, rel), encoding="utf-8") as fh:
        text = fh.read().split("\n")
    if rel != "AGENTS.md":
        return list(enumerate(text, 1))
    # Only the managed block is harness text; below the end marker is the project's.
    out, inside = [], False
    for n, line in enumerate(text, 1):
        if ":begin -->" in line:
            inside = True
        elif ":end -->" in line:
            break
        elif inside:
            out.append((n, line))
    return out


def vague(path):
    return any(c in path for c in "*{}<>")


for rel in files():
    parts = rel.split("/")
    skill = os.path.join(R, "skills", parts[2]) if rel.startswith(".agents/skills/") and len(parts) > 3 else None
    for n, line in lines(rel):
        for m in PROJECT.finditer(line):
            tok = m.group(0).rstrip(".")
            if vague(tok):
                continue
            if os.path.isfile(os.path.join(root, tok)):
                if rel in allow:
                    allowed_hits.add(rel)
                    continue
                print(f"{rel}:{n}: project-relative path to an installed file: {tok}")
        for m in PLACE.finditer(line):
            name, tail = m.group(1), (m.group(2) or "").rstrip(".")
            if not tail:
                continue  # the placeholder named, not a path through it
            if name == "this skill" and skill is None:
                print(f"{rel}:{n}: <this skill> outside a skill; use <jplugin root>")
                continue
            if vague(tail):
                continue
            base = skill if name == "this skill" else R
            if not os.path.exists(os.path.normpath(base + tail)):
                print(f"{rel}:{n}: <{name}>{tail} resolves to nothing in the install")
for rel in sorted(allow - allowed_hits):
    print(f"{rel}: allowlisted but has no project-relative path left; drop it from ALLOWLIST")
PY
}

begin_case "the template's own text"
run scan "$REPO" "$ALLOWLIST"
assert_exit 0 "the scanner runs over the template"
assert_eq "" "$output" "no skill, reference, persona or managed-block line names a harness file from the project"
end_case

begin_case "the scanner reports each offence by file and line"
F="$(fixture_dir)"
mkdir -p "$F/.agents/skills/alpha/scripts" "$F/.agents/skills/beta/scripts" \
  "$F/.agents/references" "$F/.agents/agents"
: > "$F/.agents/skills/alpha/scripts/a.py"
: > "$F/.agents/skills/beta/scripts/b.py"
: > "$F/.agents/references/shared.md"
cat > "$F/.agents/skills/alpha/SKILL.md" <<'EOF'
run `python3 <this skill>/scripts/a.py`
run `python3 <this skill>/../beta/scripts/b.py`
read `<this skill>/../../references/shared.md`
list vendored `.agents/skills/` and `.agents/skills/beta/` copies
discover `.agents/skills/*/SKILL.md`
run `python3 .agents/skills/beta/scripts/b.py`
run `python3 <this skill>/scripts/missing.py`
EOF
cat > "$F/.agents/agents/persona.md" <<'EOF'
read `<jplugin root>/references/shared.md`
read `<this skill>/../../references/shared.md`
read `<jplugin root>/references/gone.md`
EOF
printf '%s\n' 'read `.agents/references/shared.md`' > "$F/.agents/references/other.md"
printf '%s\n' '<!-- x:begin -->' 'run `.agents/skills/alpha/scripts/a.py`' '<!-- x:end -->' \
  'project text may name `.agents/skills/alpha/scripts/a.py`' > "$F/AGENTS.md"
run scan "$F"
assert_contains "$output" ".agents/skills/alpha/SKILL.md:6: project-relative path to an installed file: .agents/skills/beta/scripts/b.py" "a project-relative call to another skill's script is reported with its line"
assert_contains "$output" ".agents/skills/alpha/SKILL.md:7: <this skill>/scripts/missing.py resolves to nothing" "a skill-relative path to a missing file is reported"
assert_contains "$output" ".agents/agents/persona.md:2: <this skill> outside a skill" "a persona cannot use <this skill>"
assert_contains "$output" ".agents/agents/persona.md:3: <jplugin root>/references/gone.md resolves to nothing" "a root-relative path to a missing file is reported"
assert_contains "$output" ".agents/references/other.md:1: project-relative path" "a shared reference is scanned"
assert_contains "$output" "AGENTS.md:2: project-relative path" "the managed block is scanned"
assert_eq 6 "$(printf '%s\n' "$output" | grep -c .)" "the resolving placeholders, directories, globs and project text below the end marker are not reported"
run scan "$F" ".agents/references/other.md .agents/agents/persona.md"
assert_not_contains "$output" "other.md:1:" "an allowlisted file's project-relative path is not reported"
assert_contains "$output" ".agents/agents/persona.md: allowlisted but has no project-relative path left" "an allowlisted file with nothing left to allow fails, so the list only shrinks"
end_case

finish
