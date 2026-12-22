#!/usr/bin/env python3
"""task-registry — provider-agnostic task tracking for this harness.

    task-registry show <task-id>        full detail for exactly one task
    task-registry doctor                which provider is selected, and why
    task-registry selectors             routine selector vocabulary, checked upstream
    task-registry select --routine R    the next issue routine R may claim
    task-registry workflow <ref>        which routine owns one issue, and what it runs
    task-registry lanes [<lane>]        every lane, or one lane's playbook — what /go matches and records
    task-registry claim <ref> --routine R  write the claim label onto one issue
    task-registry escalate <ref> ...    hold an unresolved investigation and report it
    task-registry closes <pr>           close what a merged PR's closing keywords left open

Dry-run is the default for every command. `--apply` is the only way anything is
written, and external writes additionally honour `require_write_approval`.

Exit codes: 0 success · 1 failure or partial failure · 2 usage error.

Stdlib only, Python 3.8+. No SDK for either tracker.
"""

from __future__ import annotations

import argparse
import os
import re
import sys
import time
import traceback
from datetime import datetime, timezone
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
    Selection,
    index_owner,
    load_config,
    select_provider,
    skill_on_disk,
)
from registry.closure import close_merged  # noqa: E402
from registry.lanes import LaneCatalogueError, catalogue  # noqa: E402
from registry.lease import claimant_identity, holder as lease_holder  # noqa: E402
from registry.providers import FALLBACK_PROVIDER, build_provider  # noqa: E402
from registry.providers.base import (  # noqa: E402
    ProviderError,
    ProviderUnavailable,
    WriteGate,
    WriteNotAuthorized,
    add_unique_labels,
    has_label,
)
from registry.model import Task, TaskModelError  # noqa: E402
from registry.detail import Registry  # noqa: E402
from registry.escalation import EscalationError, EscalationRequest, escalate_task  # noqa: E402
from registry.index import IndexUnreadable  # noqa: E402
from registry.routines import (  # noqa: E402
    BLOCKED_OPEN,
    BLOCKED_UNPARSED,
    BLOCKED_UNRESOLVABLE,
    LinkedPrStateUnknown,
    exclusion_label,
    is_escalated,
    routine_pool,
    with_linked_pr_state,
    matched_label,
    missing_routine_labels,
    routine_for_label,
    select_candidates,
    select_routine,
    stranded,
    unclassified,
)
from registry.redaction import Redactor, redactor_for  # noqa: E402
from registry.retire import retire_index  # noqa: E402
from registry.upsert import derive_id, upsert_task  # noqa: E402

COMMANDS = (
    "show", "doctor", "upsert", "selectors", "select", "claim", "workflow", "escalate",
    "lanes", "closes", "list", "retire-index",
)


class ClaimExcluded(Exception):
    """A configured exclusion label makes the issue ineligible for a claim."""


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="task-registry",
        description=__doc__.split("\n\n")[0],
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    parser.add_argument("command", choices=COMMANDS)
    parser.add_argument(
        "task_id", nargs="?",
        help="task id, required by `show`; issue ref for `claim` and `workflow`; lane name "
        "for `lanes`; merged pull request for `closes`"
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
    parser.add_argument(
        "--routine", help="routine name, required by `select`"
    )
    parser.add_argument(
        "--claimant",
        help="who `claim` claims as (default: the Actions run, else this host and checkout)",
    )
    parser.add_argument("--verbose", action="store_true", help="print every finding")
    parser.add_argument("--all", action="store_true", help="list every task, done and cancelled included (list)")
    parser.add_argument(
        "--offline", action="store_true",
        help="read no tracker: where the index lives, then the pending records or the file rows (list; the hooks)",
    )
    parser.add_argument("--report", help="also write the output to this file")
    parser.add_argument("--reason", help="escalation reason")
    parser.add_argument("--reproduction-state", help="escalation reproduction verdict")
    parser.add_argument("--run-at", help="timezone-aware escalation timestamp")
    parser.add_argument("--repro-command", help="exact attempted reproduction command")
    parser.add_argument("--observed", help="observed result and remaining gap")
    parser.add_argument("--evidence-unavailable", help="why no evidence reference survives")
    parser.add_argument("--blocker-file", help="optional blocker request v1 JSON file")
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
    if args.command == "escalate":
        if args.report:
            print("task-registry: `escalate` does not accept --report", file=sys.stderr)
            return 2
        try:
            args.escalation_request = EscalationRequest(
                args.task_id, args.reason, args.reproduction_state, args.run_at,
                args.repro_command, args.observed, tuple(args.evidence),
                args.evidence_unavailable, args.blocker_file,
            )
        except EscalationError as exc:
            print(f"task-registry: {exc}", file=sys.stderr)
            return 2

    config_fault = None
    try:
        config = load_config(root)
    except ConfigError as exc:
        if args.command == "lanes":
            # A question about how the code works is not blocked by a tracker
            # typo: `lanes` needs a directory read and, for a routine lane, one
            # configuration block. It reads no provider, so it is dispatched
            # here, before one is selected or built.
            output, code = _lanes(root, args.task_id, exc)
            print(redact(output))
            return code
        if args.command != "doctor":
            print(f"task-registry: {exc}", file=sys.stderr)
            # `workflow` separates "the thing you named is absent" (1) from "this
            # tool is misconfigured" (2) so an unattended caller can retry the
            # first and page a human for the second. Every other command predates
            # that split and keeps its single failure code.
            return 2 if args.command == "workflow" else 1
        config_fault = exc
        config = load_config(root, strict=False)
    redact.adopt(redactor_for(config))

    if args.command == "lanes":
        output, code = _lanes(root, args.task_id, config)
        print(redact(output))
        return code

    # `list --offline` serves the hooks, which make no network call: only a
    # declared provider can make the tracker the index, so nothing is detected.
    offline = args.command == "list" and args.offline
    selection = (
        Selection(config.provider or FALLBACK_PROVIDER, "offline: declared provider only", bool(config.provider))
        if offline else select_provider(config)
    )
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

    owner = index_owner(Selection(provider_name, reason, bool(args.provider) or selection.explicit))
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
    if command == "list":
        return registry.list_open(include_all=args.all, offline=args.offline)
    if command == "retire-index":
        return retire_index(registry, apply_writes)
    if command == "doctor":
        return _doctor(registry, args.config_fault), (1 if args.config_fault else 0)
    if command == "selectors":
        return _selectors(registry)
    if command == "select":
        return _select(registry, args.routine)
    if command == "claim":
        try:
            claimant = claimant_identity(args.claimant, registry.config.root)
        except ValueError as exc:
            return f"task-registry: {exc}", 2
        try:
            return _claim(registry, args.routine, args.task_id, apply_writes, claimant)
        except ClaimExcluded as exc:
            return f"task-registry: {exc}", 1
    if command == "workflow":
        return _workflow(registry, args.task_id)
    if command == "escalate":
        return escalate_task(registry, args.escalation_request, apply_writes)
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

    `fault` is whatever strict loading refused. A pointer fault belongs on the
    `configuration:` line — no file loaded, so "none" would be a lie (#82); a
    catalogue fault belongs on the `catalogue:` line; any other fault is a
    loaded file whose [routines] block is inconsistent. Each fault is printed
    once, on the line that owns it.
    """
    status = registry.provider.discover()
    config = registry.config
    pointer_fault = fault if isinstance(fault, ConfigPointerError) else None
    owned_elsewhere = isinstance(fault, (ConfigPointerError, LaneCatalogueError))
    routine_fault = None if owned_elsewhere else fault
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
    if routine_fault:
        lines.append(f"routines:       MISCONFIGURED — {routine_fault}")
    else:
        lines.append(f"routines:       {' > '.join(config.kind_precedence)}")
    if fault:
        lines.append("  Every command except this one refuses to run until it is fixed.")
    return "\n".join(lines)


def _configuration_line(config, pointer_fault) -> str:
    if pointer_fault:
        return f"BROKEN — {pointer_fault}"
    return config.source_path or "none (defaults + local fallback)"


def _lanes(root: str, name, loaded):
    """Every lane, or one lane's playbook — the table /go matches against.

    `loaded` is the Config, or the ConfigError a strict load raised — one value,
    so no caller can hand over both. Either way an interactive-only lane prints:
    its chain is shipped, and nothing in a tracker configuration changes it. A
    routine lane's chain is the one `[routines.skills]` may have replaced, so a
    routine lane asked for BY NAME under a fault exits 2 with that fault — the
    one case where the configuration is load-bearing for what would run next.
    """
    try:
        lanes = catalogue()
    except LaneCatalogueError as exc:
        return f"task-registry: {exc}", 2
    if not name:
        return "\n".join(_lane_block(lanes.lane(n), loaded) for n in lanes.names), 0
    try:
        lane = lanes.lane(name)
    except KeyError as exc:
        return f"task-registry: {exc.args[0]}", 2
    if isinstance(loaded, ConfigError) and lane.is_routine:
        return f"task-registry: {loaded}", 2
    missing = _not_installed(root, _effective_chain(lane, loaded)[0])
    if missing:
        return f"task-registry: lane {lane.name} names {missing}, not installed under " \
            f"{' or '.join(registry_config.SKILL_ROOTS)} — nothing to run", 2
    return _lane_playbook(lane, loaded), 0


def _not_installed(root: str, chain) -> str:
    """The chain's skills absent from both skill roots, comma-joined; empty when all are present."""
    return ", ".join(skill for skill in chain if not skill_on_disk(root, skill))


def _effective_chain(lane, loaded):
    """(chain, note): what would run for `lane`, and why it differs from the file.

    The project's `[routines.skills]` chain when it declared one, else the
    shipped one; under a configuration fault a routine lane falls back to the
    shipped chain and the note says so. The note is empty when nothing differs.
    """
    if isinstance(loaded, ConfigError):
        note = f"shipped — configuration could not be read: {loaded}" if lane.is_routine else ""
        return lane.chain, note
    chain = tuple(loaded.routine_skills.get(lane.name, lane.chain))
    if chain == lane.chain:
        return chain, ""
    return chain, f"[routines.skills] replaced the shipped chain ({' -> '.join(lane.chain)})"


def _lane_block(lane, loaded) -> str:
    kind = lane.routine if lane.is_routine else "interactive"
    lines = [f"lane:    {lane.name} ({kind})"]
    if lane.selects:
        lines.append(f"  selects: {', '.join(lane.selects)}")
    if lane.is_interactive:
        lines.append(f"  cues:    {lane.cues}")
    chain, note = _effective_chain(lane, loaded)
    lines.append(f"  chain:   {' -> '.join(chain) or 'none'}")
    if note:
        lines.append(f"  note:    {note}")
    lines.append(f"  ends:    {lane.ends}")
    if lane.deferred:
        lines.append(f"  status:  deferred — {lane.deferred}")
    return "\n".join(lines)


def _lane_playbook(lane, loaded) -> str:
    """The block, then the shipped steps and Reply — what /go records."""
    lines = [_lane_block(lane, loaded)]
    lines.append("")
    lines.extend(f"{index}. {text}" for index, text in enumerate(lane.steps, 1))
    lines.extend(["", "## Reply", "", lane.reply])
    return "\n".join(lines)


def _selectors(registry: Registry):
    """Report the routine selector vocabulary, and check it against the tracker.

    Two outcomes must not share an exit code. "No issue matched" is an ordinary,
    successful, silent result — a routine with nothing to do is not a failure.
    "The label you configured does not exist upstream" is the halt that opened
    specs/category-routines.md, and it exits non-zero naming the label.
    """
    # No validate call here: load_config already refused an inconsistent
    # configuration, so every command inherits the guarantee rather than this one.
    verdict, code = _selector_upstream_check(registry)
    return "\n".join(_selector_vocabulary(registry.config) + [verdict]), code


def _select(registry: Registry, routine):
    """The next issue a routine may claim, or silence.

    Exit 0 with no candidate line is the ordinary answer — a routine with nothing
    to do is not a failure, and making it one would page somebody every night the
    backlog happened to be clean. An unknown routine name is the opposite: that is
    a configuration mistake, and it exits 2 rather than looking like an empty day.
    """
    config = registry.config
    refusal = _routine_refusal(config, routine, "select")
    if refusal:
        return refusal, 2

    # The routine contract states three preconditions and calls them asserted "once
    # at routine start". `select` IS routine start -- it is the only one of these
    # commands a routine runs -- so they are asserted here. A precondition checked
    # only by a command nobody invokes is prose, which is the failure this whole
    # spec is a response to.
    verdict, code = _selector_upstream_check(registry)
    if code:
        return verdict, code

    try:
        lines, candidates = _select_pool(registry, routine)
        if not candidates and registry.provider.listing_settle_seconds:
            # A tracker's listing can lag a write by seconds: an issue `upsert`
            # had just filed was missing from one `select` and present in the
            # next (#561). One re-read after the settle time; a second miss is
            # the ordinary empty answer.
            time.sleep(registry.provider.listing_settle_seconds)
            lines, candidates = _select_pool(registry, routine)
    except _SelectRefusal as refusal:
        return str(refusal), 1
    if not candidates:
        lines.append(f"candidate:     none — {routine} has nothing to claim")
        return "\n".join(lines), 0

    best = candidates[0]
    reference = best.external.id if best.external else best.id
    lines.append(f"candidate:     {reference} — {best.title}")
    lines.append(f"matched label: {matched_label(best, config)}")
    lines.append(
        f"claim label:   {config.claim_label} — write it with "
        f"`task-registry claim {reference} --routine {routine} --apply --approve` "
        "before branching"
    )
    lines.append(f"remaining:     {len(candidates) - 1} other candidate(s) in this pool")
    return "\n".join(lines), 0


class _SelectRefusal(Exception):
    """`select` cannot vouch for its candidate pool this run: exit 1 with the message."""


def _select_pool(registry: Registry, routine):
    """One read of `routine`'s pool: the report lines and the ranked candidates."""
    config = registry.config
    try:
        tasks = registry.provider.list_tasks()
    except (ProviderError, ProviderUnavailable) as exc:
        raise _SelectRefusal(
            f"task-registry: refusing to select — {registry.provider.name} could not "
            f"complete the issue listing ({exc}), so the candidate pool would be partial"
        )

    if registry.provider.result_truncated:
        raise _SelectRefusal(
            f"task-registry: refusing to select — {registry.provider.name} returned a "
            "truncated read, so the candidate pool is partial and 'nothing to claim' "
            "would be indistinguishable from 'there were more'"
        )

    # A tracker with pull requests that cannot say which are open must refuse:
    # an unanswered exclusion reads as a clean backlog.
    exclusion = registry.provider.linked_pr_exclusion_available()
    if exclusion is False:
        raise _SelectRefusal(
            f"task-registry: refusing to select — {registry.provider.name} could not "
            "report linked pull request state, so the in-flight exclusion cannot be "
            "evaluated. Selecting anyway re-picks every issue already under review and "
            "races on its branch."
        )

    # The linked-PR read costs one tracker call per task, so it runs for the
    # routine's own pool only -- after the kind and claim filters -- and the
    # stranded backstop covers that same pool (another routine's stranded issue
    # is named when that routine runs).
    pool = routine_pool(tasks, config, routine, include_claimed=registry.provider.claim_leases_supported)
    lines = [f"unclassified:  {len(unclassified(tasks, config))} open issue(s) carry no kind label"]
    if exclusion:
        try:
            pool = with_linked_pr_state(pool, registry.provider.linked_pr_state)
        except LinkedPrStateUnknown as exc:
            reference = (
                registry.provider.reference_label(exc.task.external) if exc.task.external else exc.task.id
            )
            raise _SelectRefusal(
                f"task-registry: refusing to select — {registry.provider.name} could not read "
                f"the linked pull request state of {reference} this run, so the in-flight "
                "exclusion cannot be evaluated for it. Selecting anyway could re-pick an issue "
                "already under review."
            )
        lines.append(f"checked:       {len(pool)} candidate(s) for linked pull requests")
    if registry.provider.claim_leases_supported:
        try:
            pool, lapsed = _with_claim_holders(registry, pool)
        except ProviderError as exc:
            raise _SelectRefusal(
                f"task-registry: refusing to select — {registry.provider.name} could not read "
                f"a claim lease this run ({exc}), so whether that issue is in flight is unknown"
            )
        for task in lapsed:
            lines.append(
                f"reclaimable:   {registry.provider.reference_label(task.external)} — it carries "
                f"{config.claim_label}, but no claim on it holds and no pull request for it is "
                "open, so claiming it takes it over"
            )
    for task, pull in stranded(pool):
        lines.append(
            f"stranded:      {registry.provider.reference_label(task.external)} — {pull} merged "
            f"and left it open; close it with `task-registry closes '{pull}' --apply --approve`"
        )
    selection = select_candidates(pool, tasks, registry.provider.resolve_reference)
    lines += [_blocker_line(registry, blocker) for blocker in selection.blockers]
    return lines, selection.candidates


def _with_claim_holders(registry: Registry, pool):
    """Each claimed pool task with the lease that holds it, and the claimed ones none holds.

    A held task gets `extra["claim_holder"]`, which `select_candidates` excludes.
    A task with an open pull request is out already, so its leases are not read.
    """
    claim_label = registry.config.claim_label
    now = datetime.now(timezone.utc)
    checked, lapsed = [], []
    for task in pool:
        if not has_label(task.labels, claim_label) or task.extra.get("unresolved_linked_pr") == "true":
            checked.append(task)
            continue
        held = lease_holder(registry.provider.claim_leases(task, claim_label), now)
        if held:
            checked.append(task.with_(extra={**task.extra, "claim_holder": held.claimant}))
        else:
            checked.append(task)
            lapsed.append(task)
    return checked, lapsed


#: One `select` report line per blocker reason. A reason missing here raises
#: KeyError rather than printing another reason's sentence.
BLOCKER_LINES = {
    BLOCKED_OPEN: "blocked:       {name} by {ref} — not done yet",
    BLOCKED_UNRESOLVABLE: "blocked:       {name} by {ref} — resolves to no task, so it is never read as done",
    BLOCKED_UNPARSED: (
        "unparsed:      {name} names {ref} as a dependency in prose, with no `depends-on:` "
        "metadata — record it as `depends-on: {ref}` or drop the line"
    ),
}


def _blocker_line(registry: Registry, blocker) -> str:
    """The `select` report line for a task held back by a declared blocker (#192)."""
    task = blocker.task
    name = registry.provider.reference_label(task.external) if task.external else task.id
    return BLOCKER_LINES[blocker.reason].format(name=name, ref=blocker.reference)


def _claim(registry: Registry, routine, task_ref, apply_writes: bool, claimant: Optional[str] = None):
    """Take the issue's lease where the tracker has leases, write the claim label,
    then best-effort repair GitHub's native status."""
    config = registry.config
    refusal = _routine_refusal(config, routine, "claim")
    if refusal:
        return refusal, 2
    if not task_ref:
        return "task-registry: `claim` requires the issue this routine is claiming", 2

    verdict, code = _selector_upstream_check(registry)
    if code:
        return verdict, code

    task, refusal = _workflow_task(registry, task_ref)
    if refusal is not None:
        return refusal

    if is_escalated(task.labels, config):
        return (
            f"task-registry: refusing to claim {task_ref} — it carries "
            f"{config.escalation_label} and requires human investigation. A human "
            "must re-triage it and explicitly remove the hold before routine work resumes."
        ), 1

    def validate_labels(labels):
        excluded = exclusion_label(labels, config)
        if excluded:
            raise ClaimExcluded(
                f"refusing to claim {task_ref} — label {excluded!r} matches [routines] exclude_labels."
            )

    validate_labels(task.labels)
    already_claimed = has_label(task.labels, config.claim_label)
    if already_claimed and registry.provider.name != "github":
        return f"claim: {task_ref} already carries {config.claim_label} — nothing to do", 0

    owner_labels = tuple(
        label for label in task.labels if not has_label((label,), config.claim_label)
    )
    actual = select_routine(owner_labels, config)
    if actual != routine:
        owner = actual or "no routine — it carries no kind label"
        return (
            f"task-registry: refusing to claim {task_ref} for {routine!r} — it belongs "
            f"to {owner}. Claiming across routines is how two routines end up on one "
            "issue, which is the collision the claim label exists to prevent."
        ), 1

    closed = registry.provider.claim_issue_is_closed(task)
    if already_claimed and closed:
        return f"claim: {task_ref} already carries {config.claim_label}; closed issue left unchanged", 0
    if closed:
        return f"task-registry: refusing to claim {task_ref} — it is closed", 1

    lease_note = None
    if registry.provider.claim_leases_supported:
        refusal, lease_note = _take_lease(registry, task, task_ref, claimant, validate_labels)
        if refusal:
            return refusal, 1
    message, code = _write_claim(registry, task, task_ref, routine, already_claimed, apply_writes, validate_labels)
    if lease_note and code == 0:
        message += f"; {lease_note}"
    return message, code


def _take_lease(registry: Registry, task, task_ref, claimant: str, validate_labels):
    """Hold the issue's lease for `claimant`: (refusal, None) or (None, what happened).

    The lease is written, then read back: two runs that both found the issue
    free both write, and the earliest lease is the one that holds, so each run
    learns from the same read whether it won. The issue is read again just
    before the write, so a label that excludes it since the first read stops
    the claim before anything is written.
    """
    claim_label = registry.config.claim_label
    provider = registry.provider
    leases = provider.claim_leases(task, claim_label)
    held = lease_holder(leases)
    if held and held.claimant == claimant:
        return None, f"lease already held by {claimant}"
    if held:
        return (
            f"task-registry: refusing to claim {task_ref} — {held.claimant} has held it since "
            f"{held.at:%Y-%m-%d %H:%M} UTC. The claim lapses at {held.lapses:%Y-%m-%d %H:%M} UTC "
            "unless a pull request for it opens first; pick another issue."
        ), None
    validate_labels(provider.get_task(task.external).labels)
    # `select` keeps an issue with an open pull request out however its claim
    # stands; a direct `claim` must not take over such an issue either.
    linked = provider.linked_pr_state(task) if provider.linked_pr_exclusion_available() else {}
    if linked is None or linked.get("unresolved_linked_pr") == "true":
        reason = "its linked pull request state could not be read" if linked is None else "a pull request for it is open"
        return f"task-registry: refusing to claim {task_ref} — {reason}; pick another issue.", None
    provider.write_claim_lease(task, claimant)
    won = lease_holder(provider.claim_leases(task, claim_label))
    if won is None or won.claimant != claimant:
        winner = won.claimant if won else "nobody (the lease written was not read back)"
        return (
            f"task-registry: lost the claim on {task_ref} to {winner}, which claimed it at the "
            "same moment; pick another issue."
        ), None
    if leases:
        last = max(leases, key=lambda lease: (lease.at, lease.order))
        return None, f"lease taken by {claimant}, over {last.claimant}'s claim that lapsed at {last.lapses:%Y-%m-%d %H:%M} UTC"
    return None, f"lease taken by {claimant}"


def _write_claim(registry: Registry, task, task_ref, routine, already_claimed: bool, apply_writes: bool, validate_labels):
    """Put the claim label on, or repair what an earlier claim of this issue left undone."""
    config = registry.config
    if already_claimed:
        run_url = _claim_run_url(registry) if registry.provider.name == "github" else None
        needs_followup = config.mirror_claim_status or bool(run_url)
        if apply_writes and registry.provider.name == "github" and needs_followup:
            if not registry.provider.gate.open:
                required = "native status repair" if config.mirror_claim_status else "run attribution"
                if config.mirror_claim_status and run_url:
                    required = "native status repair and run attribution"
                return (
                    f"claim: {task_ref} already carries {config.claim_label}; no write made, "
                    f"{required} requires --approve"
                ), 0
            try:
                outcomes, status_error = _claim_github_followups(registry, task, run_url)
            except ProviderError as exc:
                return (
                    f"claim: {task_ref} already carries {config.claim_label}; label is intact, "
                    f"but native status repair failed — {exc}"
                ), 1
            message = f"claim: {task_ref} already carries {config.claim_label}"
            if outcomes:
                message += f"; {'; '.join(outcomes)}"
            if status_error:
                return f"{message}; native status repair failed — {status_error}", 1
            if outcomes:
                return message, 0
        return f"claim: {task_ref} already carries {config.claim_label} — nothing to do", 0

    labels = tuple(add_unique_labels(task.labels, (config.claim_label,)))
    registry.provider.claim_task(task.with_(labels=labels), validate_labels)
    message = f"claim: wrote {config.claim_label} to {task_ref} for routine {routine}"
    if registry.provider.name == "github":
        try:
            outcomes, status_error = _claim_github_followups(registry, task, _claim_run_url(registry))
        except ProviderError as exc:
            return f"{message}; label write succeeded, but native status update failed — {exc}", 1
        if outcomes:
            message += f"; {'; '.join(outcomes)}"
        if status_error:
            return f"{message}; label write succeeded, but native status update failed — {status_error}", 1
    return message, 0


def _claim_github_followups(registry, task, run_url: Optional[str]):
    """Apply enabled status mirroring and independent optional run attribution."""
    outcomes = []
    status_error = None
    issue_closed = False
    if registry.config.mirror_claim_status:
        try:
            status_outcome, issue_closed = registry.provider.sync_claim_status(task)
            outcomes.append(status_outcome)
        except ProviderError as exc:
            status_error = str(exc)
    if run_url:
        if issue_closed:
            outcomes.append("attribution skipped (issue is closed)")
        else:
            outcomes.append(registry.provider.add_claim_attribution(task, run_url))
    return outcomes, status_error


def _claim_run_url(registry: Registry) -> Optional[str]:
    """Return only a run URL supplied by a matching GitHub Actions environment."""
    if os.environ.get("GITHUB_ACTIONS", "").casefold() != "true":
        return None
    configured_repository = registry.config.repository or getattr(registry.provider, "repository", None)
    repository = os.environ.get("GITHUB_REPOSITORY", "")
    if (not configured_repository
            or not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository)
            or repository.casefold() != configured_repository.casefold()):
        return None
    run_id = os.environ.get("GITHUB_RUN_ID", "")
    if not re.fullmatch(r"[0-9]+", run_id):
        return None
    if os.environ.get("GITHUB_SERVER_URL", "") != "https://github.com":
        return None
    return f"https://github.com/{repository.casefold()}/actions/runs/{run_id}"


def _routine_refusal(config, routine, command: str) -> Optional[str]:
    """Why `command` cannot run for `routine` (exit 2), or None when it is a configured consumer.

    A producer is not unknown — it is the wrong direction. Saying "unknown
    routine" would send the operator to add a selector for it, which load-time
    validation then refuses. Name the real mistake instead.
    """
    if not routine:
        return f"task-registry: `{command}` requires --routine <name>"
    if routine not in registry_config.PRODUCER_ROUTINES:
        if routine in config.routine_selectors:
            return None
        known = ", ".join(sorted(config.routine_selectors)) or "none configured"
        return f"task-registry: unknown routine {routine!r} — configured routines: {known}"
    return (
        f"task-registry: {routine!r} is a producer routine — it files issues, it does "
        f"not select them. `{command}` takes a consumer routine; run "
        "`task-registry selectors` for the configured ones."
    )


def _workflow(registry: Registry, task_ref):
    """Which routine owns one issue, and what that routine runs — requirement R2.

    `select_routine` has always known the answer; it is wired only as a filter,
    and it returns a bare `None` for five different situations: no kind label, a
    label no routine selects, an issue already claimed, a routine that exists,
    and a routine that is deferred. A human reading `None` guesses between them
    and an unattended caller cannot branch at all, so each gets its own sentence
    and its own exit code here.

    Exit 2 means a human must edit a file before this command can work at all.
    Exit 1 means the command ran and there is no routine to start for this
    reference — wrong reference, closed issue, or a tracker that did not answer.
    A nightly wrapper pages for the first and does not for the second, which is
    why they must not share a code. Distinguishing the exit-1 cases from each
    other is left to the text, because § 3 of specs/workflow-routing.md defines
    only these two non-zero codes.
    """
    config = registry.config
    if not task_ref:
        return "task-registry: `workflow` requires the issue it should look up", 2

    # Checked BEFORE the lookup. A selector label the tracker never created makes
    # every routine match nothing, so "no routine owns this issue" would be
    # returned for an issue that is labelled perfectly well.
    verdict, _upstream_code, fault = _upstream_verdict(registry)
    if fault == UPSTREAM_MISCONFIGURED:
        return verdict, 2
    if fault == UPSTREAM_UNAVAILABLE:
        # An outage is not a misconfiguration. Editing a file will not fix it and
        # the next run probably succeeds, so it must not reach the exit code a
        # wrapper pages on.
        return verdict + "\n  Nothing to edit — the tracker did not answer. Retry.", 1

    task, refusal = _workflow_task(registry, task_ref)
    if refusal is not None:
        return refusal
    if task.is_terminal:
        # A closed issue reads as perfectly routable -- it still carries its kind
        # label -- so without this the command would hand an unattended caller a
        # routine and an exit 0 for work that is already finished.
        return (
            f"task-registry: {task_ref} is {task.status} — no routine starts on a "
            "closed task. Reopen it upstream if the work is not actually done."
        ), 1
    if is_escalated(task.labels, config):
        return (
            f"issue:    {task.external.id if task.external else task.id}  {task.title}\n"
            f"status:   ESCALATED — it carries {config.escalation_label}; human "
            "investigation and explicit re-triage are required before any routine resumes."
        ), 1
    excluded = exclusion_label(task.labels, config)
    if excluded:
        return (
            f"task-registry: {task_ref} is excluded from routines — label {excluded!r} "
            "matches [routines] exclude_labels."
        ), 1
    return "\n".join(_workflow_report(task, config)), 0


def _workflow_task(registry: Registry, task_ref):
    """(task, refusal) — one task by reference, by the cheapest read that works.

    A single-issue lookup is both cheaper than the backlog scan this used to do
    and immune to its truncation defect: a capped `list_tasks` reported an
    issue past the cut as non-existent.
    """
    reference = registry.provider.resolve_reference(str(task_ref))
    if reference is None:
        return _workflow_task_by_scan(registry, task_ref)
    try:
        return registry.provider.get_task(reference), None
    except ProviderUnavailable as exc:
        return None, (
            f"task-registry: {registry.provider.name} did not answer for {task_ref} "
            f"— {exc}. Nothing to edit; retry.", 1
        )
    except ProviderError as exc:
        return None, (
            f"task-registry: no task matches {task_ref!r} in "
            f"{registry.provider.name} — {exc}", 1
        )


def _workflow_task_by_scan(registry: Registry, task_ref):
    """(task, refusal) — the fallback for a reference the provider cannot parse.

    A local `tasks/todo.md` id is not an external reference, so it has no
    single-issue read and the whole backlog must be searched for it.
    """
    try:
        tasks = registry.provider.list_tasks()
    except (ProviderError, ProviderUnavailable) as exc:
        return None, (
            f"task-registry: refusing to answer for {task_ref!r} — "
            f"{registry.provider.name} could not complete the issue listing ({exc}), "
            "so a miss here cannot be told apart from an issue past the cut", 1
        )
    if registry.provider.result_truncated:
        # The pool is partial, so "no task matches" would be indistinguishable
        # from "it was past the cut" -- the same refusal `select` makes.
        return None, (
            f"task-registry: refusing to answer for {task_ref!r} — "
            f"{registry.provider.name} returned a truncated read, so a miss here "
            "cannot be told apart from an issue past the page limit", 1
        )
    for task in tasks:
        if task.id == task_ref:
            return task, None
    return None, (
        f"task-registry: no task matches {task_ref!r} — {registry.provider.name} "
        "could not read it as a reference and no backlog task carries that id", 1
    )


def _workflow_report(task, config) -> list:
    """The six-outcome answer for one issue, as lines a human reads top to bottom."""
    reference = task.external.id if task.external else task.id
    lines = [f"issue:    {reference}  {task.title}"]

    # `matched_label` reads precedence and ignores the claim label, so a claimed
    # issue still reports which routine holds it. Asking `select_routine` here
    # would fold that back into the `None` this command exists to take apart.
    matched = matched_label(task, config)
    routine = routine_for_label(matched, config) if matched else None
    if routine is None:
        lines.append("routine:  none — the issue carries no kind label a routine selects")
        lines.append(f"triage:   label it one of: {', '.join(config.kind_precedence)}")
        return lines

    lines.append(f"routine:  {routine}")
    lines.append(f"matched:  {matched}")
    lines.append(f"chain:    {' -> '.join(_effective_chain(catalogue().lane(routine), config)[0])}")
    # One `status:` key, however many things are true of the issue. A claimed
    # issue whose routine is also deferred used to emit the key twice, and a
    # reader taking the first match got a different answer from one taking the
    # last.
    states = []
    if has_label(task.labels, config.claim_label):
        states.append(
            f"IN FLIGHT — it carries {config.claim_label}, so routine {routine} "
            "already holds it. Do not claim it again."
        )
    deferred = registry_config.DEFERRED_ROUTINES
    if routine in deferred:
        states.append(f"deferred — {routine} is {deferred[routine]}")
    if states:
        lines.append(f"status:   {'; '.join(states)}")
    return lines


def _selector_vocabulary(config) -> list:
    """The configured routine vocabulary, as the operator wrote it."""
    lines = [
        f"claim label:    {config.claim_label}",
        f"escalation:     {config.escalation_label}",
        f"precedence:     {' > '.join(config.kind_precedence)}",
        "selectors:",
    ]
    for routine in sorted(config.routine_selectors):
        lines.append(f"  {routine:<8} {', '.join(config.routine_selectors[routine])}")
    return lines


#: Why an upstream check did not pass. The exit code alone cannot carry this: a
#: tracker that could not be reached and a tracker missing a configured label both
#: fail, but the first is transient and the second needs a human to edit a file.
#: `workflow` maps them to different exit codes, so it needs the distinction.
UPSTREAM_OK = "ok"
UPSTREAM_UNAVAILABLE = "unavailable"
UPSTREAM_MISCONFIGURED = "misconfigured"


def _upstream_verdict(registry: Registry):
    """(verdict, exit code, fault kind) — does the tracker have every selector label?

    The fault kind exists because `_selector_upstream_check` returns 1 for two
    different situations, and the comment below has always said they must not be
    confused. Until `workflow` needed to choose between paging and retrying,
    nothing acted on the difference, so one code was enough.
    """
    try:
        known = registry.provider.known_labels()
    except (ProviderError, ProviderUnavailable) as exc:
        # Tried and failed. That is a broken check, not an absent one, and it must
        # not share an exit code with a tracker that has no vocabulary to read.
        return (
            f"upstream check: COULD NOT RUN — {registry.provider.name} has a label "
            f"vocabulary but did not answer: {exc}"
        ), 1, UPSTREAM_UNAVAILABLE
    if known is None:
        # Not a pass. The check did not run, and saying so is the floor.
        return (
            f"upstream check: NOT RUN — {registry.provider.name} cannot enumerate "
            "its label vocabulary"
        ), 0, UPSTREAM_OK

    missing = missing_routine_labels(registry.config, known)
    if not missing:
        return (
            f"upstream check: every selector label exists in {registry.provider.name}"
        ), 0, UPSTREAM_OK

    return (
        "upstream check: FAILED — these configured routine labels do not exist in "
        f"{registry.provider.name}: {', '.join(missing)}\n"
        "  A routine selecting on a label the tracker does not have finds nothing "
        "and exits 0. That is the halt this check exists to make loud.\n"
        "  Fix: create them in the tracker, or drop them from the routine "
        "configuration ([routines.selectors], kind_precedence, claim_label, "
        "escalation_label)."
    ), 1, UPSTREAM_MISCONFIGURED


def _selector_upstream_check(registry: Registry):
    """Does the tracker actually have every label a routine selects on?

    The two-value form every pre-existing caller uses. The fault kind is dropped
    here rather than at the call sites so their exit codes are unchanged.
    """
    verdict, code, _ = _upstream_verdict(registry)
    return verdict, code


def _write_report(path: str, text: str) -> None:
    parent = os.path.dirname(os.path.abspath(path))
    if parent:
        os.makedirs(parent, exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text + "\n")


if __name__ == "__main__":
    sys.exit(main())
