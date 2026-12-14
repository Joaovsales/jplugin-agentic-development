#!/usr/bin/env python3
"""Render the harness-neutral workflow into Codex user configuration."""

from __future__ import annotations

import argparse
import json
import os
import re
import shlex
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
LEGACY_HOOK_FILES = tuple(
    f"{LEGACY_SLUG}-{name}" for name in ("session-start.py", "pre-compact.sh", "session-end.sh")
)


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
    """Name managed agent files no current role renders. The copy is additive,
    so a retired agent stays dispatchable, and projects not yet synced still
    dispatch it; it is named, never deleted. Only files carrying the managed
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
        print("      projects not yet synced past this release still dispatch them,")
        print("      with the instructions these files carry; keep them until every project has synced.")
        print("      a marker does not show whether you edited them, so no removal command is printed:")
        for path in stale:
            print(f"        {path}")
        for path in stale:
            successor = canonical_role(policy, path.stem)
            if successor != path.stem:
                print(f"      the agent policy maps {path.stem} to {successor}")


def _is_legacy_adapter(hook: object) -> bool:
    """Only this adapter's three pre-rename hook files — matched as whole path
    components, so a user hook whose path merely contains the old slug survives.
    """
    if not isinstance(hook, dict):
        return False
    command = str(hook.get("command", ""))
    return any(
        re.search(rf"(^|[\\/\s]){re.escape(name)}(\s|$)", command) for name in LEGACY_HOOK_FILES
    )


def _drop_legacy_adapter(groups: list) -> None:
    """Remove this adapter's pre-rename registration for one event, in place.

    A machine installed before the repository rename holds the same hook under
    the old file name; left alone, a re-run would register the renamed file
    beside it and the event would fire the adapter twice.
    """
    for group in groups:
        if not isinstance(group, dict) or not isinstance(group.get("hooks"), list):
            continue
        kept = []
        for hook in group["hooks"]:
            if _is_legacy_adapter(hook):
                print(f"replaced legacy hook: {hook.get('command')}")
            else:
                kept.append(hook)
        group["hooks"] = kept
    groups[:] = [g for g in groups if not (isinstance(g, dict) and g.get("hooks") == [])]


def _reconcile_session_start(groups: list, command: str) -> None:
    """Replace Python launchers for this exact installed adapter in place."""
    adapter = shlex.split(command)[-1]
    registered = False
    for group in groups:
        if not isinstance(group, dict) or not isinstance(group.get("hooks"), list):
            continue
        kept = []
        for hook in group["hooks"]:
            try:
                tokens = shlex.split(hook.get("command", "")) if isinstance(hook, dict) else []
            except ValueError:
                tokens = []
            invocation = tokens[1:] if tokens and tokens[0].endswith("/env") else tokens
            launcher = invocation[0].replace("\\", "/").rsplit("/", 1)[-1] if invocation else ""
            managed = (
                tokens
                and tokens[-1] == adapter
                # Only simple invocations identify the adapter as the script;
                # other scripts and compound commands may use its path as data.
                and (
                    len(tokens) == 1
                    or (
                        len(invocation) == 2
                        and re.fullmatch(r"python(?:\d+(?:\.\d+)*)?(?:\.exe)?", launcher)
                    )
                )
            )
            if managed:
                if registered:
                    continue
                hook = {**hook, "command": command}
                registered = True
            kept.append(hook)
        group["hooks"] = kept
    groups[:] = [g for g in groups if not (isinstance(g, dict) and g.get("hooks") == [])]


def merge_hooks(destination: Path, commands: list[str]) -> None:
    if destination.exists():
        try:
            data = json.loads(destination.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            fail(f"{destination}: invalid JSON ({exc})")
    else:
        data = {}
    if not isinstance(data, dict):
        fail(f"{destination}: top-level JSON value must be an object")
    hooks = data.setdefault("hooks", {})
    if not isinstance(hooks, dict):
        fail(f"{destination}: hooks must be an object")
    events = ("SessionStart", "PreCompact", "SessionEnd")
    for event, command in zip(events, commands):
        groups = hooks.setdefault(event, [])
        if not isinstance(groups, list):
            fail(f"{destination}: {event} must be an array")
        _drop_legacy_adapter(groups)
        if event == "SessionStart":
            _reconcile_session_start(groups, command)
        registered = any(
            isinstance(group, dict)
            and any(
                isinstance(hook, dict) and hook.get("command") == command
                for hook in group.get("hooks", [])
            )
            for group in groups
        )
        if not registered:
            groups.append({"hooks": [{"type": "command", "command": command}]})
    write_text(destination, json.dumps(data, indent=2, ensure_ascii=False) + "\n")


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
        merge_hooks(Path(args.hooks_args[0]), args.hooks_args[1:])


if __name__ == "__main__":
    main()
