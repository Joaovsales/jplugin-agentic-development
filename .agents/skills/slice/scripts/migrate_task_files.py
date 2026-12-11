#!/usr/bin/env python3
"""Move plan blocks and session summaries out of `tasks/todo.md` into their own files.

specs/per-session-task-files.md, § Outputs. Every PR used to append its
`## Plan:` block and its `## Session Summary` to the end of `tasks/todo.md`, so
open PRs conflicted on that one file. After this script `tasks/todo.md` holds
only the rows that belong to no plan; each plan lives in
`tasks/plans/<feature>.md` and each new session summary in
`tasks/sessions/<date>-<branch-slug>-<start sha>.md`.

Usage:
    python3 .agents/skills/slice/scripts/migrate_task_files.py [--repo DIR]
    python3 .agents/skills/slice/scripts/migrate_task_files.py --from <old todo.md> [--repo DIR]

The default run migrates `tasks/todo.md` in place:

- It refuses while `tasks/todo.md` has uncommitted changes, so `HEAD` holds the
  exact text it migrates.
- Every open row of a section it deletes is lifted into the index part of
  `tasks/todo.md` (the file's title and the rows above its first section), in
  order, before any section is deleted.
- Every plan block, open or closed, moves to its own plan file (Decisions 3
  and 7). Session summaries and the emptied `## Tidy:` and `## Deferred`
  sections are deleted.
- The first line of `tasks/todo.md` becomes `<!-- task files migrated from <sha> -->`,
  the pre-migration `HEAD`, and the same sha is printed, so
  `git show <sha>:tasks/todo.md` finds the deleted history whoever commits it.
- A second run finds nothing to move and changes nothing.

`--from <file>` is for a branch cut before the migration that merges after it:
while the merge is in progress, take master's `tasks/todo.md`, then run this
with the branch's own old file. Only what the branch changed since its fork
point moves: its plan blocks (new or changed) into plan files, its session
summaries into session files, and the open rows whose task id master does not
hold into the index part. A plan master also changed is refused, not overwritten.

A section ends at the next heading that starts one: any `# ` heading, or a `## `
heading for a plan, session summary, tidy record, deferral list, lane or fix. Any
other `## ` heading (`## Task 1 — …`) belongs to the section above it, and so do
`### ` headings. An H1 `# Plan:` block is a plan block too; its file gets the
`## Plan:` heading the grammar asks for.
"""

from __future__ import annotations

import argparse
import os
import re
import sys
from dataclasses import dataclass
from typing import Dict, List, Optional, Sequence, Tuple

_TASK_REGISTRY_SCRIPTS = os.path.normpath(
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "task-registry", "scripts")
)
if _TASK_REGISTRY_SCRIPTS not in sys.path:
    sys.path.insert(0, _TASK_REGISTRY_SCRIPTS)

from registry.index import PLANS_DIR as PLANS, TaskIndex, read_text, write_text  # noqa: E402  (path must be set up first)
from registry.model import slugify_id  # noqa: E402
from slice import SliceError, git_lines  # noqa: E402  (this directory is on sys.path when run as a script)

TODO = "tasks/todo.md"  # posix: it is also a `git show <rev>:<path>` path, which takes no backslash
SESSIONS = os.path.join("tasks", "sessions")
MARKER_RE = re.compile(r"^<!-- task files migrated from (?P<sha>[0-9a-f]{7,40}) -->$")
#: The headings that start a section; any other `## ` heading stays inside the section above it.
SECTION_RE = re.compile(
    r"^(?:#\s|##\s+(?:Plan:|Session Summary|Tidy:|Deferred|Lane:|Fix:))"
)
PLAN_RE = re.compile(r"^#{1,2}\s+Plan:\s*(?P<name>.+?)\s*$")
SUMMARY_RE = re.compile(r"^##\s+Session Summary\b")
SUMMARY_DATE_RE = re.compile(r"(?P<date>\d{4}-\d{2}-\d{2})")
SUMMARY_START_RE = re.compile(r"\[(?P<start>[0-9a-fA-F]{4,40})\.\.")
DROPPED_RE = re.compile(r"^##\s+(?:Tidy:|Deferred)")
SPEC_RE = re.compile(r"^>\s*Spec:\s*(?:\S*/)?(?P<feature>[^/\s]+?)\.md\s*$")
FENCE_RE = re.compile(r"^\s*(```|~~~)")


class MigrationError(RuntimeError):
    """The migration cannot run as asked; nothing was written."""


@dataclass(frozen=True)
class Section:
    kind: str  # "preamble", "plan", "summary", "dropped" or "kept"
    lines: Tuple[str, ...]

    @property
    def text(self) -> str:
        return "\n".join(self.lines).rstrip("\n") + "\n"


# ------------------------------------------------------------------- parsing


def split_sections(text: str) -> List[Section]:
    """`text` cut at every section heading outside a fence, each piece classified.

    The file's own title, an H1 before anything else but the marker, stays in the preamble.
    """
    sections: List[Section] = []
    current: List[str] = []
    kind = "preamble"
    fence: Optional[str] = None
    for line in text.splitlines():
        match = FENCE_RE.match(line)
        title = kind == "preamble" and line.startswith("# ") and not PLAN_RE.match(line) and not any(
            prior.strip() and not MARKER_RE.match(prior) for prior in current
        )
        if fence is None and not match and not title and SECTION_RE.match(line):
            sections.append(Section(kind, tuple(current)))
            current, kind = [], _kind_of(line)
        elif match:
            fence = None if fence == match.group(1) else (fence or match.group(1))
        current.append(line)
    sections.append(Section(kind, tuple(current)))
    return sections


def _kind_of(heading: str) -> str:
    if PLAN_RE.match(heading):
        return "plan"
    if SUMMARY_RE.match(heading):
        return "summary"
    if DROPPED_RE.match(heading):
        return "dropped"
    return "kept"


def _rows(section: Section, open_only: bool = True) -> List[Tuple[str, str]]:
    """`(task id, row text with its continuation lines)` for the rows of `section`, in order."""
    index = TaskIndex("section", "\n".join(section.lines))
    return [
        (row.task.id, "\n".join(section.lines[row.line - 1 : row.end_line]))
        for row in index.rows
        if not open_only or row.task.status not in ("done", "cancelled")
    ]


def open_rows(section: Section) -> List[str]:
    """The open rows of `section`, each with its continuation lines, in order."""
    return [text for _, text in _rows(section)]


def plan_text(section: Section) -> str:
    """The plan file's content: the block, its heading normalized to `## Plan:`."""
    lines = list(section.lines)
    lines[0] = f"## Plan: {PLAN_RE.match(lines[0]).group('name')}"
    return "\n".join(lines).rstrip("\n") + "\n"


def plan_slug(section: Section, sha: str) -> str:
    """`<feature>` from the `> Spec:` line, else the title slug plus the 7-character sha."""
    for line in section.lines:
        match = SPEC_RE.match(line)
        if match:
            return match.group("feature")
    return f"{slugify_id(PLAN_RE.match(section.lines[0]).group('name')) or 'plan'}-{sha[:7]}"


def plan_names(plans: Sequence[Section], sha: str) -> List[str]:
    """One file name per plan block, in order; a slug already taken gets `-2`, `-3`, …"""
    seen: Dict[str, int] = {}
    names = []
    for section in plans:
        slug = plan_slug(section, sha)
        seen[slug] = seen.get(slug, 0) + 1
        names.append(f"{slug}.md" if seen[slug] == 1 else f"{slug}-{seen[slug]}.md")
    return names


# ----------------------------------------------------------------------- git


def _git(repo: str, *args: str) -> str:
    return "\n".join(git_lines(repo, *args))


def branch_slug(repo: str) -> str:
    branch = _git(repo, "branch", "--show-current").strip()
    # The rule /wrap-up-session § *Task register* writes as a shell line: every run outside [a-z0-9] becomes `-`.
    return re.sub(r"[^a-z0-9]+", "-", branch.lower()) or "detached"


# ------------------------------------------------------------------ migrating


def _with_marker(sha: str, preamble: Sequence[str], lifted: Sequence[str]) -> List[str]:
    body = [line for line in preamble if not MARKER_RE.match(line)]
    while body and not body[-1].strip():
        body.pop()
    if lifted:
        body = body + ([""] if body else []) + list(lifted)
    return [f"<!-- task files migrated from {sha} -->", *([""] if body and body[0].strip() else []), *body]


def migrate(repo: str) -> Optional[str]:
    """Migrate `tasks/todo.md` in place; the pre-migration sha, or None when there was nothing to move."""
    todo = os.path.join(repo, TODO)
    if not os.path.isfile(todo):
        raise MigrationError(f"no {TODO} in {repo}")
    sections = split_sections(read_text(todo))
    if not any(section.kind in ("plan", "summary", "dropped") for section in sections):
        return None
    if _git(repo, "status", "--porcelain", "--", TODO).strip():
        raise MigrationError(f"{TODO} has uncommitted changes; commit them first, so HEAD holds the text migrated")
    sha = _git(repo, "rev-parse", "HEAD").strip()

    plans = [section for section in sections if section.kind == "plan"]
    names = plan_names(plans, sha)
    taken = [name for name in names if os.path.exists(os.path.join(repo, PLANS, name))]
    if taken:
        raise MigrationError(f"plan files already exist: {', '.join(taken)}; nothing was written")

    lifted = [row for section in sections if section.kind in ("summary", "dropped") for row in open_rows(section)]
    preamble = sections[0].lines
    kept = [section.text.rstrip("\n") for section in sections[1:] if section.kind == "kept"]
    out = _with_marker(sha, preamble, lifted)
    text = "\n".join(out).rstrip("\n") + "\n" + "".join(f"\n{block}\n" for block in kept)

    for section, name in zip(plans, names):
        write_text(os.path.join(repo, PLANS, name), plan_text(section))
    write_text(todo, text)
    return sha


def _plan_name(section: Section) -> str:
    return PLAN_RE.match(section.lines[0]).group("name")


def migrate_from(repo: str, source: str) -> List[str]:
    """Move what a pre-migration branch added since it was cut; the paths written, in order.

    The branch's own changes are measured against the fork point, `git merge-base
    HEAD <migrated sha>`, so run it while the merge is in progress: there `HEAD`
    is still the branch. A plan both sides changed after the fork point is refused
    before anything is written, and a row whose task id master already holds keeps
    master's box.
    """
    todo = os.path.join(repo, TODO)
    marker = next((MARKER_RE.match(line) for line in read_text(todo).splitlines()[:1]), None)
    if marker is None:
        raise MigrationError(f"{TODO} carries no migration marker: run the migration without --from first")
    sha = marker.group("sha")
    if MARKER_RE.match(_git(repo, "show", f"HEAD:{TODO}").partition("\n")[0]):
        raise MigrationError(
            "HEAD is already migrated, so the branch's fork point is lost: "
            "run --from while the merge is in progress, before committing it"
        )
    fork = _git(repo, "merge-base", "HEAD", sha).strip()
    base = split_sections(_git(repo, "show", f"{fork}:{TODO}"))
    base_plans = {_plan_name(section): section.text for section in base if section.kind == "plan"}
    base_summaries = {section.text for section in base if section.kind == "summary"}
    base_ids = {task_id for section in base for task_id, _ in _rows(section, open_only=False)}

    branch = split_sections(read_text(source))
    plans = [section for section in branch if section.kind == "plan"]
    moved = []
    for section, name in zip(plans, plan_names(plans, sha)):
        before = base_plans.get(_plan_name(section))
        if section.text == before:
            continue
        path = os.path.join(repo, PLANS, name)
        incoming = plan_text(section)
        # Master's file may be overwritten only while it is still the fork point's version of this plan.
        expected = incoming if before is None else plan_text(Section("plan", tuple(before.splitlines())))
        if os.path.exists(path) and read_text(path) not in (expected, incoming):
            raise MigrationError(
                f"{_shown(path, repo)}: changed on both sides since {fork[:7]}; "
                "merge that plan by hand, then re-run; nothing was written"
            )
        moved.append((path, incoming))

    slug = branch_slug(repo)
    for section in branch:
        if section.kind != "summary" or section.text in base_summaries:
            continue
        date = SUMMARY_DATE_RE.search(section.lines[0])
        start = SUMMARY_START_RE.search(section.lines[0])
        if date is None or start is None:
            raise MigrationError(f"{source}: session summary heading has no date or start sha: {section.lines[0]!r}")
        moved.append(
            (os.path.join(repo, SESSIONS, f"{date.group('date')}-{slug}-{start.group('start')[:7].lower()}.md"), section.text)
        )

    current = read_text(todo)
    present = {task_id for section in split_sections(current) for task_id, _ in _rows(section, open_only=False)}
    new_rows = []
    for section in branch:
        if section.kind == "plan":
            continue
        for task_id, row in _rows(section):
            if task_id not in base_ids and task_id not in present:
                present.add(task_id)
                new_rows.append(row)

    for path, text in moved:
        write_text(path, text)
    written = [path for path, _ in moved]
    if new_rows:
        sections = split_sections(current)
        rest = "".join(f"\n{section.text.rstrip()}\n" for section in sections[1:])
        write_text(todo, "\n".join(_with_marker(sha, sections[0].lines, new_rows)).rstrip("\n") + "\n" + rest)
        written.append(todo)
    return written


def _shown(path: str, repo: str) -> str:
    """A repository-relative path as the messages print it: posix on every host."""
    return os.path.relpath(path, repo).replace(os.sep, "/")

# ----------------------------------------------------------------------- CLI


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="migrate_task_files", description=__doc__.splitlines()[0])
    parser.add_argument("--repo", default=".", help="repository root (default: cwd)")
    parser.add_argument(
        "--from", dest="source",
        help="a pre-migration branch's own tasks/todo.md: move only what it added since the migration",
    )
    args = parser.parse_args(argv)
    repo = os.path.abspath(args.repo)
    try:
        if args.source:
            for path in migrate_from(repo, args.source):
                print(f"migrate: wrote {_shown(path, repo)}")
            return 0
        sha = migrate(repo)
    except (MigrationError, SliceError, OSError) as exc:
        print(f"migrate: {exc}", file=sys.stderr)
        return 1
    if sha is None:
        print("migrate: nothing to migrate")
    else:
        print(f"migrate: migrated from {sha}; the old file is `git show {sha}:{TODO}`")
    return 0


if __name__ == "__main__":
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    sys.exit(main())
