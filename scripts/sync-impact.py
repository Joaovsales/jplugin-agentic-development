#!/usr/bin/env python3
"""Preview the downstream impact between two commits in the template repository."""

import argparse
import json
from pathlib import Path
import runpy
import sys


SYNC_SCRIPTS = Path(__file__).resolve().parents[1] / ".agents/skills/sync/scripts"
PROJECT_FILES = {"AGENTS.md", "CLAUDE.md", ".claude/settings.json"}
RETIRE = runpy.run_path(str(SYNC_SCRIPTS / "sync-retire.py"))
MANAGED = runpy.run_path(str(SYNC_SCRIPTS / "sync-managed-block.py"))


def compare(base_ref, target_ref):
    def git(*args):
        return RETIRE["_git"](".", *args)

    base, target = (
        git("rev-parse", "--verify", "--end-of-options", f"{ref}^{{commit}}").strip()
        for ref in (base_ref, target_ref)
    )
    blocks = []
    for commit in (base, target):
        label = f"{commit}:AGENTS.md"
        blocks.append(MANAGED["extract_source_block"](label, git("show", label)))

    # A RETIRED root's files run from the install, so a change under one reaches
    # a project with the plugin, not with a sync. The target's block decides:
    # it is the revision the project would sync to.
    live, retired = RETIRE["parse_syncable_roots"](RETIRE["read_template_doc"](".", target, None), target)
    synced, installed = ([root.rstrip("/") for root in roots] for roots in (live, retired))

    def under(path, roots):
        return any(path == root or path.startswith(root + "/") for root in roots)

    # See both sides of a move across the managed boundary, even on large diffs.
    changed = git("diff", "--name-only", "--no-renames", "-z", base, target, "--")
    impact = {"base": base, "target": target, "project_sync": [], "plugin_only": [], "other": []}
    for path in sorted(filter(None, changed.split("\0"))):
        if path == "AGENTS.md" and blocks[0] == blocks[1]:
            impact["other"].append(path)
        elif path in PROJECT_FILES or under(path, synced):
            impact["project_sync"].append(path)
        elif path.startswith((".claude-plugin/", "hooks/")) or under(path, installed):
            impact["plugin_only"].append(path)
        else:
            impact["other"].append(path)
    return impact


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", help="last reviewed template commit or tag")
    parser.add_argument("target", help="candidate template commit or tag")
    args = parser.parse_args()
    # The sync helpers own their error types. Keep their diagnostic and an empty
    # report if Git or either snapshot cannot be read.
    try:
        impact = compare(args.base, args.target)
    except (OSError, RETIRE["RetireError"], MANAGED["ManagedBlockError"]) as exc:
        print(f"sync-impact: {exc}", file=sys.stderr)
        return 2
    print(json.dumps(impact, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
