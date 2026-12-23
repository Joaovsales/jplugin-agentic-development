"""Idempotent create-or-update for one task, addressed by its stable ID.

`publish` mints provider tasks for rows that already exist in the index. Nothing
could put a row *there* without a human typing it, so a skill that discovers
durable work at runtime — documentation debt, an unresolved behavioral question —
had no way to record it except by hand-writing Markdown in the index's format.
Two consequences, both bad: the format gets copied into skills that then drift
from it, and "record this once" turns into "append every time it runs".

So this module owns the operation `publish` cannot express: *given an ID, make
exactly one task exist with this content*. Running it twice updates; running it
against a closed task reopens, because the same question recurring is the same
question.

Provider-neutral by construction. Where the canonical body lands is
:func:`resolve_destination`'s decision, and it never widens the write policy the
project already set.
"""

from __future__ import annotations

import os
from dataclasses import dataclass, replace
from enum import Enum
from typing import List, Optional, Tuple

from .config import FILE_INDEX, TRACKER_INDEX
from .index import IndexRefresh, feature_issue_ref, is_pending, load_task_index, read_text, refuse_problems, render_row
from .model import DEFAULT_KIND, Task, is_valid_id, slugify_id
from .providers.base import ProviderError, ProviderUnavailable, preserve_labels
from .routines import is_escalated

#: Where a task's canonical body lives once this command has run.
EXTERNAL = "external"
LOCAL = "local"
LOCAL_PENDING = "local-pending"

TERMINAL = ("done", "cancelled")


class UpsertDisposition(str, Enum):
    """Stable machine outcomes returned to escalation callers."""

    PREVIEW = "preview"
    EXTERNAL = EXTERNAL
    LOCAL = LOCAL
    LOCAL_PENDING = LOCAL_PENDING
    EXISTING_HELD = "existing-held"
    EXISTING_TERMINAL = "existing-terminal"
    FAILED = "failed"
    UNKNOWN = "unknown"

    def __str__(self) -> str:
        return self.value


@dataclass(frozen=True)
class UpsertResult:
    """Machine-readable persistence outcome with compatible legacy rendering."""

    disposition: UpsertDisposition
    task: Optional[Task] = None
    readback: Optional[Task] = None
    detail: str = ""
    lines: Tuple[str, ...] = ()
    code: int = 0

    def reference_summary(self) -> str:
        """Render the confirmed destination without exposing outcome branching."""
        if self.task is None:
            return "unconfirmed"
        if self.disposition is UpsertDisposition.LOCAL_PENDING:
            return f"{self.task.id} (publication pending)"
        return self.task.external.display() if self.task.external else self.task.id


def resolve_destination(provider_name: str, gate, reachable: bool) -> str:
    """Decide where the canonical body belongs. Pure, so it is testable alone.

    Three rules, in order:

    * A project with no tracker has nothing to publish *to*; the local record is
      simply canonical, not a degraded copy of something better.
    * An external provider is written only when the project's existing write
      policy already permits it. This command never relaxes that policy — an
      unattended wrap-up must not be the thing that decides an approval gate
      does not apply tonight.
    * Otherwise the work is kept locally and the pending publication is
      reported. Failing instead would discard documentation debt to protect a
      tracker, which is the wrong thing to protect.

    Reads the **policy** only — `gate.approved or not gate.require_approval` —
    and deliberately not `gate.open`, which also folds in the dry-run flag.
    Destination is a property of the project's configuration, not of whether
    this particular invocation intends to write; conflating them would make the
    preview describe a different run than the one `--apply` performs, and the
    preview is the artifact a human reads before authorizing the write.
    """
    if provider_name == LOCAL:
        return LOCAL
    if not reachable:
        return LOCAL_PENDING
    permitted = gate.approved or not gate.require_approval
    return EXTERNAL if permitted else LOCAL_PENDING


def derive_id(namespace: str, path: str, title: str = "") -> str:
    """Mint the stable ID for a task *about* a repository path.

    `title` is folded in only when given: a sweep files several findings against
    one file and needs the short title to tell them apart, while a spec
    reconciliation task is one-per-spec and keeps the two-part ID it always had.

    Idempotence depends entirely on two runs producing the same ID, and a rule
    that lives only in prose is a rule each caller re-derives by hand. Both
    `spec-reconciliation.feature-c` and `spec-reconciliation.specs-feature-c-md`
    satisfy `is_valid_id`, so a caller who normalizes differently mints a second
    task instead of updating the first — silently, and only on the second run.

    Exposing the derivation makes the mismatch unrepresentable rather than
    merely discouraged.
    """
    return slugify_id(namespace, path, title)


def _local_provider(config, gate):
    """A local writer, regardless of which provider the project selected."""
    from .providers.local import LocalMarkdownProvider

    return LocalMarkdownProvider(config, gate)


def _existing(provider, task_id: str, reference=None) -> Optional[Task]:
    """The task this ID already names, or None if it does not exist yet.

    A provider that *fails to answer* is not the same as one answering "no", so
    the error propagates. Reading a listing failure as absence is precisely how
    a re-run creates the duplicate this command exists to prevent.
    """
    if reference is not None and reference.provider == provider.name:
        return provider.get_task(reference)
    return next((t for t in provider.list_tasks() if t.id == task_id), None)


#: Fields this command owns: the caller recomputes them from scratch each run,
#: so the incoming value replaces whatever is on disk.
#: Everything else belongs to whoever is *working* the task. Overwriting those
#: with a fresh `Task`'s defaults is not an update, it is state loss — a task a
#: human moved to `in_progress` would silently return to `open` on every wrap-up,
#: and an `external` address dropped here makes the next `update_task` fail
#: because the record no longer knows where it lives.
#: `evidence` is neither: it accretes, see `_accreted`.
CARRIED_FROM_EXISTING = ("created_at", "external", "priority", "depends_on", "parent", "area")


def _merge(existing: Optional[Task], incoming: Task) -> Tuple[Task, str]:
    """Fold new content into whatever this ID already holds.

    A closed task reopening is reported separately from an ordinary update: it
    is the signal that a question everyone believed settled came back, and a
    reader who sees only "updated" would not go looking for why.
    """
    if existing is None:
        return incoming, "created"
    carried = {name: getattr(existing, name) for name in CARRIED_FROM_EXISTING}
    carried["evidence"] = _accreted(existing.evidence, incoming.evidence)
    carried["labels"] = tuple(preserve_labels(existing.labels, incoming.labels))
    if existing.status in TERMINAL:
        return incoming.with_(status="open", **carried), "reopened"
    return incoming.with_(status=existing.status, **carried), "updated"


def _accreted(existing: tuple, incoming: tuple) -> tuple:
    """Evidence accretes across runs: each sighting is a witness, not a
    replacement. Order is kept and an entry seen before is not repeated."""
    seen = list(existing)
    seen += [entry for entry in incoming if entry not in seen]
    return tuple(seen)


def _merge_blocker(existing: Optional[Task], incoming: Task) -> Tuple[Task, str]:
    """Merge fresh evidence while freezing an existing blocker's identity/routing."""
    merged, action = _merge(existing, incoming)
    if existing is None:
        return merged, action
    return merged.with_(
        title=existing.title,
        source_path=existing.source_path,
        kind=existing.kind,
    ), action


def _persist(target, task: Task, existing: Optional[Task]) -> Task:
    """Write the task and return the record the provider actually wrote.

    The return value is load-bearing, not decoration: providers enrich the task
    with an :class:`ExternalRef` naming where the body landed, and that ref is
    what `render_row` turns into the index's link. Rendering the row from the
    *input* task instead silently produces a row that indexes nothing.
    """
    if existing is None:
        return target.create_task(task)
    return target.update_task(task)


def _load_index(config, plan: Optional[str] = None, report_skipped: bool = False):
    """The whole index (`tasks/todo.md` and every plan file), refused when any row is malformed."""
    return refuse_problems(load_task_index(config.path, config.index_path, plan), report_skipped)


#: The index outcome of a write under a tracker index that found no row to refresh.
NO_ROW = "no index row (the tracker is the index)"


def _sync_index(
    config, task: Task, *, refresh: Optional[IndexRefresh] = None, plan: Optional[str] = None, append: bool = True
) -> str:
    """Add or refresh the one compact row that points at this task, in the file that holds it.

    A new row goes to `plan` when the caller named the active plan file, else to
    `tasks/todo.md`. `append` false (a tracker index) only refreshes a row that
    already holds the id, such as a plan's feature row, and never adds one.
    """
    index = _load_index(config, plan).writer_for(task.id)
    if refresh is not None:
        return index.apply_refresh(task.id, refresh)
    row = index.by_id(task.id)
    if row is None and not append:
        return NO_ROW
    if row is None:
        index.append_row(task)
        outcome = "row added"
    else:
        index.replace_row(row.line, render_row(task, row.indent))
        outcome = "row refreshed"
    index.save()
    return outcome


def upsert_task_result(registry, task: Task, apply: bool) -> UpsertResult:
    """Persist for escalation callers, preserving human-owned existing tasks."""
    return _upsert_task_result(registry, task, apply, preserve_existing=True)


def upsert_task(
    registry, task: Task, apply: bool, *, keep_summary: bool = False, plan: Optional[str] = None
) -> Tuple[List[str], int]:
    """Compatible human-oriented wrapper, including legacy reopen behavior.

    `plan` names the active plan file a new row is added to (`upsert --plan`).
    """
    result = _upsert_task_result(registry, task, apply, preserve_existing=False, keep_summary=keep_summary, plan=plan)
    return list(result.lines), result.code


def _upsert_task_result(
    registry, task: Task, apply: bool, preserve_existing: bool, *, keep_summary: bool = False,
    plan: Optional[str] = None,
) -> UpsertResult:
    if not is_valid_id(task.id):
        line = f"upsert: {task.id!r} is not a valid task id"
        return UpsertResult(UpsertDisposition.FAILED, detail=line, lines=(line,), code=2)

    config, provider = registry.config, registry.provider
    gate = provider.gate
    tracker = getattr(registry, "index_owner", FILE_INDEX) == TRACKER_INDEX
    # Before the provider is touched at all. AC-19 requires the refusal to precede
    # *any* provider write, and the two index reads below are both incidental: one
    # is skipped on the external path, the other runs after `_persist`. Loading
    # here is what makes the guarantee unconditional -- and makes the dry run
    # refuse identically, so the preview describes the run `--apply` performs.
    _load_index(config, plan, report_skipped=True)
    try:
        status = provider.discover()
        destination = resolve_destination(provider.name, gate, status.available)
        target = provider if destination == EXTERNAL else _local_provider(config, gate)
        index = _load_index(config, plan)
        row = index.by_id(task.id)
        published = row.task.external if row else None
        lookup = published if destination == EXTERNAL else None
        existing = _existing(target, task.id, lookup)
        pending = _pending_record(config, gate, task.id) if tracker and destination == EXTERNAL else None
    except (ProviderError, ProviderUnavailable) as exc:
        line = f"upsert: cannot establish whether {task.id} already exists: {exc}"
        return UpsertResult(UpsertDisposition.FAILED, detail=str(exc), lines=(line,), code=1)

    # The feature issue a pending deferral recorded (`_with_feature_parent`).
    pending_parent = pending.parent if existing is None and pending is not None else None
    preserved = _preserved_result(existing, config) if preserve_existing else None
    if preserved is not None:
        return preserved
    merge = _merge_blocker if preserve_existing else _merge
    merged, action = merge(existing, task)
    if existing is None and pending is not None:
        # Publishing a pending record: its body is the base the issue is created
        # from, and a field this call leaves empty keeps the record's value.
        merged, _ = merge(pending.with_(external=None), _filled_from(pending, task))
    # Pending local storage keeps the already-published issue address.
    if published is not None and published.provider == provider.name:
        merged = merged.with_(external=published)

    refresh = None
    # An external create obtains its address from the provider. Keep the
    # creation path, including publication of an unlinked, prewritten row.
    # A tracker index refreshes only a row that already holds the id, and adds none.
    if not preserve_existing and merged.external is not None and not (tracker and row is None) and (
        existing is not None or (row is not None and destination == LOCAL_PENDING)
    ):
        projected = merged
        if target.name == LOCAL and existing is not None and merged.kind == DEFAULT_KIND:
            # The local writer carries its stored kind when given the default.
            projected = merged.with_(kind=existing.kind)
        refresh = index.writer_for(task.id).plan_refresh(row, projected, keep_summary=keep_summary)

    if not apply:
        # The applied line reports what happened ("created"); the preview reports
        # what would happen, and reads as a typo in the past tense.
        intent = {"created": "create", "updated": "update", "reopened": "reopen"}[action]
        sync = "no index row (the tracker is the index)" if tracker and row is None else "index row would be synced"
        line = f"upsert: would {intent} {merged.id} ({destination}); {sync}"
        return UpsertResult(UpsertDisposition.PREVIEW, task=merged, detail=line, lines=(line,))

    if preserve_existing:
        try:
            existing = _existing(target, task.id, lookup)
        except (ProviderError, ProviderUnavailable) as exc:
            line = f"upsert: cannot refresh {task.id} before persistence: {exc}"
            return UpsertResult(UpsertDisposition.FAILED, detail=str(exc), lines=(line,), code=1)
        preserved = _preserved_result(existing, config)
        if preserved is not None:
            return preserved
        merged, action = _merge_blocker(existing, task)
        if existing is None and pending is not None:
            merged, _ = _merge_blocker(pending.with_(external=None), _filled_from(pending, task))
        if published is not None and published.provider == provider.name:
            merged = merged.with_(external=published)

    if tracker and destination == LOCAL_PENDING and plan:
        # A pending record carries its feature issue as `parent:`, so the later
        # publishing upsert links it without being given `--plan` again (D3).
        merged = _with_feature_parent(config, merged, plan)

    try:
        written = _persist(target, merged, existing)
    except (ProviderError, ProviderUnavailable) as exc:
        # The record is the whole point of the command, so failing to write it is
        # a failure of the command — never a warning attached to a success.
        return _persist_failure(merged, destination, existing, exc)
    except Exception as exc:
        if not preserve_existing:
            raise
        return _persist_failure(merged, destination, existing, exc)

    if preserve_existing:
        result = _structured_success(config, target, destination, action, written, append=not tracker)
        if not (tracker and destination == EXTERNAL and result.code == 0):
            return result
        extra: List[str] = []
        code = _after_publication(config, target, written, None, extra, pending_parent)
        return replace(result, lines=result.lines + tuple(extra), code=code)

    index_outcome = _sync_index(config, written, refresh=refresh, plan=plan, append=not tracker)
    lines = [f"upsert: {action} {written.id} ({destination}); {index_outcome}"]
    code = 0
    if tracker and destination == EXTERNAL:
        code = _after_publication(config, target, written, plan, lines, pending_parent)
    if destination == LOCAL_PENDING:
        lines.append(
            f"upsert: external publication pending — {provider.name} "
            f"{'is unreachable' if not status.available else 'requires approval'}; "
            "the local record is canonical until it is published"
        )
    return UpsertResult(UpsertDisposition(destination), task=written, readback=written, lines=tuple(lines), code=code)


#: Body fields a publishing upsert takes from the pending record when it passes none.
PENDING_BODY_FIELDS = (
    "summary", "acceptance_criteria", "evidence", "reproduction", "proposed_fix", "spec_path", "source_path", "labels",
)


def _filled_from(pending: Task, incoming: Task) -> Task:
    """`incoming` with each empty body field taken from `pending`."""
    filled = {name: getattr(pending, name) for name in PENDING_BODY_FIELDS if not getattr(incoming, name)}
    if incoming.kind == DEFAULT_KIND:
        filled["kind"] = pending.kind
    return incoming.with_(**filled)


def _pending_record(config, gate, task_id: str) -> Optional[Task]:
    """The unpublished `tasks/details/<id>.md` record of `task_id`, or None."""
    local = _local_provider(config, gate)
    reference = local.resolve_reference(task_id)
    if reference is None:
        return None
    record = local.get_task(reference)
    return record if is_pending(record) else None


def _after_publication(
    config, provider, written: Task, plan: Optional[str], lines: List[str], pending_parent: Optional[str] = None
) -> int:
    """Under a tracker index: drop the published task's pending file, link its feature issue.

    The pending file is deleted only after the issue reads back with this task's
    id, so a task is never both published and pending, nor lost (D2, AC7). With
    `--plan`, the issue becomes a sub-issue of the plan's feature issue (D3);
    without it, a published pending record's `pending_parent` (the feature issue
    its own `--plan` named) is used instead.
    Returns the exit code: 1 when the readback or the link failed.
    """
    code = 0
    try:
        readback = provider.get_task(written.external) if written.external else None
    except (ProviderError, ProviderUnavailable) as exc:
        readback, code = None, 1
        lines.append(f"upsert: readback of {written.id} failed, its pending record is kept: {exc}")
    local = _local_provider(config, provider.gate)
    reference = local.resolve_reference(written.id)
    if readback is not None and readback.id == written.id and reference is not None:
        if is_pending(local.get_task(reference)):
            os.remove(config.path(reference.url))
            lines.append(f"upsert: published {written.id}; removed its pending record {reference.url}")
    if plan:
        code = max(code, _link_feature(config, provider, written, plan, lines))
    elif pending_parent:
        code = max(code, _link_under(provider, written, pending_parent, None, lines))
    return code


def _with_feature_parent(config, task: Task, plan: str) -> Task:
    """`task` with `plan`'s feature issue as its parent, when the plan links one other than itself."""
    found = feature_issue_ref(read_text(config.path(plan)), task.spec_path)
    if found is None or found[1] == task.id:
        return task
    return task.with_(parent=found[0])


def _link_feature(config, provider, written: Task, plan: str, lines: List[str]) -> int:
    """Make `written` a sub-issue of `plan`'s feature issue, when the plan links one."""
    found = feature_issue_ref(read_text(config.path(plan)), written.spec_path)
    if found is None:
        lines.append(f"upsert: {plan} links no feature issue; {written.id} has no parent")
        return 0
    ref_text, feature_id = found
    if feature_id == written.id:
        return 0
    return _link_under(provider, written, ref_text, feature_id, lines, source=f"{plan}'s feature link")


def _link_under(
    provider, written: Task, ref_text: str, feature_id: Optional[str], lines: List[str], source: str = "parent"
) -> int:
    """Make `written` a sub-issue of the issue `ref_text` names."""
    if written.external is None:
        return 0
    try:
        reference = provider.resolve_reference(ref_text)
        if reference is None:
            lines.append(f"upsert: {source} {ref_text} names no {provider.name} issue")
            return 1
        parent = Task(id=feature_id or slugify_id("issue", reference.id), title=ref_text, external=reference)
        result = provider.link_parent(written, parent)
    except (ProviderError, ProviderUnavailable) as exc:
        lines.append(f"upsert: could not link {written.id} under {ref_text}: {exc}")
        return 1
    how = "sub-issue" if result.native else "parent metadata"
    lines.append(f"upsert: linked {written.id} under {ref_text} ({how})")
    return 0


def _preserved_result(existing: Optional[Task], config) -> Optional[UpsertResult]:
    if existing is None:
        return None
    if existing.status in TERMINAL:
        disposition = UpsertDisposition.EXISTING_TERMINAL
    elif is_escalated(existing.labels, config):
        disposition = UpsertDisposition.EXISTING_HELD
    else:
        return None
    detail = f"upsert: preserved {existing.id} ({disposition}); human review required"
    return UpsertResult(disposition, task=existing, readback=existing, detail=detail, lines=(detail,))


def _persist_failure(task, destination, existing, exc: Exception) -> UpsertResult:
    unknown = destination == EXTERNAL and existing is None
    disposition = UpsertDisposition.UNKNOWN if unknown else UpsertDisposition.FAILED
    line = f"upsert: could not persist {task.id}: {exc}"
    return UpsertResult(disposition, task=task, detail=str(exc), lines=(line,), code=1)


def _structured_success(config, target, destination, action, written, append: bool = True) -> UpsertResult:
    try:
        readback = _existing(target, written.id, written.external)
    except (ProviderError, ProviderUnavailable) as exc:
        line = f"upsert: {action} {written.id} ({destination}); authoritative readback failed: {exc}"
        return UpsertResult(UpsertDisposition(destination), task=written, detail=str(exc), lines=(line,), code=1)
    if readback is None:
        detail = "authoritative readback did not find the persisted task"
        line = f"upsert: {action} {written.id} ({destination}); {detail}"
        return UpsertResult(UpsertDisposition(destination), task=written, detail=detail, lines=(line,), code=1)
    authoritative = readback
    if destination == LOCAL_PENDING and written.external is not None:
        authoritative = readback.with_(external=written.external)
    preserved = _preserved_result(readback, config)
    disposition = preserved.disposition if preserved else UpsertDisposition(destination)
    try:
        index_outcome = _sync_index(config, authoritative, append=append)
    except Exception as exc:
        line = f"upsert: {action} {written.id} ({destination}); index sync failed: {exc}"
        return UpsertResult(disposition, task=written, readback=authoritative, detail=str(exc), lines=(line,), code=1)
    lines = [f"upsert: {action} {written.id} ({destination}); {index_outcome}"]
    if destination == LOCAL_PENDING:
        lines.append("upsert: external publication pending; the local record is canonical")
    return UpsertResult(disposition, task=written, readback=authoritative, lines=tuple(lines))
