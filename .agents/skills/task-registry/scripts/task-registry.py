#!/usr/bin/env python3
"""task-registry — provider-agnostic task tracking for this harness.

    task-registry show <task-id>        full detail for exactly one task
    task-registry doctor                which provider is selected, and why
    task-registry lanes [<lane>]        every lane, or one lane's playbook — what /go matches and records
    task-registry closes <pr>           close what a merged PR's closing keywords left open

Dry-run is the default for every command. `--apply` is the only way anything is
written, and external writes additionally honour `require_write_approval`.

Exit codes: 0 success · 1 failure or partial failure · 2 usage error.

Stdlib only, Python 3.8+. No SDK for either tracker.
"""

from __future__ import annotations

import argparse
import os
import sys
import traceback
from typing import Optional

# Set before the package is imported, and deliberately: this package lives inside
# a *skills tree* that /sync checks out wholesale into every downstream
# project. Bytecode written next to the source would litter every one of
# those checkouts and show up as an untracked change on the next sync.
sys.dont_write_bytecode = True

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from registry import config as registry_config  # noqa: E402
from registry.config import (  # noqa: E402
    LEGACY_POINTER_FILE,
    LEGACY_POINTER_NOTICE,
    ConfigError,
    ConfigPointerError,
    TRACKER_INDEX,
    index_owner,
    load_config,
    select_provider,
    skill_on_disk,
)
from registry.closure import close_merged  # noqa: E402
from registry.lanes import LaneCatalogueError, catalogue  # noqa: E402
from registry.providers import build_provider  # noqa: E402
from registry.providers.base import (  # noqa: E402
    ProviderError,
    ProviderUnavailable,
    WriteGate,
    WriteNotAuthorized,
)
from registry.model import Task, TaskModelError  # noqa: E402
from registry.detail import Registry  # noqa: E402
from registry.index import IndexUnreadable  # noqa: E402
from registry.redaction import Redactor, redactor_for  # noqa: E402
from registry.retire import retire_index  # noqa: E402
from registry.upsert import derive_id, upsert_task  # noqa: E402

COMMANDS = ("show", "doctor", "upsert", "lanes", "closes", "retire-index")


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="task-registry",
        description=__doc__.split("\n\n")[0],
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    parser.add_argument("command", choices=COMMANDS)
    parser.add_argument(
        "task_id", nargs="?",
        help="task id, required by `show`; lane name for `lanes`; merged pull request "
        "for `closes`"
    )
    parser.add_argument("--repo", default=".", help="project root (default: cwd)")
    parser.add_argument(
        "--apply", action="store_true", help="perform writes (default: dry-run)"
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="explicit no-write mode; overrides --apply if both are given",
    )
    parser.add_argument(
        "--approve",
        action="store_true",
        help="satisfy require_write_approval for this run (external writes only)",
    )
    parser.add_argument(
        "--provider", help="override the selected provider (github|local)"
    )
    parser.add_argument("--verbose", action="store_true", help="print every finding")
    parser.add_argument("--report", help="also write the output to this file")
    # `upsert` content. Structured rather than a free-form body file: every one of
    # these round-trips through the local provider's metadata block and managed
    # sections, so re-running the command replaces the record instead of
    # accreting a second copy of it beside the first.
    parser.add_argument("--title", help="task title (upsert)")
    parser.add_argument("--kind", help="task kind (upsert), e.g. research")
    parser.add_argument("--spec", help="spec path this task is about (upsert)")
    parser.add_argument(
        "--source",
        help="repository path this task is about, recorded as `source:` (upsert); "
        "a sweep finding names its primary file here, not under --spec",
    )
    parser.add_argument("--summary", help="one-paragraph summary (omit to keep an existing index summary)")
    parser.add_argument(
        "--plan",
        help="plan file (tasks/plans/<feature>.md) a new index row is added to (upsert); "
        "omitted, a new row goes to tasks/todo.md. An existing row is edited where it is",
    )
    parser.add_argument(
        "--evidence", action="append", default=[],
        help="evidence line (upsert); repeatable",
    )
    parser.add_argument(
        "--criterion", action="append", default=[],
        help="acceptance criterion (upsert); repeatable",
    )
    parser.add_argument(
        "--reproduction", action="append", default=[],
        help="reproduction step (upsert); repeatable, in order",
    )
    parser.add_argument(
        "--proposed-fix", action="append", default=[],
        help="proposed fix step (upsert); repeatable, in order",
    )
    parser.add_argument(
        "--label", action="append", default=[], help="label (upsert); repeatable"
    )
    parser.add_argument(
        "--derive-id",
        metavar="NAMESPACE",
        help="derive the task id as NAMESPACE.<normalized --source or --spec path> "
        "(upsert); use instead of the positional id so two runs cannot normalize "
        "differently",
    )
    parser.add_argument(
        "--fold-title",
        action="store_true",
        help="also fold --title into the derived id (upsert); a sweep files several "
        "findings against one file and needs the title to keep them apart",
    )
    return parser


def main(argv=None) -> int:
    """Entry point. Every escape from here is redacted before it is printed."""
    redact = Redactor()
    try:
        return _run(argv, redact)
    except SystemExit:
        raise
    except Exception:  # noqa: BLE001 - deliberate, see below
        # An unexpected traceback is still output, and this tool's output can
        # carry an Authorization header picked up along the way.
        # Crashing raw would print it, so the trace is scrubbed first. The
        # failure stays loud and still exits non-zero.
        print(redact(traceback.format_exc()), file=sys.stderr)
        print(
            "task-registry: unexpected failure (trace above, credentials masked)",
            file=sys.stderr,
        )
        return 1


def _run(argv, redact) -> int:
    args = build_parser().parse_args(argv)
    root = os.path.abspath(args.repo)
    if not os.path.isdir(root):
        print(f"task-registry: no such directory: {args.repo}", file=sys.stderr)
        return 2
    if args.command == "show" and not args.task_id:
        print("task-registry: `show` requires a task id", file=sys.stderr)
        return 2
    if args.command == "upsert":
        if bool(args.task_id) == bool(args.derive_id):
            print(
                "task-registry: `upsert` needs exactly one of a task id or "
                "--derive-id NAMESPACE (with --source or --spec)",
                file=sys.stderr,
            )
            return 2
        if args.derive_id and not (args.source or args.spec):
            print("task-registry: `--derive-id` requires --source or --spec", file=sys.stderr)
            return 2
        if args.derive_id and args.source and args.spec:
            print("task-registry: `--derive-id` folds one path; pass --source or --spec, not both", file=sys.stderr)
            return 2
        if args.fold_title and not args.derive_id:
            print("task-registry: `--fold-title` requires --derive-id", file=sys.stderr)
            return 2
        if not args.title:
            print("task-registry: `upsert` requires --title", file=sys.stderr)
            return 2

    if args.command == "lanes":
        # A question about how the code works is not blocked by a tracker typo:
        # `lanes` reads the lane files and the skill trees, and no configuration.
        output, code = _lanes(root, args.task_id)
        print(redact(output))
        return code

    config_fault = None
    try:
        config = load_config(root)
    except ConfigError as exc:
        if args.command != "doctor":
            print(f"task-registry: {exc}", file=sys.stderr)
            return 1
        config_fault = exc
        config = load_config(root, strict=False)
    redact.adopt(redactor_for(config))

    selection = select_provider(config)
    provider_name = args.provider or selection.provider
    reason = (
        f"--provider {provider_name}" if args.provider else selection.reason
    )
    apply_writes = args.apply and not args.dry_run
    gate = WriteGate(
        apply=apply_writes,
        require_approval=config.require_write_approval,
        approved=args.approve,
    )

    try:
        provider = build_provider(provider_name, config, gate)
    except ProviderError as exc:
        print(f"task-registry: {exc}", file=sys.stderr)
        return 2

    # The configuration alone decides where the index lives (D1): a `--provider`
    # override changes which tracker this run writes to, never the index.
    owner = index_owner(selection)
    registry = Registry(config, provider, selection_reason=reason, index_owner=owner)
    try:
        args.config_fault = config_fault
        output, code = _dispatch(args, config, registry, apply_writes)
    except WriteNotAuthorized as exc:
        print(f"task-registry: {exc}", file=sys.stderr)
        return 1
    except (ProviderError, ProviderUnavailable) as exc:
        print(f"task-registry: {exc}", file=sys.stderr)
        return 1
    except ConfigError as exc:
        print(f"task-registry: {exc}", file=sys.stderr)
        return 1
    except IndexUnreadable as exc:
        print(f"task-registry: {exc}", file=sys.stderr)
        return 1

    output = redact(output)
    print(output)
    if args.report:
        _write_report(args.report, output)
    return code


def _derived_id(args) -> str:
    """`--derive-id` folds the primary path and, on request, the title."""
    path = args.source or args.spec
    return derive_id(args.derive_id, path, args.title if args.fold_title else "")


def _dispatch(args, config, registry: Registry, apply_writes: bool):
    command = args.command
    if command == "show":
        return registry.show(args.task_id)
    if command == "upsert":
        try:
            task = Task(
                id=args.task_id or _derived_id(args),
                title=args.title,
                kind=args.kind or "task",
                spec_path=args.spec,
                source_path=args.source,
                summary=args.summary or "",
                evidence=tuple(args.evidence),
                acceptance_criteria=tuple(args.criterion),
                reproduction=tuple(args.reproduction),
                proposed_fix=tuple(args.proposed_fix),
                labels=tuple(args.label),
            )
        except TaskModelError as exc:
            return (f"task-registry: {exc}", 2)
        lines, code = upsert_task(
            registry, task, apply_writes, keep_summary=args.summary is None, plan=args.plan
        )
        return ("\n".join(lines), code)
    if command == "retire-index":
        return retire_index(registry, apply_writes)
    if command == "doctor":
        return _doctor(registry, args.config_fault), (1 if args.config_fault else 0)
    if command == "closes":
        return close_merged(registry, args.task_id)
    # argparse's `choices` already refuses anything outside COMMANDS, so this is
    # unreachable from the CLI. It exists so that adding a command to COMMANDS
    # and forgetting to dispatch it fails by name instead of unpacking None.
    raise AssertionError(f"no dispatch for command {command!r}")


def _index_line(registry: Registry) -> str:
    """Where the index lives, and the one notice a leftover `tasks/todo.md` earns under a tracker index."""
    config = registry.config
    if registry.index_owner != TRACKER_INDEX:
        return config.index_path
    line = f"tracker ({registry.provider.name} issues); pending records in {config.local_detail_dir}/"
    if os.path.isfile(config.path(config.index_path)):
        line += (f"\nnotice:         {config.index_path} is a leftover index nothing writes; "
                 "run `task-registry retire-index` (dry run first, then --apply)")
    return line


def _doctor(registry: Registry, fault: Optional[ConfigError] = None) -> str:
    """Answer 'which tracker am I talking to, and why' without touching anything.

    `fault` is whatever strict loading refused: a pointer fault belongs on the
    `configuration:` line — no file loaded, so "none" would be a lie (#82); a
    catalogue fault belongs on the `catalogue:` line. Each fault is printed
    once, on the line that owns it.
    """
    status = registry.provider.discover()
    config = registry.config
    pointer_fault = fault if isinstance(fault, ConfigPointerError) else None
    lines = [
        f"provider:       {registry.provider.name}",
        f"selected because: {registry.selection_reason}",
        f"configuration:  {_configuration_line(config, pointer_fault)}",
        *([f"notice:         {LEGACY_POINTER_NOTICE}"]
          if config.pointer_file == LEGACY_POINTER_FILE else []),
        f"index:          {_index_line(registry)}",
        f"capabilities:   {registry.provider.capabilities.render()}",
        f"reachable:      {'yes' if status.available else 'no'} — {status.detail}",
        f"write approval: {'required' if config.require_write_approval else 'not required'}"
        + (
            " (configuration asked to drop it; ignored — approval is a floor)"
            if config.approval_relaxation_ignored
            else ""
        ),
        f"label creation: {'allowed' if config.allow_label_creation else 'blocked'}",
        f"offline reads:  {config.offline_reads}",
    ]
    if config.catalogue_fault:
        lines.append(f"catalogue:      BROKEN — {config.catalogue_fault}")
    else:
        lines.append(f"catalogue:      {len(catalogue().names)} lanes")
    if config.obsolete_sections:
        sections = ", ".join(f"[{name}]" for name in config.obsolete_sections)
        lines.append(f"obsolete:       {sections} — no longer read; delete them")
    if fault:
        lines.append("  Every command except this one refuses to run until it is fixed.")
    return "\n".join(lines)


def _configuration_line(config, pointer_fault) -> str:
    if pointer_fault:
        return f"BROKEN — {pointer_fault}"
    return config.source_path or "none (defaults + local fallback)"


def _lanes(root: str, name):
    """Every lane, or one lane's playbook — the table /go matches against."""
    try:
        lanes = catalogue()
    except LaneCatalogueError as exc:
        return f"task-registry: {exc}", 2
    if not name:
        return "\n".join(_lane_block(lanes.lane(n)) for n in lanes.names), 0
    try:
        lane = lanes.lane(name)
    except KeyError as exc:
        return f"task-registry: {exc.args[0]}", 2
    missing = ", ".join(skill for skill in lane.chain if not skill_on_disk(root, skill))
    if missing:
        return f"task-registry: lane {lane.name} names {missing}, not installed under " \
            f"{' or '.join(registry_config.SKILL_ROOTS)} — nothing to run", 2
    return _lane_playbook(lane), 0


def _lane_block(lane) -> str:
    kind = lane.routine if lane.is_routine else "interactive"
    lines = [f"lane:    {lane.name} ({kind})"]
    if lane.selects:
        lines.append(f"  selects: {', '.join(lane.selects)}")
    if lane.is_interactive:
        lines.append(f"  cues:    {lane.cues}")
    lines.append(f"  chain:   {' -> '.join(lane.chain) or 'none'}")
    lines.append(f"  ends:    {lane.ends}")
    return "\n".join(lines)


def _lane_playbook(lane) -> str:
    """The block, then the shipped steps and Reply — what /go records."""
    lines = [_lane_block(lane)]
    lines.append("")
    lines.extend(f"{index}. {text}" for index, text in enumerate(lane.steps, 1))
    lines.extend(["", "## Reply", "", lane.reply])
    return "\n".join(lines)


def _write_report(path: str, text: str) -> None:
    parent = os.path.dirname(os.path.abspath(path))
    if parent:
        os.makedirs(parent, exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text + "\n")


if __name__ == "__main__":
    sys.exit(main())
