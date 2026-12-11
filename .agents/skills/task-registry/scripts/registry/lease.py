"""Routine claim leases: who holds an issue, and until when (#413, #414).

A claim used to be the claim label alone. A label has no owner and no expiry,
so two runs that both read "unlabelled" both claimed (#413), and a run that died,
or whose pull request was closed unmerged, left its issue invisible to every
routine for good (#414).

A lease is a claim with both. Each claim is one issue comment carrying a
marker that names the claimant, and the tracker's own comment timestamp is the
lease start. The holder is the earliest lease still inside `LEASE`, so two runs
that race both post, both re-read, and agree on one winner without a lock. A
lease that lapsed holds nothing, so a dead run's issue comes back to the pool
by itself, and no release step has to run for that to happen.

The claim label stays: people and boards read it. It is no longer what decides
whether an issue is in flight.
"""

from __future__ import annotations

import hashlib
import os
import re
import socket
from datetime import datetime, timedelta, timezone
from typing import Iterable, NamedTuple, Optional

__all__ = ["LEASE", "Lease", "claimant_identity", "holder", "lease_marker", "parse_marker", "parse_time"]

#: How long a claim holds without an open pull request. Longer than any routine
#: run, so a working run is never overtaken; shorter than a day, so a nightly
#: routine picks a dead run's issue back up on its next night.
LEASE = timedelta(hours=12)

#: An unrecorded claim is a claim label applied with no lease comment: one
#: written before leases existed, or by a human. Its lease starts when the label
#: was applied.
UNRECORDED = "unrecorded"

CLAIMANT_RE = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,63}")
MARKER_RE = re.compile(r"^<!-- task-registry:lease claimant=(\S+) -->$", re.MULTILINE)


class Lease(NamedTuple):
    """One claim: who made it, when, and the tracker's order among equal times."""

    claimant: str
    at: datetime
    order: int = 0

    @property
    def lapses(self) -> datetime:
        return self.at + LEASE


def lease_marker(claimant: str) -> str:
    return f"<!-- task-registry:lease claimant={claimant} -->"


def parse_marker(body: str) -> Optional[str]:
    """The claimant a comment body's lease marker names, or None."""
    found = MARKER_RE.search(body or "")
    if found and CLAIMANT_RE.fullmatch(found.group(1)):
        return found.group(1)
    return None


def parse_time(value) -> Optional[datetime]:
    """A tracker's ISO-8601 timestamp as an aware UTC datetime, or None."""
    if not isinstance(value, str):
        return None
    try:
        parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        return None
    return parsed.astimezone(timezone.utc) if parsed.tzinfo else None


def holder(leases: Iterable[Lease], now: Optional[datetime] = None) -> Optional[Lease]:
    """The lease that holds the issue now: the earliest one that has not lapsed.

    There is no lower bound: the tracker stamps a lease, so one that reads as
    newer than this machine's clock is skew, not a lease from the future.
    """
    now = now or datetime.now(timezone.utc)
    live = [lease for lease in leases if now < lease.lapses]
    return min(live, key=lambda lease: (lease.at, lease.order)) if live else None


def claimant_identity(explicit: Optional[str], root: str) -> str:
    """Who this run claims as. The same run gets the same name each time it asks.

    A GitHub Actions run is named by its run id. Any other run is named by its
    host and checkout, hashed: two runs never share a working tree, and the
    hash keeps host names and paths out of a public comment.
    """
    if explicit:
        if not CLAIMANT_RE.fullmatch(explicit) or explicit == UNRECORDED:
            raise ValueError(
                f"--claimant {explicit!r} must be 1-64 letters, digits, '.', '_' or '-', "
                f"start with a letter or digit, and not be {UNRECORDED!r}"
            )
        return explicit
    run_id = os.environ.get("GITHUB_RUN_ID", "")
    if os.environ.get("GITHUB_ACTIONS", "").casefold() == "true" and re.fullmatch(r"[0-9]+", run_id):
        return f"run-{run_id}"
    seed = f"{socket.gethostname()}\0{os.path.realpath(root)}"
    return "host-" + hashlib.sha256(seed.encode("utf-8")).hexdigest()[:12]
