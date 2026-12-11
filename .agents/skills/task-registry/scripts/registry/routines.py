"""Routine selection — which routine, if any, owns an issue.

`specs/category-routines.md` replaced a policy lattice that computed how much
autonomy an issue permitted. The lattice derived its inputs from untrusted prose,
so it needed a monotonicity guarantee, a claim schema, a downgrade ledger and a
radius tripwire — 923 lines of policy that produced three unattended halts in one
week, two of them from routing preconditions rather than from the work.

A schedule already answers the autonomy question. So the only question left is
selection, and selection is a total function over one label axis:

    labels -> routine name, or None

None is an ordinary answer. An issue with no kind label has not been triaged, and
an issue already carrying the claim label is in flight. Neither is an error, and
neither is a routine's problem.

Everything here reads the *project's* vocabulary through :class:`Config`, which
owns both the shipped defaults and their validation. This module holds only
behaviour, so there is exactly one place each name is defined.
"""

from __future__ import annotations

from typing import Collection, Iterable, List, NamedTuple, Optional, Sequence, Tuple

from .model import by_priority, recorded_prose_dependencies
from .providers.base import ProviderError, has_label

__all__ = [
    "is_escalated",
    "exclusion_label",
    "routine_for_label",
    "select_routine",
    "select_candidates",
    "routine_pool",
    "with_linked_pr_state",
    "LinkedPrStateUnknown",
    "stranded",
    "BLOCKED_OPEN",
    "BLOCKED_UNRESOLVABLE",
    "BLOCKED_UNPARSED",
    "Blocker",
    "Selection",
    "missing_routine_labels",
    "matched_label",
    "unclassified",
]




def is_escalated(labels: Iterable[str], config) -> bool:
    """Whether `labels` contain the configured human-investigation hold."""
    return has_label(labels, config.escalation_label)


def exclusion_label(labels: Collection[str], config) -> Optional[str]:
    """The first configured exclusion label carried by the issue, if any."""
    return next((label for label in config.exclude_labels if has_label(labels, label)), None)


def routine_for_label(label: str, config) -> Optional[str]:
    """The routine that selects `label`, or None when no routine claims it."""
    for routine, labels in config.routine_selectors.items():
        if label in labels:
            return routine
    return None


def select_routine(labels: Iterable[str], config) -> Optional[str]:
    """The routine that owns an issue carrying `labels`, or None.

    Precedence is first-match-wins over the configured chain, so an issue with
    two kind labels resolves deterministically instead of being claimed twice.
    That determinism is not this function's to assert — `load_config` refuses a
    configuration where two routines claim one label, so an ambiguous chain
    cannot reach here. The claim label short-circuits everything: an in-flight
    issue is not a candidate, however it is labelled.
    """
    present = set(labels or ())
    if is_escalated(present, config) or exclusion_label(present, config):
        return None
    if has_label(present, config.claim_label):
        return None
    for label in config.kind_precedence:
        if label in present:
            return routine_for_label(label, config)
    return None


def missing_routine_labels(config, known_labels: Sequence[str]) -> Sequence[str]:
    """Labels the routine machinery needs that the tracker does not have.

    `known_labels` is deliberately NOT optional. A provider that cannot enumerate
    its vocabulary returns None from `known_labels()`, and that is a third state —
    "not checked" — which must never be representable here as an empty result. The
    caller branches on None before it has a vocabulary to check; the type is what
    stops the next caller from reading "could not check" as "nothing missing".
    """
    needed = {label for labels in config.routine_selectors.values() for label in labels}
    #: The claim label belongs here, not just the selectors. It is the only guard
    #: against two runs of one routine picking the same issue, and `select_routine`
    #: excludes on it by *presence* -- so a claim label the tracker never created is
    #: written, silently dropped, and never read back. That failure looks exactly
    #: like a clean backlog, which is what this check exists to make impossible.
    needed.add(config.claim_label)
    needed.add(config.escalation_label)
    known_folded = {label.casefold() for label in known_labels}
    return tuple(sorted(label for label in needed if label.casefold() not in known_folded))


def routine_pool(tasks: Iterable, config, routine: str, include_claimed: bool = False) -> List:
    """The open tasks this routine's selector owns: the kind and claim filters.

    This is what `select` reads linked-pull-request state for -- one tracker
    call per task -- so the pool is cut to the routine's own issues first, and
    the `stranded` backstop covers the same pool. With `include_claimed`, an
    issue carrying the claim label stays in the pool, for a tracker whose
    leases decide whether that claim still holds (registry/lease.py).
    """
    def owner(labels):
        if include_claimed:
            labels = tuple(label for label in labels if not has_label((label,), config.claim_label))
        return select_routine(labels, config)

    return [task for task in tasks if not task.is_terminal and owner(task.labels) == routine]


class LinkedPrStateUnknown(Exception):
    """A pool task whose linked-pull-request state could not be read this run."""

    def __init__(self, task) -> None:
        super().__init__(f"linked pull request state unknown for {task.id}")
        self.task = task


def with_linked_pr_state(pool: Iterable, linked_pr_state) -> List:
    """Each pool task with the provider's answer folded into `extra`.

    `linked_pr_state(task)` is the provider hook; None means it could not
    answer, and that is raised rather than read as clean -- an unanswered
    exclusion is indistinguishable from an empty backlog.
    """
    checked = []
    for task in pool:
        state = linked_pr_state(task)
        if state is None:
            raise LinkedPrStateUnknown(task)
        checked.append(task.with_(extra={**task.extra, **state}))
    return checked


#: Why a declared blocker holds a task back (#192): it resolved to a task that is
#: not done, it names no task the tracker listed, or the task declares it only in
#: prose. A host maps each to its report and must refuse a value it does not know.
BLOCKED_OPEN = "open"
BLOCKED_UNRESOLVABLE = "unresolvable"
BLOCKED_UNPARSED = "unparsed"


class Blocker(NamedTuple):
    """One declared blocker that keeps `task` out of the pick: `reference` as declared, and the `BLOCKED_*` reason."""

    task: object
    reference: str
    reason: str


class Selection(NamedTuple):
    """The tasks a routine may claim, best first, and every blocker that held one back."""

    candidates: Sequence
    blockers: Sequence[Blocker]


def select_candidates(pool: Iterable, tasks: Sequence, resolve_reference) -> Selection:
    """What this routine may claim from the checked pool, and what it held back.

    `pool` is `routine_pool(...)` after `with_linked_pr_state` has filled each
    task's `extra`: an unpooled task list would pass the two pull-request
    filters below unchecked, so this never re-derives the pool from raw tasks.
    `tasks` is everything the tracker listed, closed tasks included, so that a
    blocker outside the pool still resolves, and `resolve_reference` is the
    provider's own reference parser, so a blocker reads the way `show` and
    `claim` read it.

    The exclusions are the contract's step 1, in one place so that no routine
    host re-derives them: an issue is out if another routine's label outranks
    this one, if it already carries the claim label (or, on a tracker with
    leases, if `extra["claim_holder"]` names a lease that still holds), if a pull request for it
    is still open, if one in this repository merged and left it open
    (`stranded`; `closes` cannot reach a merge elsewhere), or if a blocker it
    declares is not done. The two pull-request facts are read off `extra`,
    which `with_linked_pr_state` fills from the provider. The open-PR rule is a
    read rather than a write, and it is strictly more accurate than closing the
    issue on PR creation — it also suppresses re-picking while a PR sits in
    review. Each held blocker comes back with the candidates, so the host
    reports why a task was skipped without deriving it again.
    """
    pool = list(pool)
    blockers = _blockers(pool, tasks, resolve_reference)
    held = {id(blocker.task) for blocker in blockers}
    candidates = [
        task
        for task in pool
        if task.extra.get("unresolved_linked_pr") != "true"
        and not task.extra.get("merged_linked_pr")
        and not task.extra.get("claim_holder")
        and id(task) not in held
    ]
    return Selection(sorted(candidates, key=by_priority), blockers)


def _blockers(pool: Sequence, tasks: Sequence, resolve_reference) -> List[Blocker]:
    """Every pool task's declared blockers that are not done, in pool order (#192).

    A blocker is a `depends-on:` entry. One that names no task is held, never
    read as done: a deleted or unreadable blocker is exactly the case where the
    routine cannot know. A `parent` blocks nothing, because an epic stays open
    while its children are worked.

    A task with no `depends-on:` whose prose names a dependency (`Parent: #83`,
    PKB #91) is held as unparsed until the named task is done, so a human
    records the order as metadata instead of the routine guessing at it.
    """
    found = []
    for task in pool:
        in_prose = not task.depends_on
        declared = recorded_prose_dependencies(task) if in_prose else task.depends_on
        for reference in declared:
            blocker = _resolve(reference, tasks, resolve_reference)
            if blocker is not None and blocker.is_terminal:
                continue
            if in_prose:
                reason = BLOCKED_UNPARSED
            else:
                reason = BLOCKED_OPEN if blocker else BLOCKED_UNRESOLVABLE
            found.append(Blocker(task, reference, reason))
    return found


def _resolve(reference: str, tasks: Sequence, resolve_reference):
    """The listed task `reference` names — by registry id, else by the provider's reading — or None.

    A reference the provider refuses (another repository's issue URL) names no
    task here, so it comes back None and is reported as unresolvable.
    """
    for task in tasks:
        if task.id == reference:
            return task
    try:
        ref = resolve_reference(reference)
    except ProviderError:
        return None
    if ref is None:
        return None
    for task in tasks:
        if task.external is not None and (task.external.provider, task.external.id) == (ref.provider, ref.id):
            return task
    return None


def stranded(tasks: Iterable) -> Sequence[Tuple[object, str]]:
    """(task, merged pull request) for each open task that merge left open (#146).

    Picking one would redo merged work, so `select` names each with the
    `closes` command that finishes what the merge left undone.
    """
    return [
        (task, task.extra["merged_linked_pr"])
        for task in tasks
        if not task.is_terminal and task.extra.get("merged_linked_pr")
    ]


def matched_label(task, config) -> Optional[str]:
    """The label that won precedence for this task — what the routine records."""
    present = set(task.labels)
    for label in config.kind_precedence:
        if label in present:
            return label
    return None


def unclassified(tasks: Iterable, config) -> Sequence:
    """Open tasks no routine can select, because nobody has triaged them.

    Reported rather than silently dropped. Four such issues sitting unselected
    look identical to a broken selector until someone counts them.
    """
    ranked = set(config.kind_precedence)
    return tuple(
        task
        for task in tasks
        if not task.is_terminal
        and not is_escalated(task.labels, config)
        and not (set(task.labels) & ranked)
    )
