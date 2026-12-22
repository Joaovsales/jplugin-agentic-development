"""`retire-index`: turn a declared-GitHub project's `tasks/todo.md` into issues and pending records.

Under a declared GitHub provider the issues are the index (`config.index_owner`),
so a `tasks/todo.md` left from before is a second index that nothing writes. This
one-shot removes it without losing any unresolved row (Iron Law 5): a row linked
to an issue is already in the tracker, a row with a local record keeps that
`tasks/details/<id>.md` file as its pending record, and a plain row gets a pending
record written for it first. Done and cancelled rows, lane blocks and headings
go with the file; `git show <sha>:tasks/todo.md` recovers them, and the sha is
printed. A dry run is the default and prints the same report.
"""

from __future__ import annotations

import os
import subprocess
from typing import List, Optional, Tuple

from .config import TRACKER_INDEX
from .index import ACTIVE_STATUSES, IndexRow, is_pending, is_tracker_linked, load_index, refuse_problems
from .model import Task, slugify_id
from .providers.base import ProviderError, ProviderUnavailable


def retire_index(registry, apply: bool) -> Tuple[str, int]:
    """Run the retirement; returns the report and the exit code (0, 1 unreachable, 2 precondition)."""
    config, provider = registry.config, registry.provider
    if registry.index_owner != TRACKER_INDEX:
        return ("retire-index: the project does not declare `provider = github`; "
                "its tasks/todo.md is still the index", 2)
    path = config.path(config.index_path)
    if not os.path.isfile(path):
        return ("retire-index: nothing to do — no " + config.index_path, 0)
    dirty = _git(config.root, "status", "--porcelain", "--", config.index_path)
    if dirty is None or dirty.strip():
        why = "is not in a git work tree" if dirty is None else "has uncommitted changes; commit them first"
        return (f"retire-index: {config.index_path} {why}", 2)

    rows = refuse_problems(load_index(path, config.index_path)).rows
    open_rows = [row for row in rows if row.task.status in ACTIVE_STATUSES]
    if any(is_tracker_linked(row.task) for row in open_rows):
        status = provider.discover()
        if not status.available:
            return (f"retire-index: {provider.name} is unreachable, so linked rows cannot be checked: "
                    f"{status.detail}", 1)

    from .providers.local import LocalMarkdownProvider

    local = LocalMarkdownProvider(config, provider.gate)
    verb = "" if apply else "would "
    lines: List[str] = []
    kept = written = dropped = 0
    try:
        for row in open_rows:
            line, outcome = _retire_open_row(row, provider, local, apply, verb)
            lines.append(line)
            kept += outcome == "kept"
            written += outcome == "written"
            dropped += outcome == "dropped"
        synced = _sync_history(rows, local, apply, verb, lines)
    except (ProviderError, ProviderUnavailable) as exc:
        return ("\n".join(lines + [f"retire-index: stopped before deleting {config.index_path}: {exc}"]), 1)

    sha = (_git(config.root, "rev-parse", "--short", "HEAD") or "").strip() or "HEAD"
    closed = len(rows) - len(open_rows)
    if apply:
        os.remove(path)
    lines.append(
        f"retire-index: {verb}delete {config.index_path} — {dropped} open rows already issues, "
        f"{kept} pending records kept, {written} written, {closed} done or cancelled rows dropped, "
        f"{synced} stale record statuses closed; recover any row with `git show {sha}:{config.index_path}`"
    )
    return "\n".join(lines), 0


def _retire_open_row(row: IndexRow, provider, local, apply: bool, verb: str) -> Tuple[str, str]:
    task = row.task
    if is_tracker_linked(task):
        issue = provider.get_task(task.external)
        label = task.external.display()
        if issue.status in ("done", "cancelled"):
            return f"drift: {task.id} row open, {label} closed — the issue owns status; row dropped", "dropped"
        return f"issue: {task.id} is open as {label}; row dropped", "dropped"
    reference = local.resolve_reference(task.id) if task.id else None
    if reference is not None:
        record = local.get_task(reference)
        if is_pending(record):
            return f"kept: {task.id} pending record {reference.url}", "kept"
        # The row is open and is about to go: its record must say so, or the work vanishes.
        if apply:
            local.update_task(record.with_(status=task.status))
        return (f"{verb}reopen: {task.id} record status {record.status} -> {task.status}, as its open row says; "
                f"pending record {reference.url}", "kept")
    task_id = task.id or slugify_id("task", task.title)
    record = Task(id=task_id, title=task.title, kind=task.kind, status=task.status, summary=task.summary,
                  depends_on=task.depends_on)
    if apply:
        local.create_task(record)
    return f"{verb}write: {task_id} pending record tasks/details/{task_id}.md for an open row", "written"


def _sync_history(rows: List[IndexRow], local, apply: bool, verb: str, lines: List[str]) -> int:
    """Close a record whose own status says open while its index row says done or cancelled.

    The row held the true status, and it is about to be deleted; left alone,
    the record would read as unpublished work forever (`is_pending`).
    """
    closed = 0
    for row in rows:
        if row.task.status in ACTIVE_STATUSES or not row.task.id:
            continue
        reference = local.resolve_reference(row.task.id)
        if reference is None:
            continue
        record = local.get_task(reference)
        if not is_pending(record):
            continue
        if apply:
            local.update_task(record.with_(status=row.task.status))
        lines.append(f"{verb}close: {row.task.id} record status {record.status} -> {row.task.status}, as its row says")
        closed += 1
    return closed


def _git(root: str, *args: str) -> Optional[str]:
    try:
        result = subprocess.run(["git", "-C", root, *args], capture_output=True, text=True, encoding="utf-8")
    except OSError:
        return None
    return result.stdout if result.returncode == 0 else None
