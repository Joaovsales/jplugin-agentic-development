#!/usr/bin/env python3
"""Build the Jplugin star map (docs/map/) as a static site.

    python3 scripts/build-map.py OUT_DIR [--repo ROOT]

OUT_DIR gets the page's own files plus two generated ones:
  map-data.json   phases, skills, lanes, core files, stores, folders, links
  map-files.json  {path: text} for every file the page can open
Nothing generated is committed; .github/workflows/map.yml builds the site.
Preview: python3 scripts/build-map.py /tmp/map && python3 -m http.server -d /tmp/map

Skills, lanes, links and sizes are read from the repository. Written by hand:
which phase a skill sits in (PHASES, RINGS) and what each store and folder is
for. A skill nobody placed lands in the Toolkit, so adding one never breaks
the build.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from map_assets import ASSETS_PREFIX, MANIFEST_REL, build_pilot_assets, copy_asset_files, validate_map_assets
from map_inventory import manifests_present, resolve_inventory

SKILLS = ".agents/skills"
MAX_FILE = 120_000  # bytes; a larger file is listed, and the page links to GitHub for its text
RUNTIME_ALLOWLIST = ("index.html", "map.css", "map.js", "pilot-materials.js")

# (id, name, blurb, skills)
PHASES = [
    ("ideation", "Ideation", "Turn a goal into settled decisions", ["go", "grilling", "grill-me"]),
    ("plan", "Plan and spec", "Write the spec, slice it, hand over", ["plan", "system-design-planning", "slice", "spec-review", "visual-plan"]),
    ("build", "Build", "Close each slice on passing tests", ["build", "tdd", "debug", "refresh", "checkpoint"]),
    ("gate", "Quality gate", "One fresh reviewer, six lenses", ["quality-gate", "security-scan", "verify-evidence", "software-design-expert-review", "receive-review"]),
    ("wrap", "Wrap up", "Learn, test, commit, push, PR", ["wrap-up-session", "learn", "memory-maintain", "verify-deployment", "visual-recap", "auto-push"]),
]
RINGS = [
    ("routines", "Routines", "Skills that can run with nobody watching", ["sweep", "make-it-simpler", "session-recap", "yolo"]),
    ("investigate", "Investigate", "Answers with citations, no diff", ["how", "why", "find-implicit-state-machines", "perf"]),
]
TOOLKIT = ("toolkit", "Toolkit", "Setup, visuals and skill authoring")  # every skill placed nowhere else
CORE_SKILLS = ["task-registry"]
# (path, role, description)
STORES = [
    ("specs/", "Feature specs", "One spec per feature: behaviour, inputs, outputs, edge cases, decisions, acceptance criteria and implementation paths. /plan or /system-design-planning writes it, /slice sizes it into slices, /build builds against it, and wrap-up reconciles it with what shipped."),
    ("tasks/plans/", "Plan files, one per feature", "The plan /slice writes for a spec: a Build Order, one header row per slice, and a handover note under each slice once it closes. /build works through it slice by slice."),
    ("tasks/solutions/", "Typed learning store", "One document per learning, found by grepping its frontmatter (problem_type, module, tags), never bulk-loaded. /learn and /debug write it, and /memory-maintain merges and prunes it."),
    ("tasks/todo.md", "Task index (local provider)", "One row per task: status box, title, stable id, provider link and a one-line summary. Under the GitHub provider the repository's issues take its place. Skills write to it only through /task-registry."),
    ("tasks/history.md", "Session narrative log", "What happened in each session, as a narrative rather than learnings. Wrap-up appends an entry."),
    ("tasks/e2e-log.md", "End-to-end walkthroughs", "The walkthrough behind every user-facing acceptance criterion, checked by /verify-evidence --scope e2e."),
    ("tasks/concepts.md", "Project vocabulary", "A glossary of project terms, bootstrapped by /memory-maintain and grown by /learn. Agents use its vocabulary when naming things."),
    ("tasks/checkpoint.md", "Session snapshots", "A snapshot of where a session stands, written by /checkpoint and /refresh so the work can pause or move to a fresh context."),
    ("docs/conventions.md", "Project conventions", "The project's own conventions that no linter checks. Jplugin ships it as an empty template for the project to fill."),
]
FOLDERS = [
    (".agents/skills/", "The skills, one folder each"), (".agents/references/", "Contracts every skill shares"),
    (".agents/hooks/", "Session start, pre-compact, session end"), (".agents/git-hooks/", "Git hooks the install wires"),
    (".github/workflows/", "CI: tests, Windows, wrap-up check, release"), ("tests/", "The bash test suite"),
    ("evals/", "Skill evals and fixtures"), ("specs/", "Feature specs"), ("tasks/", "Plans, learnings, history"),
    ("docs/", "Tracker contract and audits"), ("design/", "Design prototypes and the plan theme"),
    ("mods/", "Claude Code mods (session-viz)"), ("project-template/", "What /sync installs downstream"),
    ("scripts/", "Release, render and migration scripts"), ("codex/", "Codex adapter"), ("config/", "Agent policy"),
]
EXTRA = ["AGENTS.md", "README.md", "hooks/hooks.json", "docs/task-tracking.md"]
TEXT = (".md", ".py", ".sh", ".json", ".toml", ".yml", ".yaml", ".css", ".txt", ".js", ".html")


def word_count(text):
    return len(re.findall(r"\S+", text))


def frontmatter(text):
    match = re.match(r"---\n(.*?)\n---", text, re.S)
    lines = match.group(1).splitlines() if match else []
    pairs = (line.split(":", 1) for line in lines if ":" in line)
    return {key.strip(): unquote(value.strip()) for key, value in pairs}


def unquote(value):
    """A YAML scalar without its double quotes and the backslashes that escape them."""
    return re.sub(r"\\(.)", r"\1", value[1:-1]) if re.fullmatch(r'".*"', value) else value


def owner(path):
    """The skill a file belongs to, or "core"."""
    match = re.match(rf"{SKILLS}/([^/]+)/", path)
    return match.group(1) if match else "core"


def tracked_files(repo):
    """Every tracked file; the build reads nothing else, so it cannot publish a private one."""
    out = subprocess.run(["git", "-C", str(repo), "ls-files", "-z"], check=True, capture_output=True).stdout
    return [path for path in out.decode("utf-8").split("\0") if (repo / path).is_file()]


def openable(path):
    """Whether the page can open this file: the harness itself, CI and the documents in EXTRA."""
    in_scope = path.startswith((".agents/", ".github/workflows/")) or path in EXTRA
    name = path.rsplit("/", 1)[-1]
    return in_scope and (path.endswith(TEXT) or "." not in name)


def find_links(contents, paths, skill_names):
    """(file -> files it names, skill -> skills it names).

    A file names another by its last two path parts, and a skill by /name.
    """
    by_tail = {}
    for path in paths:
        tail = "/".join(path.split("/")[-2:])
        if not tail.endswith("SKILL.md"):
            by_tail.setdefault(tail, []).append(path)
    longest_first = sorted(skill_names, key=len, reverse=True)
    skill_ref = re.compile(r"(?<![\w./-])/(?:jplugin:)?(" + "|".join(map(re.escape, longest_first)) + r")(?![\w-])")
    links, skill_calls = {}, {name: set() for name in skill_names}
    for path, text in contents.items():
        found = set()
        for tail, targets in by_tail.items():
            if tail in text:
                own = [target for target in targets if owner(target) == owner(path)]
                found.update(own or targets[:1])
        called = set(skill_ref.findall(text)) - {owner(path)}
        found.update(f"{SKILLS}/{name}/SKILL.md" for name in called)
        links[path] = sorted(found - {path})
        if owner(path) != "core":
            skill_calls[owner(path)] |= called
    return links, skill_calls


def read_skills(contents, paths, skill_names, skill_calls):
    skills = {}
    for name in skill_names:
        files = [path for path in paths if owner(path) == name]
        main = contents.get(f"{SKILLS}/{name}/SKILL.md", "")
        skills[name] = {
            "name": name, "description": frontmatter(main).get("description", ""),
            "words": word_count(main), "folderWords": sum(word_count(contents.get(path, "")) for path in files),
            "files": files, "calls": sorted(skill_calls[name]),
            "calledBy": sorted(other for other in skill_names if name in skill_calls[other]),
        }
    return skills


def read_lanes(repo, tracked):
    registry = repo / SKILLS / "task-registry"
    sys.path.insert(0, str(registry / "scripts"))
    from registry.lanes import load_catalogue
    with tempfile.TemporaryDirectory() as lanes_dir:  # load_catalogue reads a whole folder
        for path in tracked:
            if path.startswith(f"{SKILLS}/task-registry/lanes/"):
                shutil.copy(repo / path, lanes_dir)
        catalogue = load_catalogue(lanes_dir)
    lanes = []
    for name in catalogue.names:
        lane = catalogue.lane(name)
        chain = [step.lstrip("/") for step in lane.chain]
        lanes.append({
            "name": name, "kind": "sweep" if "sweep" in chain else "go", "chain": chain, "ends": lane.ends,
            "cues": lane.cues, "steps": list(lane.steps), "file": f"{SKILLS}/task-registry/lanes/{name}.md",
        })
    return lanes


def place(skill_names):
    """(phases, rings), with unplaced skills in the Toolkit and removed skills dropped."""
    known = set(skill_names)
    placed = {name for *_, names in PHASES + RINGS for name in names} | set(CORE_SKILLS)
    for name in sorted(placed - known):
        print(f"build-map: /{name} is placed in scripts/build-map.py but no longer exists", file=sys.stderr)

    def group(ident, title, blurb, names):
        return {"id": ident, "name": title, "blurb": blurb, "skills": [name for name in names if name in known]}
    toolkit = group(*TOOLKIT, [name for name in skill_names if name not in placed])
    return [group(*phase) for phase in PHASES], [group(*ring) for ring in RINGS] + [toolkit]


def _place_from_groups(groups):
    def group(ident, title, blurb):
        return {"id": ident, "name": title, "blurb": blurb, "skills": list(groups.get(ident, []))}

    phases = [group(ident, title, blurb) for ident, title, blurb, _ in PHASES]
    rings = [group(ident, title, blurb) for ident, title, blurb, _ in RINGS] + [group(*TOOLKIT)]
    return phases, rings, list(groups.get("core", []))


def build(repo, *, _state=None):
    """(map data, file texts) for the repository at `repo`."""
    repo = Path(repo).resolve()
    tracked = tracked_files(repo)
    tracked_set = set(tracked)

    validated_assets = None
    has_assets_dir = (repo / ASSETS_PREFIX).exists() or (repo / ASSETS_PREFIX).is_symlink()
    has_asset_manifest = MANIFEST_REL in tracked_set or (repo / MANIFEST_REL).exists()
    if has_assets_dir or has_asset_manifest:
        validated_assets = validate_map_assets(repo, tracked_set)

    paths = sorted(path for path in tracked if openable(path))
    sizes = {path: (repo / path).stat().st_size for path in paths}
    contents = {path: (repo / path).read_text(encoding="utf-8", errors="replace")
                for path in paths if sizes[path] <= MAX_FILE}
    skill_names = sorted({owner(path) for path in paths if path.endswith("/SKILL.md")} - {"core"})
    frontmatters = {
        name: frontmatter(contents.get(f"{SKILLS}/{name}/SKILL.md", ""))
        for name in skill_names
    }
    links, skill_calls = find_links(contents, paths, skill_names)
    skills = read_skills(contents, paths, skill_names, skill_calls)
    lanes = read_lanes(repo, tracked)

    celestial_data = None
    inventory_data = None
    if manifests_present(repo, tracked_set):
        inv = resolve_inventory(repo, tracked_set, skills, lanes, frontmatters)
        phases, rings, core_skills = _place_from_groups(inv["groups"])
        celestial_data = inv["celestial"]
        inventory_data = inv["inventory"]
    else:
        phases, rings = place(skill_names)
        core_skills = [name for name in CORE_SKILLS if name in skills]

    texts = {name: "\n".join(contents.get(path, "") for path in skill["files"]) for name, skill in skills.items()}
    commit = subprocess.run(["git", "-C", str(repo), "log", "-1", "--format=%h %cI"],
                            check=True, capture_output=True, text=True).stdout.split()
    data = {
        "repo": "Joaovsales/jplugin-agentic-development", "commit": commit,
        "version": json.loads((repo / ".claude-plugin/plugin.json").read_text(encoding="utf-8"))["version"],
        "phases": phases, "rings": rings,
        "core": {"skills": core_skills, "files": [path for path in paths if owner(path) == "core"]},
        "skills": skills, "lanes": lanes,
        "stores": [{"path": path, "role": role, "about": about,
                    "users": [name for name in skill_names if path in texts[name]]} for path, role, about in STORES],
        "folders": [{"path": path, "role": role, "files": sum(name.startswith(path) for name in tracked)}
                    for path, role in FOLDERS],
        "links": links, "sizes": sizes,
    }
    if celestial_data is not None:
        data["snapshot_schema"] = 2
        data["celestial"] = celestial_data
        data["inventory"] = inventory_data
    if validated_assets is not None:
        data["pilotAssets"] = build_pilot_assets(validated_assets)
    if _state is not None:
        _state["assets"] = validated_assets
    return data, contents


def copy_page(repo, out, assets=None):
    repo = Path(repo).resolve()
    out = Path(out)
    tracked_set = set(tracked_files(repo))
    out.mkdir(parents=True, exist_ok=True)
    for rel_name in RUNTIME_ALLOWLIST:
        repo_rel = f"docs/map/{rel_name}"
        src = repo / repo_rel
        if repo_rel in tracked_set and src.is_file() and not os.path.islink(src):
            shutil.copy2(src, out / rel_name)
    if assets is not None:
        copy_asset_files(repo, out, assets)


def main():
    parser = argparse.ArgumentParser(description="Build the Jplugin star map as a static site.")
    parser.add_argument("out", type=Path, help="folder to write the site into")
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parent.parent)
    args = parser.parse_args()
    state = {}
    try:
        data, contents = build(args.repo, _state=state)
    except (ValueError, OSError) as exc:
        print(f"build-map: error: {exc}", file=sys.stderr)
        return 1
    copy_page(args.repo, args.out, state.get("assets"))
    for name, value in (("map-data.json", data), ("map-files.json", contents)):
        (args.out / name).write_text(json.dumps(value, separators=(",", ":")), encoding="utf-8")
    print(f"map: {len(data['skills'])} skills, {len(data['lanes'])} lanes, {len(contents)} files -> {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
