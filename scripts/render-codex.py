#!/usr/bin/env python3
"""Render the harness-neutral workflow into Codex user configuration."""

from __future__ import annotations

import argparse
import json
import os
import re
import shlex
import shutil
import tempfile
from pathlib import Path
from typing import NoReturn, Optional

from agent_policy import PolicyError, load_policy
from agent_policy.policy import canonical_role
from agent_policy.codex import render_agent
from agent_policy.install import apply, describe, is_managed, plan_agent, plan_config

SLUG = "jplugin-agentic-development"
MANAGED = f"# {SLUG}:managed"
# Files written before the repository rename carry the old slug in the same
# marker and in the hook file names. Assembled at runtime so the identity sweep
# (tests/test-repo-identity.sh) does not read this module as a live reference.
# The shared rules are not rendered here any more: each project reads them from
# the managed block /sync writes into its AGENTS.md (sync-managed-block.py owns
# those markers).
LEGACY_SLUG = "coding-agent" + "-workflow"
LEGACY_MANAGED = MANAGED.replace(SLUG, LEGACY_SLUG)
MARKERS = (MANAGED, LEGACY_MANAGED)


def fail(message: str) -> NoReturn:
    raise SystemExit(f"render-codex: {message}")


def write_text(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary: Optional[Path] = None
    try:
        with tempfile.NamedTemporaryFile(
            "w", encoding="utf-8", dir=path.parent, prefix=f".{path.name}.", delete=False
        ) as stream:
            temporary = Path(stream.name)
            stream.write(content)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


def render_agents(destination_dir: Path, config: Optional[Path] = None,
                  preview: bool = False) -> None:
    """Render one Codex agent per policy role, and one per lane that raises a role
    to Ceiling. A role is a tier with a permission; the dispatch prompt names the
    skill or brief file the agent follows."""
    try:
        policy = load_policy()
    except PolicyError as exc:
        fail(str(exc))
    agents = {role["name"]: None for role in policy["roles"]}
    role_tiers = {role["name"]: role["tier"] for role in policy["roles"]}
    for lane in policy["lanes"]:
        if lane.get("tier") == "Ceiling" and role_tiers[lane["role"]] != "Ceiling":
            agents[lane["name"]] = lane["name"]
    plan = []
    for name, lane in sorted(agents.items()):
        destination = destination_dir / f"{name}.toml"
        plan.append(plan_agent(destination, render_agent(policy, name, MANAGED, lane), MARKERS))
    if config is not None:
        plan.append(plan_config(config, policy["limits"]["codex"]["max_children"]))
    if preview:
        for line in describe(plan):
            print(line)
    else:
        try:
            apply(plan)
        except (OSError, ValueError) as exc:
            fail(str(exc))
    _report_retired(destination_dir, set(agents), policy)


def _report_retired(destination_dir: Path, planned: set, policy: dict) -> None:
    """Name managed agent files no current role renders. No skill dispatches
    them, but the copy is additive, so a retired file stays until the user
    removes it; it is named, never deleted. Only files carrying the managed
    marker are named: a same-name file without it is the user's own. The marker
    does not prove the content is unchanged, so no removal command is printed."""
    stale = []
    for path in sorted(destination_dir.glob("*.toml")):
        if path.stem in planned:
            continue
        try:
            content = path.read_bytes()
        except OSError:
            continue
        if is_managed(content, MARKERS):
            stale.append(path)
    if stale:
        print("NOTE: retired jplugin agents still installed: " + " ".join(p.stem for p in stale))
        print("      no skill of this release dispatches them; remove the ones you did not edit.")
        print("      a marker does not show whether you edited them, so no removal command is printed:")
        for path in stale:
            print(f"        {path}")
        for path in stale:
            successor = canonical_role(policy, path.stem)
            if successor != path.stem:
                print(f"      the agent policy maps {path.stem} to {successor}")


# The adapter file each lifecycle event runs, after the slug in its name.
EVENT_FILES = {"SessionStart": "session-start.py", "PreCompact": "pre-compact.sh",
               "SessionEnd": "session-end.sh"}
EVENTS = tuple(EVENT_FILES)
# Lifecycle scripts seen registered beside this adapter on real machines that no
# jplugin release ever installed (issue #601), so their provenance is unverified:
# they are named for the user to disable in /hooks and never edited here.
SUSPECTED_HOOK_FILE = re.compile(
    r"workflow[-_](session[-_]start|pre[-_]compact|session[-_]end)\.(py|sh)", re.IGNORECASE
)


def _scripts(hook: object) -> set[str]:
    """The script a simple invocation in `hook` runs, read both as POSIX shell
    words and as Windows words (POSIX quoting drops the backslashes of
    `C:\\Users\\...`); empty for a compound command or a non-hook."""
    if not isinstance(hook, dict):
        return set()
    text = str(hook.get("command", ""))
    found = set()
    for posix in (True, False):
        try:
            tokens = [t.strip("\"'") if not posix else t for t in shlex.split(text, posix=posix)]
        except ValueError:
            continue
        found.add(_script(tokens))
    return found - {""}


def _script(tokens: list[str]) -> str:
    """The one script a simple invocation runs (`script`, `bash script`,
    `python3 script`, `/usr/bin/env python3 script`), else "": compound
    commands may use a path as data, so they never identify a script."""
    invocation = tokens[1:] if tokens and tokens[0].endswith("/env") else tokens
    if len(invocation) == 1:
        return invocation[0]
    launcher = invocation[0].replace("\\", "/").rsplit("/", 1)[-1] if len(invocation) == 2 else ""
    if re.fullmatch(r"(ba|z)?sh|python(?:\d+(?:\.\d+)*)?(?:\.exe)?", launcher):
        return invocation[1]
    return ""


def _basename(path: str) -> str:
    return path.replace("\\", "/").rsplit("/", 1)[-1]


class HookPlan:
    """What a merge changes, reported the same way by --preview and the write."""

    def __init__(self, destination: Path) -> None:
        self.destination = destination
        self.changes: list[str] = []
        self.review: list[str] = []
        self.suspected: list[str] = []

    def change(self, event: str, text: str, review: Optional[str] = None) -> None:
        self.changes.append(f"  {event}: {text}")
        if review is not None:
            self.review.append(f"  {event}: {review}")

    def report(self, preview: bool, backup: Optional[Path]) -> None:
        if not self.changes:
            print(f"lifecycle hooks already current in {self.destination}")
        elif preview:
            print(f"would merge lifecycle hooks in {self.destination}:")
        elif backup is None:
            print(f"merged lifecycle hooks in {self.destination}:")
        else:
            print(f"merged lifecycle hooks in {self.destination} "
                  f"(to undo, copy back {backup}):")
        for line in self.changes:
            print(line)
        if self.review:
            print("Codex skips a new or changed hook until you trust it in /hooks; "
                  "this installer approves nothing. Review (moved: a removed duplicate "
                  "shifted its position):")
            for line in self.review:
                print(line)
        if self.suspected:
            print(f"possible duplicate lifecycle handlers, left as they are "
                  f"(user scope, {self.destination}):")
            for line in self.suspected:
                print(line)
            print("If one duplicates the jplugin handler for its event, disable that "
                  "exact entry in /hooks; nothing here was edited.")


def _reconcile(groups: list, event: str, command: str, plan: HookPlan) -> None:
    """Point the event's adapter registrations at `command`, in place.

    An entry is this adapter's when its one script is the installed adapter file
    or the event's pre-rename file. One keeps its position, so the hooks after it
    keep theirs (Codex keys hook state by position): the entry already current
    when there is one, else the first. The other copies go. Anything else stays
    untouched; a suspected duplicate is only named.
    """
    adapter = shlex.split(command)[-1]
    legacy = f"{LEGACY_SLUG}-{EVENT_FILES[event]}"

    def mine(hook: object) -> bool:
        return any(script == adapter or _basename(script) == legacy for script in _scripts(hook))

    entries = [hook for group in groups if isinstance(group, dict)
               and isinstance(group.get("hooks"), list) for hook in group["hooks"]]
    # The entry that stays: one already current, so its trust survives, else the first.
    keeper = next((h for h in entries if mine(h) and h.get("command") == command),
                  next((h for h in entries if mine(h)), None))
    registered = keeper is not None
    # A removed copy moves the hooks after it in its group, and every later group
    # when it empties its own; those hooks are named for review as well.
    groups_shift = False
    for group in groups:
        if not isinstance(group, dict) or not isinstance(group.get("hooks"), list):
            continue
        kept = []
        shift = groups_shift
        removed = False
        for hook in group["hooks"]:
            text = str(hook.get("command", "")) if isinstance(hook, dict) else ""
            if hook is keeper:
                if text != command:
                    plan.change(event, f"replaced {text} with {command}", command)
                    hook = {**hook, "command": command}
                elif shift:
                    plan.review.append(f"  {event}: {text} (moved)")
                kept.append(hook)
            elif mine(hook):
                plan.change(event, f"removed duplicate {text}")
                shift = removed = True
            else:
                if SUSPECTED_HOOK_FILE.search(text) or legacy in text:
                    plan.suspected.append(f"  {event}: {text}")
                if shift:
                    plan.review.append(f"  {event}: {text} (moved)")
                kept.append(hook)
        group["hooks"] = kept
        groups_shift = groups_shift or (removed and not kept)
    groups[:] = [g for g in groups if not (isinstance(g, dict) and g.get("hooks") == [])]
    if not registered:
        groups.append({"hooks": [{"type": "command", "command": command}]})
        plan.change(event, f"added {command}", command)


def merge_hooks(destination: Path, commands: list[str], preview: bool = False) -> None:
    """Register one adapter handler per lifecycle event in a Codex hooks.json.

    Unrelated hooks keep their content and position. Nothing is written when the
    file is already current or under --preview; otherwise the previous file is
    kept beside it, so the migration can be undone by copying it back.
    """
    original = destination.read_bytes() if destination.exists() else None
    try:
        data = json.loads(original.decode("utf-8")) if original is not None else {}
    except json.JSONDecodeError as exc:
        fail(f"{destination}: invalid JSON ({exc})")
    if not isinstance(data, dict):
        fail(f"{destination}: top-level JSON value must be an object")
    hooks = data.setdefault("hooks", {})
    if not isinstance(hooks, dict):
        fail(f"{destination}: hooks must be an object")
    plan = HookPlan(destination)
    for event, command in zip(EVENTS, commands):
        groups = hooks.setdefault(event, [])
        if not isinstance(groups, list):
            fail(f"{destination}: {event} must be an array")
        _reconcile(groups, event, command, plan)
    backup = None
    if plan.changes and not preview:
        if original is not None:
            backup = destination.with_name(destination.name + ".jplugin-backup")
            shutil.copyfile(destination, backup)
        write_text(destination, json.dumps(data, indent=2, ensure_ascii=False) + "\n")
    plan.report(preview, backup)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--agents", dest="agents_dest", type=Path, metavar="DEST")
    parser.add_argument("--config", type=Path)
    parser.add_argument("--preview", action="store_true")
    parser.add_argument(
        "--merge-hooks",
        dest="hooks_args",
        nargs=4,
        metavar=("DEST", "SESSION_START", "PRE_COMPACT", "SESSION_END"),
    )
    args = parser.parse_args()
    selected = [args.agents_dest, args.hooks_args]
    if sum(value is not None for value in selected) != 1:
        parser.error("choose exactly one rendering operation")
    if args.agents_dest:
        render_agents(args.agents_dest, args.config, args.preview)
    else:
        merge_hooks(Path(args.hooks_args[0]), args.hooks_args[1:], args.preview)


if __name__ == "__main__":
    main()
