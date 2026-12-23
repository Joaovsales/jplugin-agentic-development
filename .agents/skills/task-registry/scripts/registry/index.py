"""The local task index — `tasks/todo.md` and `tasks/plans/*.md` as a map, not a database.

The index is one view over two places: `tasks/todo.md` holds the rows that
belong to no plan, and each plan file under `tasks/plans/` holds its own
feature row and the rows a session added while that plan was active
(specs/per-session-task-files.md, Decision 6). :func:`load_task_index` reads
them together; an edit lands in the file that holds the row.

A row carries six things and nothing else: status box, title, stable ID, provider
link, one-line summary, optional dependency marker. Acceptance criteria, issue
bodies, and discussion live in the external task or the linked spec. That bound is
the whole reason the index stays loadable at the top of every session.

Backwards compatibility is load-bearing: a plain `[ ] do the thing` row from before
this capability existed must parse, be reported, and never be silently rewritten.
"""

from __future__ import annotations

import glob
import os
import re
import sys
import unicodedata
from dataclasses import dataclass
from typing import Callable, List, Optional, Sequence, Tuple

from .model import DEFAULT_KIND, ExternalRef, Task, TaskModelError
from .providers import provider_for_url, reference_label

#: Status box characters. `[ ]` and `[x]` are the pre-existing convention; the
#: rest extend it without breaking a reader that only knows those two.
BOX_TO_STATUS = {
    " ": "open",
    "": "open",
    "~": "in_progress",
    ">": "in_progress",
    "!": "blocked",
    "x": "done",
    "X": "done",
    "-": "cancelled",
}
STATUS_TO_BOX = {
    "open": " ",
    "in_progress": "~",
    "blocked": "!",
    "done": "x",
    "cancelled": "-",
}

ROW_RE = re.compile(r"^(?P<indent>[ \t]*)(?P<bullet>[-*]\s+)?\[(?P<box>.?)\](?P<rest>.*)$")
TASK_ID_RE = re.compile(r"<!--\s*task-id:\s*(?P<id>[^\s>]+?)\s*-->")
TASK_KIND_RE = re.compile(r"<!--\s*task-kind:\s*(?P<kind>[^\s>]+?)\s*-->")
COMMENT_MARKER_RE = re.compile(r"<!--|-->")
LINK_RE = re.compile(
    r"\((?P<label>\[[^\]]+\])\((?P<url>[^)\s]+)\)\)"  # the ([#42](url)) shape we render
    r"|\[(?P<bare>[^\]]+)\]\((?P<bare_url>[^)\s]+)\)"  # a bare [#42](url) a human typed
)
DEPS_KEY = r"[(\[]\s*(?:blocked-by|depends-on|deps)\s*"
DEPS_RE = re.compile(DEPS_KEY + r":\s*(?P<ids>[^)\]]+)[)\]]", re.IGNORECASE)
SUMMARY_SPLIT = re.compile(r"\s+[—–]\s+")
LEGACY_TDD_RE = re.compile(
    r"^TDD:\s*`(?P<title>[^`]+)`\s*->\s*(?P<summary>.+)$", re.IGNORECASE
)
ARROW_SPLIT = re.compile(r"(?<!-)->")
TRAILING_CONJUNCTION = re.compile(r"(?:^|\s+)(?:and|or|then)$", re.IGNORECASE)
MAX_LOGICAL_ROW_CHARS = 60_000
#: The row's title is a pointer, not the record: the provider keeps the full one.
MAX_ROW_TITLE_CHARS = 1_000
#: A reference id ends up as a positional argument to `gh`, and as a path segment
#: in any tracker URL built from it. Anything outside this set is a malformed row,
#: reported like any other (AC-19) rather than forwarded to a subprocess or an
#: HTTP client.
REF_ID_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._/-]*$")


@dataclass(frozen=True)
class PublishError:
    """Why a parsed row cannot be published, and whether it may be skipped."""

    message: str
    skippable: bool = False  # skipped when the row has no stable ID


#: The one defect that skips its row instead of refusing the index: a prose arrow
#: in a legacy row is a wording slip, and with no stable ID the skipped row cannot
#: turn an update into a duplicate append.
AMBIGUOUS_ARROWS = PublishError(
    "cannot publish legacy row: multiple '->' delimiters are ambiguous", skippable=True
)


@dataclass(frozen=True)
class Problem:
    """A row that could not be read. Reported, never dropped."""

    path: str
    line: int
    message: str
    raw: str = ""
    skipped: bool = False  # reported, but does not refuse the index

    def render(self) -> str:
        return f"{self.path}:{self.line} — {self.message}"


@dataclass(frozen=True)
class IndexRow:
    task: Task
    line: int  # 1-based, matching what an editor and a Problem report
    end_line: int  # inclusive physical span owned by this logical row
    raw: str
    legacy: bool  # no stable ID present in the source row
    indent: str = ""  # leading whitespace, so a rewrite preserves nesting


@dataclass(frozen=True)
class IndexRefresh:
    original: Optional[str]
    replacement: str


class TaskIndex:
    """Parsed view of one index file, able to rewrite only the rows it owns."""

    def __init__(self, path: str, text: str, relative_path: Optional[str] = None) -> None:
        self.path = path
        self.relative_path = relative_path or path
        self._lines = text.splitlines()
        self._trailing_newline = text.endswith("\n") if text else True
        self._replacements: dict[int, str] = {}
        self.rows: List[IndexRow] = []
        self.problems: List[Problem] = []
        self._parse()

    # ---------------------------------------------------------------- parsing

    def _parse(self) -> None:
        for number, line in enumerate(self._lines, start=1):
            match = ROW_RE.match(line)
            if not match:
                continue
            detail, end_line = _continuation_lines(
                self._lines, number - 1, len(match.group("indent") or "")
            )
            try:
                row = self._parse_row(match, number, end_line, line, detail)
            except TaskModelError as exc:
                self.problems.append(Problem(self.relative_path, number, str(exc), line))
                continue
            if row is not None:
                self.rows.append(row)

    def _parse_row(
        self,
        match: "re.Match[str]",
        number: int,
        end_line: int,
        line: str,
        detail: Sequence[str],
    ) -> Optional[IndexRow]:
        box = match.group("box")
        if box not in BOX_TO_STATUS:
            self.problems.append(
                Problem(
                    self.relative_path,
                    number,
                    f"unknown status box '[{box}]' (expected one of: "
                    f"{', '.join(repr(k) for k in STATUS_TO_BOX.values())})",
                    line,
                )
            )
            return None

        rest = match.group("rest")
        if _has_unbalanced_comment((rest, *detail)):
            self.problems.append(
                Problem(
                    self.relative_path,
                    number,
                    "unbalanced HTML comment in logical task row",
                    line,
                )
            )
            return None
        if len(rest) + sum(len(item) + 1 for item in detail) > MAX_LOGICAL_ROW_CHARS:
            self.problems.append(
                Problem(
                    self.relative_path,
                    number,
                    f"logical task row exceeds the {MAX_LOGICAL_ROW_CHARS}-character publish limit",
                    line,
                )
            )
            return None
        task_id, rest = _extract_id(rest)
        task_kind, rest = _extract_kind(rest)
        depends_on, rest = _extract_dependencies(rest)
        external, rest = _extract_link(rest)
        title, summary, publish_error = _split_title_summary(rest)
        summary = " ".join(part for part in (summary, *detail) if part)

        if publish_error:
            skipped = publish_error.skippable and not task_id
            self.problems.append(
                Problem(self.relative_path, number, publish_error.message, line, skipped)
            )
            return None

        if not title:
            self.problems.append(
                Problem(self.relative_path, number, "row has a status box but no title", line)
            )
            return None

        task = Task(
            id=task_id or "",
            title=title,
            kind=task_kind or "task",
            status=BOX_TO_STATUS[box],
            depends_on=depends_on,
            external=external,
            summary=summary,
            source_path=f"{self.relative_path}:{number}",
        )
        return IndexRow(
            task=task,
            line=number,
            end_line=end_line,
            raw=line,
            legacy=not task_id,
            indent=match.group("indent") or "",
        )

    # ---------------------------------------------------------------- writing

    def replace_row(self, line: int, new_text: str) -> None:
        self._replacements[line] = new_text

    def _row_source(self, row: IndexRow) -> str:
        return "\n".join(self._lines[row.line - 1 : row.end_line])

    def plan_refresh(self, row: Optional[IndexRow], task: Task, *, keep_summary: bool) -> IndexRefresh:
        """Return the unchanged row or the validated projection for an update."""
        old = row.task if row else None
        original = self._row_source(row) if row else None
        retained = keep_summary and old is not None
        indent = row.indent if row else ""
        # A summary already in the file is written back as it stands, its
        # continuation lines included; a new one is rendered like any row text.
        kept = old is not None and (retained or _one_line(task.summary) == old.summary)
        continuation = ""
        try:
            if kept:
                detail, _ = _continuation_lines(self._lines, row.line - 1, len(row.indent))
                inline = old.summary
                if detail:
                    inline = inline[: -len(" ".join(detail))].rstrip()
                    continuation = "\n" + "\n".join(self._lines[row.line : row.end_line])
                replacement, written = _render(
                    task.with_(summary=inline), indent, summary_last=True, verbatim_summary=True
                )
                expected_summary = old.summary
            else:
                replacement, written = _render(task, indent, summary_last=True)
                expected_summary = written.summary
        except TaskModelError as exc:
            raise self._refresh_refused(row, task, str(exc), retained) from exc
        title = written.title
        if original is not None and (
            old.status == task.status
            and old.kind in (DEFAULT_KIND, task.kind)
            and old.summary == expected_summary
            and old.title in (task.title, title)
            and old.external == task.external
            and old.depends_on == task.depends_on
        ):
            return IndexRefresh(original, original)

        replacement += continuation

        candidate = TaskIndex(self.path, replacement, self.relative_path)
        parsed = candidate.by_id(task.id)
        if not candidate.problems and len(candidate.rows) == 1 and parsed is not None:
            actual = parsed.task
            if (actual.title, actual.kind, actual.status, actual.external, actual.depends_on, actual.summary) == (
                title, DEFAULT_KIND, task.status, task.external, task.depends_on, expected_summary
            ):
                return IndexRefresh(original, replacement)

        reason = candidate.problems[0].message if candidate.problems else "projected fields do not round-trip"
        raise self._refresh_refused(row, task, reason, retained)

    def _refresh_refused(
        self, row: Optional[IndexRow], task: Task, reason: str, retained: bool
    ) -> "IndexUnreadable":
        retry = "adjust --summary or the changed fields"
        if retained:
            retry = "supply a shorter --summary or adjust the changed fields"
        where = f"{self.relative_path}:{row.line}" if row else self.relative_path
        return IndexUnreadable(
            f"{where}: cannot refresh {task.id}: {reason}; {retry} before retrying"
        )

    def apply_refresh(self, task_id: str, plan: IndexRefresh) -> str:
        row = self.by_id(task_id)
        if (self._row_source(row) if row else None) != plan.original:
            raise IndexUnreadable(
                f"{self.relative_path}: provider write for {task_id} succeeded, but its index row "
                "changed during the write; inspect the row before retrying"
            )
        if row is None:
            self._lines.append(plan.replacement)
            self.save()
            return "row added"
        if plan.original != plan.replacement:
            self.replace_row(row.line, plan.replacement)
            self.save()
        return "row refreshed"

    def append_row(self, task: Task) -> None:
        self._lines.append(render_row(task))

    def render(self) -> str:
        row_ends = {row.line: row.end_line for row in self.rows}
        rendered = []
        line = 1
        while line <= len(self._lines):
            rendered.append(self._replacements.get(line, self._lines[line - 1]))
            line = row_ends.get(line, line) + 1 if line in self._replacements else line + 1
        text = "\n".join(rendered)
        return text + "\n" if self._trailing_newline and text else text

    def save(self) -> None:
        write_text(self.path, self.render())

    def by_id(self, task_id: str) -> Optional[IndexRow]:
        for row in self.rows:
            if row.task.id and row.task.id == task_id:
                return row
        return None


def _extract_id(rest: str) -> Tuple[Optional[str], str]:
    match = TASK_ID_RE.search(rest)
    if not match:
        return None, rest
    return match.group("id"), (rest[: match.start()] + rest[match.end() :])


def _extract_kind(rest: str) -> Tuple[Optional[str], str]:
    match = TASK_KIND_RE.search(rest)
    if not match:
        return None, rest
    return match.group("kind"), (rest[: match.start()] + rest[match.end() :])


def _extract_dependencies(rest: str) -> Tuple[Tuple[str, ...], str]:
    match = DEPS_RE.search(rest)
    if not match:
        return (), rest
    ids = tuple(part.strip() for part in match.group("ids").split(",") if part.strip())
    return ids, (rest[: match.start()] + rest[match.end() :])


def _extract_link(rest: str) -> Tuple[Optional[ExternalRef], str]:
    match = LINK_RE.search(rest)
    if not match:
        return None, rest
    label = match.group("label") or match.group("bare") or ""
    url = match.group("url") or match.group("bare_url") or ""
    ref_id = label.strip("[]").lstrip("#").strip()
    if not REF_ID_RE.match(ref_id):
        raise TaskModelError(
            f"reference id {ref_id!r} contains characters this registry will not "
            "pass to a tracker (allowed: letters, digits, '.', '_', '/', '-')"
        )
    ref = ExternalRef(provider=provider_for_url(url), id=ref_id, url=url)
    return ref, (rest[: match.start()] + rest[match.end() :])


def _continuation_lines(
    lines: Sequence[str], row_index: int, indent: int
) -> Tuple[List[str], int]:
    detail = []
    end_line = row_index + 1
    for candidate_index in range(row_index + 1, len(lines)):
        line = lines[candidate_index]
        leading = len(line) - len(line.lstrip(" \t"))
        if not line.strip():
            continue
        if ROW_RE.match(line) or leading <= indent:
            break
        detail.append(line.strip())
        end_line = candidate_index + 1
    return detail, end_line


def _has_unbalanced_comment(parts: Sequence[str]) -> bool:
    opened = False
    for marker in COMMENT_MARKER_RE.findall("\n".join(parts)):
        if marker == "<!--":
            if opened:
                return True
            opened = True
        elif not opened:
            return True
        else:
            opened = False
    return opened


def _split_title_summary(rest: str) -> Tuple[str, str, Optional[PublishError]]:
    cleaned = re.sub(r"\s{2,}", " ", rest).strip()
    arrows = list(ARROW_SPLIT.finditer(cleaned))
    tdd = LEGACY_TDD_RE.match(cleaned)
    if tdd and len(arrows) == 1:
        title = tdd.group("title").strip()
        summary = tdd.group("summary").strip()
        return title, summary, _legacy_publish_error(cleaned, title, summary)
    canonical = _canonical_summary(cleaned, arrows)
    if canonical is not None:
        return canonical[0], canonical[1], None
    if len(arrows) > 1:
        return cleaned, "", AMBIGUOUS_ARROWS
    if arrows:
        return _split_legacy_arrow(cleaned, arrows[0])
    return cleaned, "", None


def _canonical_summary(
    cleaned: str, arrows: Sequence["re.Match[str]"]
) -> Optional[Tuple[str, str]]:
    separator = SUMMARY_SPLIT.search(cleaned)
    if separator is None or (arrows and arrows[0].start() < separator.start()):
        return None
    return cleaned[: separator.start()].strip(), cleaned[separator.end() :].strip()


def _split_legacy_arrow(
    cleaned: str, arrow: "re.Match[str]"
) -> Tuple[str, str, Optional[PublishError]]:
    title = TRAILING_CONJUNCTION.sub("", cleaned[: arrow.start()].strip()).strip()
    summary = cleaned[arrow.end() :].strip()
    return title or cleaned, summary, _legacy_publish_error(cleaned, title, summary)


def _legacy_publish_error(cleaned: str, title: str, summary: str) -> Optional[PublishError]:
    if cleaned.lower().startswith("tdd:") and (not title or not summary or "``" in title):
        return PublishError(
            "cannot publish legacy TDD row: expected a quoted test name and detail after '->'"
        )
    if not title or not summary:
        return PublishError(
            "cannot publish legacy row: expected a clean title and detail around '->'"
        )
    return None


def render_row(task: Task, indent: str = "", include_kind: bool = False) -> str:
    """Render a compact row, with any supplied summary before the link.

    The row always reads back, through this module's own reader, as exactly
    the title, summary, id, kind, status, link and dependencies it was written
    with; see :func:`_render`.
    """
    return _render(task, indent, include_kind)[0]


def _render(
    task: Task,
    indent: str = "",
    include_kind: bool = False,
    *,
    summary_last: bool = False,
    verbatim_summary: bool = False,
) -> Tuple[str, Task]:
    """The row for `task`, and the task as the reader reads that row back.

    The reader is the one home of row syntax. Rather than keep a second list of
    the tokens it parses, the writer asks it: a title or summary that quotes row
    syntax -- a comment marker, a link, a dependency list, a delimiter, or
    whatever the reader learns to parse next -- reads back wrong, and then each
    punctuation character is swapped for its full-width twin, and swapped back
    wherever the row still reads back right, so only the characters that form
    syntax stay changed. The provider keeps the original text.

    `summary_last` puts the summary after the link and dependencies, the layout
    a refreshed row keeps; `verbatim_summary` writes a summary read from the
    index back unchanged, so only the title may be neutralised.
    """
    fields = {"title": _one_line(task.title, MAX_ROW_TITLE_CHARS)}
    if not verbatim_summary:
        fields["summary"] = _one_line(task.summary)

    def attempt(neutral: frozenset) -> Tuple[str, Task, bool]:
        written = task.with_(**{
            name: "".join(_neutral(c) if (name, c) in neutral else c for c in text)
            for name, text in fields.items()
        })
        row = _join_row(written, indent, include_kind, summary_last)
        return row, written, _reads_back(row, written, include_kind)

    row, written, ok = attempt(frozenset())
    if ok:
        return row, written
    candidates = [
        (name, c) for name, text in fields.items() for c in dict.fromkeys(text) if _neutral(c) != c
    ]
    neutral = frozenset(candidates)
    row, written, ok = attempt(neutral)
    if not ok:
        problems = TaskIndex("row", row).problems
        raise TaskModelError(problems[0].message if problems else "projected fields do not round-trip")
    for candidate in candidates:
        trial = attempt(neutral - {candidate})
        if trial[2]:
            neutral = neutral - {candidate}
            row, written = trial[0], trial[1]
    return row, written


def _join_row(task: Task, indent: str, include_kind: bool, summary_last: bool = False) -> str:
    box = STATUS_TO_BOX.get(task.status, " ")
    parts = [f"{indent}- [{box}] {task.title}"]
    if task.id:
        parts.append(f"<!-- task-id: {task.id} -->")
    if include_kind:
        parts.append(f"<!-- task-kind: {task.kind} -->")
    if task.summary and not summary_last:
        parts.append(f"— {task.summary}")
    if task.external is not None:
        label = reference_label(task.external)
        parts.append(f"([{label}]({task.external.url}))" if task.external.url else f"({label})")
    if task.depends_on:
        parts.append(f"(blocked-by: {', '.join(task.depends_on)})")
    if task.summary and summary_last:
        parts.append(f"— {task.summary}")
    return " ".join(parts)


def _reads_back(row: str, written: Task, include_kind: bool) -> bool:
    index = TaskIndex("row", row)
    if index.problems or len(index.rows) != 1:
        return False
    read = index.rows[0].task
    kind = written.kind if include_kind else DEFAULT_KIND
    status = BOX_TO_STATUS[STATUS_TO_BOX.get(written.status, " ")]
    # The reader names the provider from the link's URL, which no title or summary changes.
    return (read.id, read.title, read.summary, read.kind, read.status, _ref(read), read.depends_on) == (
        written.id, written.title, written.summary, kind, status, _ref(written), written.depends_on
    )


def _ref(task: Task) -> Optional[Tuple[str, str]]:
    return (task.external.id, task.external.url) if task.external else None


def _neutral(char: str) -> str:
    """The full-width twin of an ASCII punctuation mark or a dash, which no row syntax uses."""
    if "!" <= char <= "~" and not char.isalnum():
        return chr(ord(char) + 0xFEE0)
    if unicodedata.category(char) == "Pd":
        return "\uff0d"
    return char


def _one_line(text: str, limit: int = 120) -> str:
    collapsed = re.sub(r"\s+", " ", text).strip()
    return collapsed if len(collapsed) <= limit else collapsed[: limit - 1].rstrip() + "…"


def load_index(path: str, relative_path: Optional[str] = None) -> TaskIndex:
    if not os.path.isfile(path):
        return TaskIndex(path, "", relative_path)
    with open(path, "r", encoding="utf-8-sig") as handle:
        return TaskIndex(path, handle.read(), relative_path)


class IndexUnreadable(ValueError):
    """The index carries rows that could not be parsed, so it cannot be acted on."""


#: Where `/slice` writes plan files, wherever the configured index lives: slice.py,
#: spec-reconcile.py, the hooks and session-viz all read this one directory.
PLANS_DIR = os.path.join("tasks", "plans")


class TaskIndexSet:
    """The index as one view over `tasks/todo.md` and every plan file.

    Callers ask for a row by id and for the file that owns it; none of them
    learns how many files there are. New rows go to :attr:`target`: the plan
    file the caller named, else `tasks/todo.md`.
    """

    def __init__(self, files: Sequence[TaskIndex], target: TaskIndex) -> None:
        self.files = list(files)
        self.target = target
        self.rows: List[IndexRow] = [row for index in self.files for row in index.rows]
        self.problems: List[Problem] = [problem for index in self.files for problem in index.problems]
        self._owners = {}
        for index in self.files:
            for row in index.rows:
                if not row.task.id:
                    continue
                first = self._owners.get(row.task.id)
                if first is None:
                    self._owners[row.task.id] = index
                elif first is not index:
                    self.problems.append(Problem(
                        index.relative_path, row.line,
                        f"task id {row.task.id} is also in {first.relative_path}; keep one row", row.raw,
                    ))

    def owner(self, task_id: str) -> Optional[TaskIndex]:
        """The file holding `task_id`'s row, or None when no file does."""
        return self._owners.get(task_id)

    def by_id(self, task_id: str) -> Optional[IndexRow]:
        owner = self.owner(task_id)
        return owner.by_id(task_id) if owner else None

    def writer_for(self, task_id: str) -> TaskIndex:
        """The file an update of `task_id` edits: its owner, else the target a new row goes to."""
        return self.owner(task_id) or self.target


def load_task_index(
    path_of: Callable[[str], str], index_relative: str, plan: Optional[str] = None
) -> TaskIndexSet:
    """The configured index (`tasks/todo.md`) and every `tasks/plans/*.md`, as one permissive index.

    `path_of` turns a repository-relative path into the one to open (the
    configuration's confined join). `plan` names the plan file new rows go to;
    it must be one of the plan files, or the row it receives would be read
    back from nowhere.
    """
    directory = PLANS_DIR
    names = sorted(os.path.basename(p) for p in glob.glob(os.path.join(path_of(directory), "*.md")))
    primary = load_index(path_of(index_relative), index_relative)
    plans = [load_index(path_of(os.path.join(directory, name)), os.path.join(directory, name)) for name in names]
    target = primary
    if plan is not None:
        wanted = os.path.normpath(plan)
        target = next((index for index in plans if os.path.normpath(index.relative_path) == wanted), None)
        if target is None:
            raise IndexUnreadable(
                f"--plan {plan}: not a plan file; name one of {directory}/*.md that exists"
            )
    return TaskIndexSet([primary, *plans], target)


#: A details-file status that still asks for work.
ACTIVE_STATUSES = ("open", "in_progress", "blocked")
ISSUE_LINE_RE = re.compile(r"^>\s*Issue:\s*(?P<ref>\S+)")
SLICE_HEADING_RE = re.compile(r"^###\s*Slice\s+\d+/\d+")
PLAN_HEADING_RE = re.compile(r"^##\s+Plan:")
SPEC_LINE_RE = re.compile(r"^>\s*Spec:\s*(?P<path>\S+)")


def is_tracker_linked(task: Task) -> bool:
    """Whether `task` names an issue in a tracker, not a local `tasks/details/` record."""
    return task.external is not None and task.external.provider != "local"


def is_pending(task: Task, row: Optional[IndexRow] = None) -> bool:
    """Whether a `tasks/details/<id>.md` record is unpublished work, not history.

    The one predicate `upsert`, `retire-index` and `doctor` count with. A record is
    history when it or its index row (`row`, the one holding its id, if any) is
    done or cancelled, or when the row links it to a tracker issue: its status
    then lives in that issue.
    """
    if task.status not in ACTIVE_STATUSES:
        return False
    if row is None:
        return True
    return row.task.status in ACTIVE_STATUSES and not is_tracker_linked(row.task)


def feature_issue_ref(plan_text: str, spec_path: Optional[str] = None) -> Optional[Tuple[str, Optional[str]]]:
    """The feature link of a plan block: `(ref, task_id)`, or None when it has none.

    The link is the block's `> Issue: <ref>` line (task_id None) or its feature
    row, the row above the first `### Slice` heading (its link and task id). The
    block is the one whose `> Spec:` names `spec_path`, else the file's first.
    The plan grammar's owner is `/slice` (`slice.py`); this reads the one fact
    an upsert needs from it.
    """
    blocks: List[List[str]] = []
    for line in plan_text.splitlines():
        if PLAN_HEADING_RE.match(line):
            blocks.append([])
        elif blocks:
            blocks[-1].append(line)
    if spec_path:
        named = [b for b in blocks if any((m := SPEC_LINE_RE.match(l)) and m.group("path") == spec_path for l in b)]
        blocks = named or blocks
    if not blocks:
        return None
    head: List[str] = []
    for line in blocks[0]:
        if SLICE_HEADING_RE.match(line):
            break
        head.append(line)
    for line in head:
        match = ISSUE_LINE_RE.match(line)
        if match:
            return match.group("ref"), None
    rows = TaskIndex("plan", "\n".join(head)).rows
    for row in rows:
        if is_tracker_linked(row.task):
            return (row.task.external.url or row.task.external.id), row.task.id
    return None


def refuse_problems(index, report_skipped: bool = False):
    """`index` (a :class:`TaskIndex` or :class:`TaskIndexSet`) a caller intends to *act* on, refusing a half-parsed one.

    :func:`load_task_index` stays permissive because inspecting a malformed index is
    how a reader learns what to fix -- `show` reads through it and reports the
    unparsed rows under `degraded:` rather than denying every task over one bad
    row. Anything that *acts* must refuse instead: a row that failed to parse is
    absent from `by_id`, so proceeding turns an update into an append and mints a
    second row carrying the same id -- silently, and only on the second run.

    Callers that write must load through here *before* touching a provider, not
    at the point they happen to need the index. `upsert` reaches a tracker before
    either of its own index reads, so a strict load left at those reads would
    refuse only after the issue already existed upstream, with nothing pointing at
    it (specs/task-registry.md AC-19).

    A :data:`AMBIGUOUS_ARROWS` legacy row is the exception: it is left out of
    `rows` so the rest still publish, and named on stderr when `report_skipped`
    is set -- by the one load per command, so a row is named once.
    """
    refused = [problem for problem in index.problems if not problem.skipped]
    if refused:
        raise IndexUnreadable(
            "refusing to act on a malformed index — fix these rows first:\n"
            + "\n".join(f"  {problem.render()}" for problem in refused)
        )
    skipped = [problem for problem in index.problems if problem.skipped]
    if report_skipped and skipped:
        print(
            "task-registry: skipping rows that cannot be published — fix them to include them:\n"
            + "\n".join(f"  {problem.render()}" for problem in skipped),
            file=sys.stderr,
        )
    return index


def write_text(path: str, text: str) -> None:
    """Write UTF-8, creating parents. Explicit encoding at every IO boundary."""
    parent = os.path.dirname(os.path.abspath(path))
    if parent:
        os.makedirs(parent, exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


def read_text(path: str) -> str:
    with open(path, "r", encoding="utf-8-sig") as handle:
        return handle.read()
