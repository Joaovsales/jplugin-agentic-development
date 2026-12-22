"""The tracker interface every provider implements.

Narrow on purpose. Ten operations and one capability record is everything the
reconciler is allowed to know about a tracker; anything wider leaks GitHub's or
one tracker's shape into the core and makes the next provider a rewrite.

Capability degradation is explicit rather than emulated. A provider that cannot
express a parent link natively says so, the link is preserved in the task's
metadata block, and the result is reported as `inferred`. Nothing here ever
presents an inferred link as a native one.
"""

from __future__ import annotations

import abc
from dataclasses import dataclass
from typing import Callable, Dict, Iterable, List, Optional, Sequence

from ..lease import Lease
from ..model import ExternalRef, Task


class ProviderError(Exception):
    """A provider operation failed. Always names the provider and the cause."""


class ProviderUnavailable(ProviderError):
    """The provider cannot be reached or is not authenticated."""


class WriteNotAuthorized(ProviderError):
    """A write was attempted without `--apply` (or without configured approval)."""


@dataclass(frozen=True)
class Capabilities:
    """What a provider can do natively. Read by the reconciler, shown to the user."""

    comments: bool = False
    labels: bool = False
    offline: bool = False
    atomic_updates: bool = False

    def missing(self) -> Sequence[str]:
        return tuple(name for name, value in vars(self).items() if not value)

    def render(self) -> str:
        return ", ".join(
            f"{name}={'yes' if value else 'no'}" for name, value in vars(self).items()
        )


@dataclass(frozen=True)
class ProviderStatus:
    """Reachability. `detail` is user-facing and must already be redacted."""

    available: bool
    detail: str


@dataclass(frozen=True)
class LinkResult:
    """Outcome of a parent link.

    `native` false means the relationship is preserved in the task metadata
    because the provider has no first-class link — a real limitation, surfaced.
    """

    relation: str
    source: str
    target: str
    native: bool
    detail: str = ""

    def render(self) -> str:
        how = "native" if self.native else "inferred (stored in task metadata)"
        return f"{self.relation}: {self.source} -> {self.target} [{how}]"


class WriteGate:
    """The single place that decides whether an external write may happen.

    Dry-run is the default for every command, so the gate is closed unless the
    caller passed `--apply`. A project may additionally require approval; then
    `--apply` alone is not enough and the reason says which knob to flip.
    """

    def __init__(self, apply: bool = False, require_approval: bool = True, approved: bool = False):
        self.apply = apply
        self.require_approval = require_approval
        self.approved = approved

    @property
    def open(self) -> bool:
        if not self.apply:
            return False
        return self.approved or not self.require_approval

    def authorize(self, action: str, provider: str, external: bool = True) -> None:
        """Raise unless this write may proceed.

        `external` false means the write lands inside this repository, where the
        approval requirement has no subject: there is no third-party tracker to
        confirm before touching, and the change is visible in `git diff` like any
        other. `--apply` still gates it.
        """
        if self.apply and not external:
            return
        if self.open:
            return
        if not self.apply:
            raise WriteNotAuthorized(
                f"{provider}: refusing to {action} — dry-run is the default, pass --apply"
            )
        raise WriteNotAuthorized(
            f"{provider}: refusing to {action} — external writes need approval; "
            "re-run with --approve after reviewing what will be sent"
        )


class TrackerProvider(abc.ABC):
    """Provider-facing contract. Implementations hold all tracker specifics."""

    name: str = "abstract"
    capabilities: Capabilities = Capabilities()
    #: URL fragments that identify a task URL belonging to this tracker. Knowing
    #: that `github.com` means GitHub is the provider's knowledge, not the index
    #: parser's — an index that hard-codes it has to be edited for every new
    #: tracker (lens-structure.md § *SOLID*, open/closed).
    url_markers: Sequence[str] = ()
    #: Seconds a just-written task can take to appear in `list_tasks`. `select`
    #: re-reads once after this long when its pool comes back empty; 0 means
    #: the listing is read-your-writes and is never re-read.
    listing_settle_seconds: float = 0

    @classmethod
    def owns_url(cls, url: str) -> bool:
        return any(marker in url for marker in cls.url_markers)

    @classmethod
    def reference_label(cls, ref: ExternalRef) -> str:
        """How this tracker's reference is written in prose. `PROJ-7`, `#42`, ..."""
        return ref.id

    @classmethod
    def keyword_reference(cls, raw: str) -> Optional[str]:
        """`raw` as a PR's `Closes` keyword takes it, or None: only a tracker that closes issues from a PR body has one."""
        return None

    def __init__(self, config, gate: Optional[WriteGate] = None) -> None:
        self.config = config
        self.gate = gate or WriteGate()
        #: Degradations encountered this run. Surfaced by the CLI, never swallowed.
        self.limitations: List[str] = []
        #: True when a read came back at its page limit, so more tasks may exist.
        #: A write that assumed it had seen every task would create duplicates of
        #: the ones past the cut, so callers must refuse to publish while set.
        self.result_truncated = False

    def _note(self, detail: str) -> None:
        if detail not in self.limitations:
            self.limitations.append(detail)

    def claim_issue_is_closed(self, task: Task) -> bool:
        """Whether this provider's native state blocks a claim.

        Providers without a native closed/open distinction preserve their
        existing claim behavior; logical registry statuses are not native state.
        """
        return False

    # -- discovery -----------------------------------------------------------
    @abc.abstractmethod
    def discover(self) -> ProviderStatus:
        """Can this provider be used right now, and if not, why not."""

    # -- reads ---------------------------------------------------------------
    @abc.abstractmethod
    def list_tasks(self, open_only: bool = False) -> List[Task]:
        """Every task, or with `open_only` the ones not done or cancelled.

        `open_only` is a hint a tracker can serve with a cheaper query (`list`
        sets it); a caller still filters, since a tracker's "open" can hold a
        task the registry reads as blocked or in progress.
        """

    def linked_pr_state(self, task: Task) -> Optional[Dict[str, str]]:
        """What this task's linked pull requests say about it, or None when unknown.

        Only `select` asks, and only for a routine's own candidates: the read
        can cost a tracker one call per task, so the plain reads never pay it.
        The answer carries `unresolved_linked_pr` ("true" while any pull
        request for the task is open) and, when none is open,
        `merged_linked_pr` naming a pull request of this repository that merged
        with a closing keyword and left the task open. None means the state
        could not be read this run, and the caller refuses rather than treat it
        as clean. A tracker whose `linked_pr_exclusion_available()` is None is
        never asked.
        """
        return None

    @abc.abstractmethod
    def get_task(self, ref: ExternalRef) -> Task:
        ...

    @abc.abstractmethod
    def resolve_reference(self, raw: str) -> Optional[ExternalRef]:
        """Turn '#42', 'PROJ-7', or a URL into a reference this provider owns."""

    def closing_references(self, raw: str) -> Sequence[ExternalRef]:
        """The tasks a merged pull request links with a closing keyword, open or closed.

        Not abstract: only a tracker with pull requests can answer, the same way
        `add_labels` is optional. Raises when `raw` is not a merged pull request,
        or when it links a task this tracker cannot write, so a caller never
        closes a subset believing it closed them all.
        """
        raise ProviderError(f"{self.name}: has no pull requests, so no merge closes a task here")

    # -- writes --------------------------------------------------------------
    @abc.abstractmethod
    def create_task(self, task: Task) -> Task:
        ...

    @abc.abstractmethod
    def update_task(self, task: Task) -> Task:
        ...

    def claim_task(self, task: Task, validate_labels: Callable[[Sequence[str]], None]) -> Task:
        """Persist a claim, validating labels again if the provider reloads them."""
        return self.update_task(task)

    #: Whether this tracker records claim leases (registry/lease.py). One that
    #: does not keeps the label-only claim: the label's presence is the claim.
    claim_leases_supported: bool = False

    def claim_leases(self, task: Task, claim_label: str) -> List["Lease"]:
        """Every lease recorded on `task`. Raises ProviderError when it cannot read them."""
        raise ProviderError(f"{self.name}: claim leases are not supported")

    def write_claim_lease(self, task: Task, claimant: str) -> None:
        """Record one lease for `claimant` on `task`, under the write gate."""
        raise ProviderError(f"{self.name}: claim leases are not supported")

    def add_labels(self, task: Task, labels: Sequence[str]) -> None:
        """Add labels without replacing any other task field."""
        raise ProviderError(f"{self.name}: additive label updates are not supported")

    @abc.abstractmethod
    def close_task(self, task: Task, resolution: str = "done") -> Task:
        ...

    @abc.abstractmethod
    def comment(self, task: Task, body: str) -> None:
        ...

    @abc.abstractmethod
    def link_parent(self, child: Task, parent: Task) -> LinkResult:
        ...

    # -- vocabulary ----------------------------------------------------------
    def known_labels(self) -> Optional[Sequence[str]]:
        """The tracker's label vocabulary, or None when it cannot be enumerated.

        Not abstract: most trackers cannot answer this, and forcing every adapter
        to implement a refusal is how you end up with three subtly different
        refusals. None is the honest default and callers must treat it as "not
        checked" rather than "nothing missing" — the difference between a quiet
        pass and a real one.
        """
        return None

    def linked_pr_exclusion_available(self) -> Optional[bool]:
        """Can this tracker say whether an issue has an open linked pull request?

        Three states, because two would hide the one that matters:

        * ``None`` -- the tracker has no linked-pull-request concept at all, so a
          routine's in-flight exclusion simply does not apply. The honest default.
        * ``True``  -- it has the concept and answered this run.
        * ``False`` -- it has the concept and could **not** answer this run.

        ``False`` is a degradation, not an absence, and a caller must refuse rather
        than proceed: an unanswered exclusion reads as "nothing is in flight", which
        is indistinguishable from a clean backlog and re-picks every issue already
        under review.
        """
        return None

    # -- shared helpers ------------------------------------------------------
    def describe(self) -> str:
        return f"{self.name} ({self.capabilities.render()})"


def preserve_labels(existing: Iterable[str], additions: Iterable[str] = ()) -> Sequence[str]:
    """Union that keeps original order and never drops an existing label.

    Label vocabulary belongs to the project, not to this tool. Every `area/*`,
    every maintenance label, every label nobody mapped survives a round trip.
    """
    ordered: List[str] = []
    for label in list(existing) + list(additions):
        if label and label not in ordered:
            ordered.append(label)
    return tuple(ordered)


def has_label(labels: Iterable[str], wanted: str) -> bool:
    """Match provider label identity without depending on letter case."""
    folded = wanted.casefold()
    return any(label.casefold() == folded for label in labels)


def add_unique_labels(existing: Iterable[str], additions: Iterable[str]) -> Sequence[str]:
    """Append labels once under the case-insensitive provider identity rule."""
    ordered = list(existing)
    known = {label.casefold() for label in ordered}
    for label in additions:
        if label and label.casefold() not in known:
            ordered.append(label)
            known.add(label.casefold())
    return tuple(ordered)
