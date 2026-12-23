#!/usr/bin/env python3
"""slice.py — validate, list, and check the slices in a spec's § Build Order.

`/slice` breaks a spec into session-sized slices and writes two artifacts: the
`## Build Order` table in the spec, and a `## Plan:` block in the plan file
`tasks/plans/<feature>.md` with one `### Slice n/N` heading per row. This script answers the three
mechanical questions a human should never have to hold in their head:

  * **validate** — does the Build Order actually describe a buildable plan?
    Every surface inside `implementation_paths`, no cycle in `Blocked by`, no
    pair of slices that overlap without an ordering between them. Once the `## Plan:` block exists, it
    links its feature once and every open `TDD:` row's `tests/...` file is
    inside its slice's surface too.
  * **ready** — which slices can be dispatched right now, given which plan-block
    headers are already `[x]`?
  * **check** — after a slice closes, did its diff actually stay inside the
    surface it declared? Exit 1 on surface drift.
  * **readiness** — may a build prompt be printed at all? Not while a decision
    is `open` or an open question blocks a slice (specs/readable-visual-plans.md),
    nor while a required `/spec-review` has not run (specs/spec-review-trigger.md).
  * **review-trigger** — does the spec need a `/spec-review`? A skip is written
    into the spec as its `> Review: skipped` line (specs/spec-review-trigger.md).

The glob matcher (`match_path`, `patterns_intersect`, `pattern_covered_by`) and
the `implementation_paths` frontmatter reader live in `registry/globs.py`,
shared with `wrap-up-session/scripts/spec-reconcile.py` rather than duplicated.
"""

from __future__ import annotations

import argparse
import glob
import os
import re
import subprocess
import sys
from dataclasses import dataclass, replace
from itertools import combinations
from typing import Dict, List, Optional, Sequence, Tuple

# `registry` lives under the task-registry skill, not this one. Resolved
# relative to this file so the script works from any cwd.
_TASK_REGISTRY_SCRIPTS = os.path.normpath(
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "task-registry", "scripts")
)
if _TASK_REGISTRY_SCRIPTS not in sys.path:
    sys.path.insert(0, _TASK_REGISTRY_SCRIPTS)

from registry.globs import (  # noqa: E402  (path must be set up first)
    SpecPathError,
    match_path,
    pattern_covered_by,
    patterns_intersect,
    read_implementation_paths,
    validate_pattern,
)
from registry.index import PLANS_DIR, IndexRow, IndexUnreadable, Problem, load_index, read_text  # noqa: E402
from registry.providers import keyword_reference  # noqa: E402

BUILD_ORDER_HEADING = "## Build Order"
PLAN_HEADING_RE = re.compile(r"^##\s*Plan:\s*(?P<name>.+?)\s*$")
SPEC_LINE_RE = re.compile(r"^>\s*Spec:\s*(?P<path>\S+)\s*$")
SLICE_HEADING_RE = re.compile(r"^###\s*Slice\s+(?P<number>\d+)/(?P<total>\d+)\s+—\s+(?P<name>.+?)\s*$")
# Only an open row whose test file is a `tests/...` path before ` § ` is
# checked against its slice's surface: `<test name> -> <impl>` rows carry no
# path, and a `[x]` row's test is already written, so its mismatch blocks no agent.
OPEN_TDD_ROW_RE = re.compile(r"^\s*(?:-\s*)?\[ \]\s*TDD:\s*(?P<path>tests/\S+)\s+§\s")
H2_RE = re.compile(r"^##\s")
# A plan block's feature link: the `> Issue:` line, or the one `- [ ]` row above the first slice heading.
ISSUE_LINE_RE = re.compile(r"^>\s*Issue:\s*\S")
FEATURE_ROW_RE = re.compile(r"^\s*-\s*\[.\]\s")
# A slice `/build` stopped on a Builder's `[BLOCKED]` line (specs/blocked-exit.md).
BLOCKED_LINE_RE = re.compile(r"^\s*>\s*Blocked:")
BLOCKED_FIELDS_RE = re.compile(
    r"^\s*>\s*Blocked:\s*(?P<reason>.*?)\s*\|\s*tried:\s*(?P<tried>.*?)\s*\|\s*needs:\s*(?P<needs>.*?)\s*$"
)


class PlanTie(Exception):
    """Several open plans share the newest commit: there is no single active plan to name."""


class SliceError(Exception):
    """A spec's § Build Order, or a plan block, does not read as this format expects.

    Always names the spec or the index file: the whole point of failing loudly
    is that the author fixes the source, not that this script guesses past it.
    """


class MissingBuildOrder(SliceError):
    """The spec has no `## Build Order` section at all — a one-slice plan."""


@dataclass(frozen=True)
class SliceRow:
    """One row of § Build Order."""

    number: int
    name: str
    surface: Tuple[str, ...]
    blocked_by: Tuple[int, ...]


_FENCE_RE = re.compile(r"^\s*(?P<fence>`{3,}|~{3,})")


def _closes_fence(fence: str, line: str) -> bool:
    """A fence closes on a run of the same character at least as long, alone on its line."""
    match = _FENCE_RE.match(line)
    if not match:
        return False
    run = match.group("fence")
    return run[0] == fence[0] and len(run) >= len(fence) and not line.strip()[len(run):].strip()


def _without_fences(text: str) -> str:
    """Blank every line inside a code fence, keeping line numbers intact.

    A spec shows the grammar it asks for inside a fenced example, so the first
    `## Build Order` in the file may be the illustration rather than the
    section; the real plan-slices spec is exactly that shape. Headings and
    table rows are only read from prose.
    """
    out: List[str] = []
    fence = ""
    for line in text.splitlines():
        match = _FENCE_RE.match(line)
        if fence and _closes_fence(fence, line):
            fence = ""
        elif not fence and match:
            fence = match.group("fence")
        else:
            out.append("" if fence else line)
            continue
        out.append("")
    return "\n".join(out)


# ------------------------------------------------------------- Build Order


def _section_body(text: str, heading: str) -> Optional[str]:
    match = re.search(
        rf"^{re.escape(heading)}\s*$(?P<body>.*?)(?=^## |\Z)", text, re.MULTILINE | re.DOTALL
    )
    return match.group("body") if match else None


def _table_rows(body: str) -> List[List[str]]:
    """Every table row's cells, header first. Separator rows (`|---|---|`) are dropped."""
    rows: List[List[str]] = []
    for line in body.splitlines():
        stripped = line.strip()
        if not stripped.startswith("|"):
            continue
        cells = [cell.strip() for cell in stripped.strip("|").split("|")]
        if all(re.fullmatch(r":?-+:?", cell) for cell in cells):
            continue  # the markdown header-separator row
        rows.append(cells)
    return rows


def _split_surface(cell: str, spec_path: str) -> Tuple[str, ...]:
    """Surface globs go through the shared validator: an unsupported token
    would otherwise reach `check` and `ready` as a literal that matches nothing."""
    if cell in ("", "—", "-"):
        return ()
    parts = [part.strip().strip("`").strip() for part in cell.split(",")]
    return tuple(validate_pattern(part, spec_path) for part in parts if part)


def _split_blocked_by(cell: str, spec_path: str) -> Tuple[int, ...]:
    if cell in ("", "—", "-"):
        return ()
    numbers: List[int] = []
    for part in cell.split(","):
        part = part.strip()
        if not part:
            continue
        if not part.isdigit():
            raise SliceError(
                f"{spec_path}: Build Order `Blocked by` cell has a non-numeric entry: {part!r}"
            )
        numbers.append(int(part))
    return tuple(numbers)


def parse_build_order(spec_text: str, spec_path: str) -> List[SliceRow]:
    """Parse the `# | Slice | Delivers | Surface | Blocked by | ACs | Verify | Size` table."""
    body = _section_body(_without_fences(spec_text), BUILD_ORDER_HEADING)
    if body is None:
        raise MissingBuildOrder(f"{spec_path}: no {BUILD_ORDER_HEADING!r} section found")
    rows = _table_rows(body)
    if len(rows) < 2:
        raise SliceError(f"{spec_path}: Build Order table not found")
    header = [cell.lower() for cell in rows[0]]

    def column(name: str) -> int:
        try:
            return header.index(name)
        except ValueError:
            raise SliceError(f"{spec_path}: Build Order table missing column {name!r}")

    idx_number, idx_name = column("#"), column("slice")
    idx_surface, idx_blocked = column("surface"), column("blocked by")

    slices: List[SliceRow] = []
    for cells in rows[1:]:
        if len(cells) < len(header):
            raise SliceError(
                f"{spec_path}: Build Order row has {len(cells)} cells, header has {len(header)}: {cells!r}"
            )
        number_text = cells[idx_number]
        if not number_text.isdigit():
            raise SliceError(f"{spec_path}: Build Order `#` cell is not a number: {number_text!r}")
        slices.append(
            SliceRow(
                number=int(number_text),
                name=cells[idx_name],
                surface=_split_surface(cells[idx_surface], spec_path),
                blocked_by=_split_blocked_by(cells[idx_blocked], spec_path),
            )
        )
    _refuse_unknown_blockers(slices, spec_path)
    return slices


def _refuse_unknown_blockers(slices: Sequence[SliceRow], spec_path: str) -> None:
    """Every `Blocked by` number names a row of the same table.

    Refused here, once, so the ordering helpers and `ready` can index the table
    unconditionally: a typo (`9` for `1`) is an error the author sees, not a
    slice that validates clean and is never ready.
    """
    numbers = {row.number for row in slices}
    for row in slices:
        for dep in row.blocked_by:
            if dep not in numbers:
                raise SliceError(
                    f"{spec_path}: slice {row.number} ({row.name}) is blocked by {dep}, which names no slice"
                )


def resolve_slices(spec_path: str, implicit_name: str) -> Dict[int, SliceRow]:
    """The spec's slices by number — or one implicit slice when it has no Build Order.

    A plan written before § Build Order existed is one slice whose surface is
    the spec's whole `implementation_paths`; `ready` and `check` both read that
    definition from here so a one-slice plan still builds and still checks.
    """
    try:
        rows = parse_build_order(read_text(spec_path), spec_path)
    except MissingBuildOrder:
        surface = tuple(read_implementation_paths(spec_path))
        return {1: SliceRow(number=1, name=implicit_name, surface=surface, blocked_by=())}
    return {row.number: row for row in rows}


# --------------------------------------------------------- ordering helpers


def _reachable(slices: Dict[int, SliceRow], start: int) -> set:
    """Every slice `start` transitively depends on, via `Blocked by`."""
    seen: set = set()
    stack = [start]
    while stack:
        current = stack.pop()
        for dep in slices[current].blocked_by:
            if dep not in seen:
                seen.add(dep)
                stack.append(dep)
    return seen


def _ordered(slices: Dict[int, SliceRow], a: int, b: int) -> bool:
    """Whether `a` and `b` have a blocking relationship, in either direction."""
    return b in _reachable(slices, a) or a in _reachable(slices, b)


def _surfaces_intersect(a: Sequence[str], b: Sequence[str]) -> bool:
    return any(patterns_intersect(p, q) for p in a for q in b)


def find_cycle(slices: Dict[int, SliceRow]) -> Optional[List[int]]:
    """A `Blocked by` cycle as a list of slice numbers, or None."""
    WHITE, GRAY, BLACK = 0, 1, 2
    color = {number: WHITE for number in slices}
    path: List[int] = []

    def visit(number: int) -> Optional[List[int]]:
        color[number] = GRAY
        path.append(number)
        for dep in slices[number].blocked_by:
            if color[dep] == GRAY:
                start = path.index(dep)
                return path[start:] + [dep]
            if color[dep] == WHITE:
                found = visit(dep)
                if found:
                    return found
        path.pop()
        color[number] = BLACK
        return None

    for number in slices:
        if color[number] == WHITE:
            found = visit(number)
            if found:
                return found
    return None


# --------------------------------------------------------------- validate


def _surface_problems(rows: Sequence[SliceRow], implementation_paths: Sequence[str]) -> List[str]:
    return [
        f"slice {row.number} ({row.name}): surface `{pattern}` is outside implementation_paths"
        for row in rows
        for pattern in row.surface
        if not pattern_covered_by(pattern, implementation_paths)
    ]


def _ordering_problems(slices: Dict[int, SliceRow]) -> List[str]:
    cycle = find_cycle(slices)
    if cycle:
        # Ordering is undefined while a cycle exists, so the intersection check
        # only runs once the graph is confirmed acyclic.
        return ["cycle: " + " -> ".join(str(number) for number in cycle)]
    return [
        f"slices {a} and {b} have intersecting surfaces with no blocker between them"
        for a, b in combinations(sorted(slices), 2)
        if _surfaces_intersect(slices[a].surface, slices[b].surface) and not _ordered(slices, a, b)
    ]


def cmd_validate(args: argparse.Namespace) -> int:
    """Exit 0 for a buildable plan, 1 for plan problems, 2 when the spec cannot be read."""
    spec_path = args.spec
    try:
        implementation_paths = read_implementation_paths(spec_path)
        rows = parse_build_order(read_text(spec_path), spec_path)
    except (SpecPathError, SliceError, OSError) as exc:
        print(f"slice: {exc}", file=sys.stderr)
        return 2

    slices = {row.number: row for row in rows}
    problems = (
        _surface_problems(rows, implementation_paths)
        + _ordering_problems(slices)
        + _plan_block_problems(args.index, spec_path, slices)
    )
    for problem in problems:
        print(f"slice: {problem}", file=sys.stderr)
    return 1 if problems else 0


# -------------------------------------------------------------- readiness

# The visual plan renderer owns the spec parser; the readiness gate reads the
# spec through it so `/slice` and the page's disabled copy name the same ids.
_VISUAL_PLAN_SCRIPTS = os.path.normpath(
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "visual-plan", "scripts")
)


def _use_visual_plan_parser() -> None:
    sys.dont_write_bytecode = True  # importing the renderer must leave no __pycache__ in its skill
    if _VISUAL_PLAN_SCRIPTS not in sys.path:
        sys.path.insert(0, _VISUAL_PLAN_SCRIPTS)


def cmd_readiness(args: argparse.Namespace) -> int:
    """Exit 0 silently when a build prompt may be printed, 1 with `not ready: <ids>`, 2 when unreadable.

    The ids are the open decisions and blocking questions, then `review missing`
    or `review stale` when the spec requires a `/spec-review` that its
    `> Review:` line does not satisfy (`review_refusal`, specs/spec-review-trigger.md).
    """
    _use_visual_plan_parser()
    from plan_md import SpecError  # noqa: E402  (path set up above)
    from plan_model import not_ready_ids, read_plan  # noqa: E402

    try:
        ids = not_ready_ids(read_plan(args.spec))
        refusal = review_refusal(review_status(args.spec), review_criteria(args.spec, args.unattended), args.unattended)
        if refusal:
            ids.append(refusal)
    except SpecError as exc:
        print(f"slice: {args.spec}:{exc.line}: {exc.reason}", file=sys.stderr)
        return 2
    except (SpecPathError, SliceError, OSError) as exc:
        print(f"slice: {exc}", file=sys.stderr)
        return 2
    if ids:
        print("not ready: " + ", ".join(ids))
        return 1
    return 0


# ----------------------------------------------------- review requirement
# specs/spec-review-trigger.md: whether a spec needs a `/spec-review`, read from
# the spec, its § Build Order and the tree. `review-trigger` decides and, on a
# skip, records the skip; `readiness` refuses a required review that never ran.

SYSTEM_DESIGN_RE = re.compile(r"^##\s+System design\s*$", re.MULTILINE)
CONTRACT_SECTIONS = ("Data models", "Component contracts", "Interfaces")
REVIEW_SKIP_REASON = "one slice, one component, no contract change, attended run"
# § Components: under a container a path's component is the next directory segment.
COMPONENT_CONTAINERS = (".agents/skills", ".claude/skills", "skills", "packages", "apps", "services", "src")
NO_COMPONENT_ROOTS = ("tests", "test", "specs", "tasks", "docs")
_GLOB_CHARS_RE = re.compile(r"[*?\[{]")
# § Shared scripts: the cross-skill import idiom, `os.path.join(<dir>, "..", "..", "<x>", "scripts")`.
_CROSS_SKILL_IMPORT_RE = re.compile(
    r"""(["'])\.\.\1\s*,\s*(["'])\.\.\2\s*,\s*(["'])(?P<skill>[^"'/]+)\3\s*,\s*(["'])scripts\5"""
)

# `spec-review` owns where the `> Review:` line goes (D11); its writer is imported, never copied.
_SPEC_REVIEW_SCRIPTS = os.path.normpath(
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "spec-review", "scripts")
)


def _expand_segment(tree: str, base: Sequence[str], segment: str, tail: Sequence[str]) -> set:
    """The directory names under `base` that `segment` matches and whose `tail` matches something in `tree`.

    With no tail the segment may name a file directly inside `base`; that
    file's component is `base` itself, returned as its joined path.
    """
    names = set()
    for found in glob.glob(os.path.join(tree, *base, segment)):
        if os.path.isdir(found):
            if not tail or glob.glob(os.path.join(found, *tail), recursive=True):
                names.add(os.path.basename(found))
        elif not tail and base:
            names.add("/".join(base))
    return names


def path_components(pattern: str, tree: str = ".") -> set:
    """The components a Surface path or glob belongs to, by the rule of § *Components*; empty for none.

    A glob counts by its literal prefix; one that stops before the component
    segment counts one component per directory it matches in `tree`.
    """
    parts = pattern.strip("/").split("/")
    is_dir = pattern.endswith("/") or os.path.isdir(os.path.join(tree, *parts))
    if parts[0] in NO_COMPONENT_ROOTS:
        return set()
    if len(parts) == 1:
        return {parts[0]} if is_dir and not _GLOB_CHARS_RE.search(parts[0]) else set()
    base: List[str] = []
    for container in COMPONENT_CONTAINERS:
        prefix = container.split("/")
        if parts[: len(prefix)] == prefix and len(parts) > len(prefix):
            base = prefix
            break
    segment, tail = parts[len(base)], parts[len(base) + 1:]
    if _GLOB_CHARS_RE.search(segment):
        return _expand_segment(tree, base, segment, tail) - set(NO_COMPONENT_ROOTS if not base else ())
    if base and not tail and not is_dir:
        return {"/".join(base)}  # a file directly inside a container belongs to the container
    return {segment}


def _cross_skill_importers(tree: str) -> Dict[str, set]:
    """{skill: the other skills whose scripts import its `scripts/` through the idiom}, read from the tree as checked out."""
    importers: Dict[str, set] = {}
    skills_root = os.path.join(tree, ".agents", "skills")
    for path in glob.glob(os.path.join(skills_root, "*", "scripts", "**", "*.py"), recursive=True):
        importer = os.path.relpath(path, skills_root).replace(os.sep, "/").split("/", 1)[0]
        with open(path, encoding="utf-8", errors="replace") as handle:
            text = handle.read()
        for match in _CROSS_SKILL_IMPORT_RE.finditer(text):
            if match.group("skill") != importer:
                importers.setdefault(match.group("skill"), set()).add(importer)
    return importers


def _shared_script_labels(surface: Sequence[str], tree: str) -> List[str]:
    """`contract change: <path> imported by <skills>` for each Surface path or glob that reaches a skill's
    `scripts/` another skill imports: `.agents/skills/x/**` reaches them as surely as a literal script path."""
    importers = _cross_skill_importers(tree)
    labels = []
    for pattern in surface:
        reached = set().union(*(
            by for skill, by in importers.items()
            if patterns_intersect(pattern + "**" if pattern.endswith("/") else pattern, f".agents/skills/{skill}/scripts/**")
        ))
        if reached:
            labels.append(f"contract change: {pattern} imported by {', '.join(sorted(reached))}")
    return labels


def review_criteria(spec_path: str, unattended: bool, tree: str = ".") -> List[str]:
    """The label of every criterion of § *The requirement* that holds, in table order; empty when none does.

    `tree` is the checkout the component globs and the shared-script scan read.
    Raises SliceError, SpecPathError or OSError when the spec, its § Build Order
    or its frontmatter cannot be read, exactly as `validate` would.
    """
    prose = _without_fences(read_text(spec_path))
    slices = resolve_slices(spec_path, os.path.splitext(os.path.basename(spec_path))[0])
    surface = list(dict.fromkeys(pattern for number in sorted(slices) for pattern in slices[number].surface))
    components = sorted(set().union(*(path_components(pattern, tree) for pattern in surface)))
    criteria = []
    if SYSTEM_DESIGN_RE.search(prose):
        criteria.append("from /system-design-planning")
    if unattended:
        criteria.append("unattended run")
    if len(slices) >= 2:
        criteria.append(f"{len(slices)} slices")
    if len(components) > 1:
        criteria.append(f"surfaces span {len(components)} components: {', '.join(components)}")
    criteria += [
        f"contract change: § {section}"
        for section in CONTRACT_SECTIONS
        if (_section_body(prose, f"## {section}") or "").strip()
    ]
    return criteria + _shared_script_labels(surface, tree)


def _spec_review():
    """The spec-review script module, which owns where the `> Review:` line lives (D11)."""
    sys.dont_write_bytecode = True  # importing spec_review must leave no __pycache__ in its skill
    if _SPEC_REVIEW_SCRIPTS not in sys.path:
        sys.path.insert(0, _SPEC_REVIEW_SCRIPTS)
    import spec_review  # noqa: E402  (path set up above)

    return spec_review


def review_status(spec_path: str):
    """The spec's `plan_model.ReviewStatus`: plan_model is the one reader of the
    `> Review:` line's grammar (D19), so this module holds none of it."""
    _use_visual_plan_parser()
    from plan_model import review_status as read_status  # noqa: E402  (path set up above)

    return read_status(read_text(spec_path))


def review_refusal(status, criteria: List[str], unattended: bool) -> Optional[str]:
    """The id `readiness` appends for the review, or None when no review is
    required or the line satisfies it (D8, D17).

    A review that ran satisfies an attended run whatever version it read; an
    unattended run takes only a review of this version, else `review stale`.
    The owner's waiver satisfies an attended run only (D18). A skip line, a
    `not run` line, no line, and a waiver on an unattended run are `review missing`.
    """
    if not criteria:
        return None
    if status.kind == "reviewed":
        return "review stale" if status.stale and unattended else None
    if status.kind == "waived" and not unattended:
        return None
    return "review missing"


def _earlier_version(status) -> str:
    """`reviewed <old>, spec now <new>` for a review of an earlier version."""
    old = f"reviewed {status.reviewed_hash}" if status.reviewed_hash else "reviewed version not recorded"
    return f"{old}, spec now {status.current_hash}"


def _write_skip_line(spec_path: str) -> None:
    """Write `> Review: skipped — <reason>` under the spec's title, in the spec's own line endings."""
    spec_review = _spec_review()
    with open(spec_path, encoding="utf-8", newline="") as handle:
        text = handle.read()
    try:
        updated = spec_review.with_review_line(text, f"> Review: skipped — {REVIEW_SKIP_REASON}")
    except spec_review.Refused as exc:
        raise SliceError(f"{spec_path}: {exc}")
    if updated != text:
        spec_review.write_atomic(os.path.abspath(spec_path), updated)


def cmd_review_trigger(args: argparse.Namespace) -> int:
    """Print `review: required|skipped|done|waived — …`; exit 1 when a review is required, 0 otherwise, 2 when unreadable."""
    try:
        criteria = review_criteria(args.spec, args.unattended)
        status = review_status(args.spec)
        if status.kind in ("none", "skipped") and not criteria:
            _write_skip_line(args.spec)
    except (SpecPathError, SliceError, OSError) as exc:
        print(f"slice: {exc}", file=sys.stderr)
        return 2
    if status.kind == "reviewed":
        if not status.stale:
            print(f"review: done — run {status.run} at {status.current_hash}")
            return 0
        if review_refusal(status, criteria, args.unattended) is None:
            print(f"review: done — run {status.run}, of an earlier version: {_earlier_version(status)}")
            return 0
        criteria = criteria + [f"run {status.run} reviewed an earlier version: {_earlier_version(status)}"]
    elif status.kind == "waived" and not args.unattended:
        earlier = f"; waived for an earlier version: {_earlier_version(status)}" if status.stale else ""
        print(f"review: waived — run {status.run} did not run; owner waiver: {status.words}{earlier}")
        return 0
    elif status.kind == "waived":
        criteria = criteria + [f"run {status.run} did not run (a waiver does not count unattended)"]
    elif status.kind == "not_run":
        if not criteria:
            print(f"review: skipped — {REVIEW_SKIP_REASON} (run {status.run} did not run)")
            return 0
        criteria = criteria + [f"run {status.run} did not run"]
    if criteria:
        print("review: required — " + ", ".join(criteria))
        return 1
    print(f"review: skipped — {REVIEW_SKIP_REASON}")
    return 0


# ------------------------------------------------------------------ ready


def _normalize_spec_path(path: str) -> str:
    normalized = os.path.normpath(path).replace(os.sep, "/")
    return normalized[2:] if normalized.startswith("./") else normalized


def _slice_headings(lines: Sequence[str], start_line: int, end_line: int) -> List[Tuple[int, int, str]]:
    """(1-based line, slice number, name) for every `### Slice` heading in range."""
    headings = []
    for line_number in range(start_line, end_line + 1):
        match = SLICE_HEADING_RE.match(lines[line_number - 1])
        if match:
            headings.append((line_number, int(match.group("number")), match.group("name")))
    return headings


@dataclass(frozen=True)
class PlanBlock:
    """One `## Plan:` block of the index: where it is, its rows, and what they mean.

    Callers ask it for the slice rows and open work; none re-derive them from
    the heading list.
    """

    prose: List[str]  # the index with every fenced line blanked
    start_line: int
    end_line: int
    name: str
    headings: List[Tuple[int, int, str]]
    index_path: str
    rows: List[IndexRow]  # the index's parsed rows, read when the block is built
    index_problems: Tuple[Problem, ...]  # unparsed rows whose line falls inside this block
    spec_path: str  # the path its `> Spec:` line names
    peers: Tuple[str, ...] = ()  # `<path>:<line>` of the other blocks naming the same spec

    def has_open_row(self) -> bool:
        """Whether any task row inside the block is still open."""
        return any(self.start_line <= row.line <= self.end_line and row.task.status == "open" for row in self.rows)

    def done_by_slice(self) -> Dict[int, bool]:
        """Whether each `### Slice` heading's header row is `[x]`, keyed by slice number."""
        done: Dict[int, bool] = {}
        for heading_line, number, _name, boundary in _heading_spans(self.headings, self.end_line):
            row = _row_after(self.rows, heading_line, boundary, self.prose)
            if row is None:
                raise SliceError(f"no task row found under `### Slice {number}` heading")
            done[number] = row.task.status == "done"
        return done

    def tdd_surface_problems(self, slices: Dict[int, SliceRow]) -> List[str]:
        """Every open `TDD:` row's test file must be matched by its slice's surface.

        The agent a slice dispatches may edit only that surface, so a row naming a
        test outside it is a slice that cannot write its own test. Found live on
        specs/design-stack-hyperframes.md slice 4, whose surface named only skill
        text while its row targeted `tests/test-design-stack-video.sh`.
        """
        problems = []
        for heading_line, number, _name, boundary in _heading_spans(self.headings, self.end_line):
            if number not in slices:
                continue
            for line in self._slice_lines(heading_line, boundary):
                match = OPEN_TDD_ROW_RE.match(line)
                if match and not any(match_path(pattern, match.group("path")) for pattern in slices[number].surface):
                    problems.append(
                        f"slice {number} ({slices[number].name}): TDD row names {match.group('path')}, "
                        "which no surface pattern matches"
                    )
        return problems

    def blocked_slices(self, done: Dict[int, bool]) -> List[int]:
        """Open slices whose span holds a `> Blocked:` line, in heading order.

        A done slice is neither ready nor blocked, so a stale line under an
        `[x]` header changes nothing; a fenced example is blanked in `prose`.
        """
        return [
            number
            for heading_line, number, _name, boundary in _heading_spans(self.headings, self.end_line)
            if not done.get(number, False)
            and self.has_blocked_line(number, heading_line, boundary)
        ]

    def has_blocked_line(self, number: int, start: int, boundary: int) -> bool:
        """Read blocked state, refusing incomplete records before any ready output."""
        blocked = False
        for line in self._slice_lines(start, boundary):
            if not BLOCKED_LINE_RE.match(line):
                continue
            fields = BLOCKED_FIELDS_RE.fullmatch(line)
            if fields is None or not all(value.strip() for value in fields.groupdict().values()):
                raise SliceError(
                    f"{self.index_path}: invalid: {number} blocked line malformed; "
                    "expected > Blocked: <reason> | tried: <attempt> | needs: <requirement> (all nonempty)"
                )
            blocked = True
        return blocked

    def _slice_lines(self, heading_line: int, boundary: int) -> List[str]:
        """The prose lines a slice heading owns, stopping at the next `##` heading.

        The last heading's span ends at the next `##` heading: the block runs on
        to the next `## Plan:`, and the session summaries between carry rows of their own.
        """
        lines = []
        for line in self.prose[heading_line:boundary]:
            if H2_RE.match(line):
                break
            lines.append(line)
        return lines

    def _feature_link_lines(self) -> List[int]:
        """1-based lines of the feature links: `> Issue:` lines and feature rows above the first `### Slice`.

        A slice's own header row is not one. A flat block has no headings, so
        its rows are tasks, not links.
        """
        if not self.headings:
            return []
        return [
            line_number
            for line_number in range(self.start_line + 1, self.headings[0][0])
            if ISSUE_LINE_RE.match(self.prose[line_number - 1]) or FEATURE_ROW_RE.match(self.prose[line_number - 1])
        ]

    def slices_filed_per_row(self) -> bool:
        """Whether any slice header row carries a `task-id:` marker (`<!-- task-id: … -->`): the per-slice filing a legacy block has."""
        for heading_line, _number, _name, boundary in _heading_spans(self.headings, self.end_line):
            row = _row_after(self.rows, heading_line, boundary, self.prose)
            if row is None:
                continue
            has_task_id = not row.legacy
            if has_task_id:
                return True
        return False

    def link_state(self) -> str:
        """How the block links its feature: `legacy`, `issue #N`, `linked <id> #N`, `unlinked <id>` or `none`.

        `legacy` wins; a flat block (no `### Slice` headings) is `none`. The `#N`
        is the reference a PR writes after `Closes`, normalised here so no caller
        does it: `owner/repo#N` for a URL or a qualified ref, `#N` for a bare number;
        an `> Issue:` ref no provider can turn into one is refused by
        `feature_link_problems`, so every printed `issue <ref>` is closable. A feature row
        whose tracker closes nothing from a PR (a local task) is `unlinked`:
        pre-flight's upsert is idempotent, closure writes no keyword. Callers reach
        a block through `_load_plan_block`, which refuses two feature links and a
        feature row with no task-id, so the first link is the only one and an
        `unlinked` state carries a real id.
        """
        if self.slices_filed_per_row():
            return "legacy"
        links = self._feature_link_lines()
        if not links:
            return "none"
        line = self.prose[links[0] - 1]
        if ISSUE_LINE_RE.match(line):
            raw = line.split("Issue:", 1)[1].strip()
            return "issue " + keyword_reference(raw)
        row = next(row for row in self.rows if row.line == links[0])
        external = row.task.external
        closing = keyword_reference(external.url or external.id, external.provider) if external else None
        return f"linked {row.task.id} {closing}" if closing else f"unlinked {row.task.id}"

    def is_done(self) -> bool:
        """Whether every `### Slice` header row is `[x]`; a flat block, whether no row is open."""
        if not self.headings:
            return not self.has_open_row()
        return all(self.done_by_slice().values())

    def feature_link_problems(self) -> List[str]:
        """A block links its feature once: one `> Issue:` line or one feature row, never two.

        The refusal names the second link, the line a human deletes.
        """
        links = self._feature_link_lines()
        problems = [
            f"{self.index_path}:{line_number}: two feature links in one plan block "
            "(one `> Issue:` line or one feature row)"
            for line_number in links[1:2]
        ]
        for line_number in links:
            line = self.prose[line_number - 1]
            if ISSUE_LINE_RE.match(line) and keyword_reference(line.split("Issue:", 1)[1].strip()) is None:
                problems.append(
                    f"{self.index_path}:{line_number}: `> Issue:` ref no provider can turn into a closing reference "
                    "(a URL, `owner/repo#N`, `#N` or a bare number)"
                )
        if self.peers:
            problems.append(
                f"{self.index_path}:{self.start_line}: more than one plan block names {self.spec_path} "
                f"(also at {', '.join(self.peers)}); keep one"
            )
        filed_per_row = self.slices_filed_per_row()
        for row in self.rows:
            has_task_id = not row.legacy
            if row.line in links and not has_task_id and not filed_per_row:
                problems.append(f"{self.index_path}:{row.line}: feature row has no task-id (`<!-- task-id: … -->`)")
        return problems


def _is_finished(block: PlanBlock) -> bool:
    """`block.is_done()`, where a block with a heading and no row counts as open: its own refusal names it, other blocks stay readable."""
    try:
        return block.is_done()
    except SliceError:
        return False


def _file_blocks(index_path: str, named_only: bool = True) -> List[PlanBlock]:
    """Every `## Plan:` block of one file that names a spec, in file order; the one place a PlanBlock is built.

    With `named_only` false a block with no `> Spec:` line is kept too, its `spec_path` empty.

    Reads and parses the file once and hands every block the same rows and the
    unparsed rows that fall inside it. Raises SliceError when the file is absent;
    a malformed row refuses only the block that holds it (`_refuse_link_problems`),
    so one bad row in a shared file does not deny every other spec.
    """
    if not os.path.isfile(index_path):
        raise SliceError(f"no such plan file: {index_path}")
    prose = _without_fences(read_text(index_path)).splitlines()
    index = load_index(index_path, index_path)
    starts = [line_number for line_number, line in enumerate(prose) if PLAN_HEADING_RE.match(line)]
    blocks = []
    for start, end in zip(starts, starts[1:] + [len(prose)]):
        spec = next((m for m in map(SPEC_LINE_RE.match, prose[start:end]) if m), None)
        if spec is None and named_only:
            continue
        name = PLAN_HEADING_RE.match(prose[start]).group("name")
        headings = _slice_headings(prose, start + 1, end)
        inside = tuple(problem for problem in index.problems if start < problem.line <= end)
        blocks.append(PlanBlock(
            prose, start + 1, end, name, headings, index_path, index.rows, inside, spec.group("path") if spec else ""
        ))
    return blocks


def plan_files(directory: str) -> List[str]:
    """Every plan file of `directory` (`tasks/plans/*.md`), sorted; SliceError when it is no directory."""
    if not os.path.isdir(directory):
        raise SliceError(f"no such plan directory: {directory}")
    # Spelled with "/" on Windows too: these paths are printed and compared as repo paths.
    return sorted(path.replace(os.sep, "/") for path in glob.glob(os.path.join(directory, "*.md")))


def _plan_blocks(paths: Sequence[str]) -> List[PlanBlock]:
    """Every block of every file in `paths`, each carrying the other blocks, in any file, that name its spec."""
    blocks = [block for path in paths for block in _file_blocks(path)]
    named = [_normalize_spec_path(block.spec_path) for block in blocks]
    finished = [_is_finished(block) for block in blocks]
    # Blocks sharing a spec are history while all are finished; one still open makes every sharer a problem.
    sharing = [
        [i for i, other_spec in enumerate(named) if other_spec == spec] for spec in named
    ]
    return [
        replace(block, peers=tuple(
            f"{blocks[i].index_path}:{blocks[i].start_line}" for i in group if blocks[i] is not block
        ))
        if not all(finished[i] for i in group)
        else block
        for block, group in zip(blocks, sharing)
    ]


def _plan_block_or_none(paths: Sequence[str], spec_path: str) -> Optional[PlanBlock]:
    """The first `## Plan:` block in `paths` naming `spec_path`, or None when no file holds one (absent files skipped)."""
    present = [path for path in paths if os.path.isfile(path)]
    target = _normalize_spec_path(spec_path)
    return next((b for b in _plan_blocks(present) if _normalize_spec_path(b.spec_path) == target), None)


def _refuse_link_problems(block: PlanBlock) -> PlanBlock:
    """`block`, or IndexUnreadable / SliceError carrying its malformed rows and feature-link problems: build-time readers never guess past either."""
    if block.index_problems:
        raise IndexUnreadable(
            "refusing to act on a malformed index — fix these rows first:\n"
            + "\n".join(f"  {problem.render()}" for problem in block.index_problems)
        )
    problems = block.feature_link_problems()
    if problems:
        raise SliceError("; ".join(problems))
    return block


def _load_plan_block(paths: Sequence[str], spec_path: str) -> PlanBlock:
    """`_plan_block_or_none`, refusing with SliceError when a file or the block is absent or its feature link is malformed."""
    missing = [path for path in paths if not os.path.isfile(path)]
    if missing:
        raise SliceError(f"no such plan file: {missing[0]}")
    block = _plan_block_or_none(paths, spec_path)
    if block is None:
        raise SliceError(f"{', '.join(paths) or 'the plan directory'} has no `## Plan:` block naming {spec_path!r}")
    return _refuse_link_problems(block)


def _heading_spans(
    headings: Sequence[Tuple[int, int, str]], end_line: int
) -> List[Tuple[int, int, str, int]]:
    """Each heading with the last 1-based line it owns: up to the next heading, else the block's end."""
    boundaries = [heading[0] - 1 for heading in headings[1:]] + [end_line]
    return [(line, number, name, boundary) for (line, number, name), boundary in zip(headings, boundaries)]


def _plan_block_problems(index_path: Optional[str], spec_path: str, slices: Dict[int, SliceRow]) -> List[str]:
    """`validate`'s view of the plan block: feature-link and TDD-row problems when the plan file already holds one.

    Propose step 1 validates before the block is written, so a missing or
    unnamed plan file, or a missing block, is nothing to report here; `ready`
    requires the block and refuses.
    """
    if index_path is None:
        return []
    block = _plan_block_or_none([index_path], spec_path)
    if block is None:
        return []
    return [problem.render() for problem in block.index_problems] + block.feature_link_problems() + block.tdd_surface_problems(slices)


def _row_after(
    rows: Sequence[IndexRow], line_number: int, boundary: int, prose: Sequence[str]
) -> Optional[IndexRow]:
    """The earliest prose row strictly after `line_number` and no later than `boundary`.

    `prose` is the index text with every fenced line blanked, so a `- [ ]`
    example inside a fence is never mistaken for the heading's row.
    """
    candidates = [
        row for row in rows if line_number < row.line <= boundary and prose[row.line - 1].strip()
    ]
    return min(candidates, key=lambda row: row.line) if candidates else None


def _print_ready(number: int, name: str, surface: Sequence[str]) -> None:
    print(f"ready: {number} {name}")
    print(f"  surface: {', '.join(surface)}")


def _refuse_plan_drift(
    slices: Dict[int, SliceRow], done: Dict[int, bool], spec_path: str, index_path: str
) -> None:
    """Every Build Order row has a `### Slice` heading and every heading names a row.

    A row with no heading would never be ready and never be named; a heading
    with no row would be ignored. Both mean the plan block drifted from the
    table after `/slice` wrote them, and silence here is a slice that waits
    forever on a blocker nothing can close.
    """
    table_only = sorted(set(slices) - set(done))
    plan_only = sorted(set(done) - set(slices))
    if table_only or plan_only:
        raise SliceError(
            f"{index_path} drifted from {spec_path} § Build Order: slices {table_only} have no "
            f"`### Slice` heading; headings {plan_only} name no Build Order row"
        )


def _ready_numbers(slices: Dict[int, SliceRow], done: Dict[int, bool], stopped: Sequence[int]) -> List[int]:
    """Open slices whose every blocker is done, in table order, minus the blocked and waiting ones in `stopped`."""
    return [
        number
        for number in sorted(slices)
        if number in done
        and not done[number]
        and number not in stopped
        and all(done.get(dep, False) for dep in slices[number].blocked_by)
    ]


def _waiting_on_blocked(slices: Dict[int, SliceRow], done: Dict[int, bool], blocked: Sequence[int]) -> Dict[int, int]:
    """Each open, unblocked slice whose `Blocked by` chain reaches a blocked slice, mapped to the lowest-numbered one."""
    waits = {}
    for number in sorted(slices):
        if done.get(number, False) or number in blocked:
            continue
        reached = _reachable(slices, number).intersection(blocked)
        if reached:
            waits[number] = min(reached)
    return waits


def _print_blocked(slices: Dict[int, SliceRow], blocked: Sequence[int], waits: Dict[int, int]) -> None:
    for number in blocked:
        print(f"blocked: {number} {slices[number].name}")
    for number, on in waits.items():
        print(f"waits: {number} {slices[number].name} on blocked {on}")


def _print_ready_set(slices: Dict[int, SliceRow], ready_numbers: Sequence[int]) -> None:
    for number in ready_numbers:
        row = slices[number]
        _print_ready(number, row.name, row.surface)
    for a, b in combinations(ready_numbers, 2):
        if _surfaces_intersect(slices[a].surface, slices[b].surface) and not _ordered(slices, a, b):
            print(f"intersects: {a} ↔ {b} (no blocker; serialize in table order)")


def _implicit_slice_ready(args: argparse.Namespace, block: PlanBlock) -> int:
    """Edge Case: a flat block predates `### Slice` headings.

    It is one implicit slice whose surface is the spec's whole implementation_paths.
    """
    if not block.has_open_row():
        return 0
    if block.has_blocked_line(1, block.start_line, block.end_line):
        print(f"blocked: 1 {block.name}")
    else:
        _print_ready(1, block.name, read_implementation_paths(args.spec))
    return 0


def cmd_ready(args: argparse.Namespace) -> int:
    """Exit 0 with the ready set on stdout; 2 when the index, block or spec cannot be read."""
    try:
        block = _load_plan_block([args.plan], args.spec)
        if not block.headings:
            return _implicit_slice_ready(args, block)
        slices = {row.number: row for row in parse_build_order(read_text(args.spec), args.spec)}
        done = block.done_by_slice()
        _refuse_plan_drift(slices, done, args.spec, args.plan)
        problems = block.tdd_surface_problems(slices)
        if problems:
            raise SliceError("; ".join(problems))
        blocked = block.blocked_slices(done)
    except (SpecPathError, SliceError, IndexUnreadable, OSError) as exc:
        print(f"slice: {exc}", file=sys.stderr)
        return 2
    waits = _waiting_on_blocked(slices, done, blocked)
    _print_ready_set(slices, _ready_numbers(slices, done, [*blocked, *waits]))
    _print_blocked(slices, blocked, waits)
    return 0


def cmd_link(args: argparse.Namespace) -> int:
    """Print `link: <state>` and `done: <yes|no>`; exit 0, or 2 when a plan file or block cannot be read.

    Reads one `--plan` file or every file of `--plans <dir>`. Without `--spec`, one
    `<spec> link: <state> done: <yes|no>` line per plan block that names a spec;
    every block is read before any line prints, so a refusal leaves stdout empty.
    """
    try:
        paths = [args.plan] if args.plan else plan_files(args.plans)
        if args.spec is None:
            lines, refusals = [], []
            for block in _plan_blocks(paths):
                try:
                    _refuse_link_problems(block)
                    lines.append(f"{block.spec_path} link: {block.link_state()} done: {'yes' if block.is_done() else 'no'}")
                except (SliceError, IndexUnreadable) as exc:
                    refusals.append(str(exc))
            if refusals:
                raise SliceError("\n".join(refusals))
            for line in lines:
                print(line)
            return 0
        block = _load_plan_block(paths, args.spec)
        state, done = block.link_state(), block.is_done()
    except (SliceError, IndexUnreadable, OSError) as exc:
        print(f"slice: {exc}", file=sys.stderr)
        return 2
    print(f"link: {state}")
    print(f"done: {'yes' if done else 'no'}")
    return 0


# ------------------------------------------------------------------ active


def git_lines(repo: str, *args: str) -> List[str]:
    """`git -C repo <args>`'s output lines; SliceError naming the command when it fails."""
    result = subprocess.run(
        ("git", "-C", repo, *args), capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    if result.returncode != 0:
        raise SliceError(f"git {' '.join(args)} failed: {result.stderr.strip()}")
    return result.stdout.splitlines()


def _recency(repo: str, paths: Sequence[str]) -> Dict[str, Tuple[int, int]]:
    """How recently each of `paths` changed, by git alone: `(1, 0)` uncommitted, else `(0, <commit time>)`.

    Three git processes for the whole directory, however many plan files it keeps.
    File mtimes are never read: a clone or a checkout sets them arbitrarily, so the
    same tree would pick a different plan on another machine.
    """
    toplevel, shallow = git_lines(repo, "rev-parse", "--show-toplevel", "--is-shallow-repository")
    # git prints paths from the top level, which `repo` (a project in a subdirectory) need not be.
    relative = {
        os.path.relpath(os.path.realpath(path), os.path.realpath(toplevel)).replace(os.sep, "/"): path
        for path in paths
    }
    directories = sorted({os.path.dirname(os.path.relpath(path, repo)) or "." for path in paths})
    # `-z`: paths unquoted, and a rename's destination is its own record (the source follows it).
    records = "\0".join(git_lines(repo, "status", "--porcelain", "-z", "-uall", "--", *directories)).split("\0")
    dirty, skip = set(), False
    for record in records:
        if skip or len(record) < 4:
            skip = False
            continue
        dirty.add(record[3:])
        skip = record[0] in "RC"
    keys: Dict[str, Tuple[int, int]] = {relative[name]: (1, 0) for name in relative if name in dirty}
    committed = len(keys) < len(relative)  # a branch with no commit yet has only uncommitted plans
    if committed and shallow == "true":
        raise SliceError(
            "a shallow clone cannot date its plan files, so the active plan is unknown: "
            "run `git fetch --unshallow`, or name the spec with --spec"
        )
    when = 0
    for line in git_lines(repo, "log", "--format=%x00%ct", "--name-only", "--", *directories) if committed else ():
        if line.startswith("\0"):
            when = int(line[1:])
        elif line in relative and relative[line] not in keys:
            keys[relative[line]] = (0, when)
    return {path: keys.get(path, (0, 0)) for path in paths}


def active_plan(directory: str, repo: str, spec: Optional[str] = None, display: bool = False) -> Optional[str]:
    """The active plan file of `directory`, or None (specs/per-session-task-files.md § Edge Cases, *The active plan*).

    The plan file whose spec the session recorded; failing that, the plan file with
    an open slice whose last commit is newest, an uncommitted file counting as
    newest; failing that, none. Open plans tied on the newest commit raise
    PlanTie, never a guess: a commit that wrote several, as a migration does, says
    nothing about which one the work is on. A closed plan is active only through
    the recorded spec.
    `display` adds the one reader that goes further, session-viz's plan pane: with
    no active plan, the newest open or closed plan file, a tie going to the last path.
    """
    if not os.path.isdir(directory):
        return None
    files = plan_files(directory)
    blocks = {path: _file_blocks(path, named_only=False) for path in files}
    if spec:
        target = _normalize_spec_path(spec)
        for path in files:
            if any(block.spec_path and _normalize_spec_path(block.spec_path) == target for block in blocks[path]):
                return path
    open_files = [path for path in files if any(not _is_finished(block) for block in blocks[path])]
    if len(open_files) == 1:
        return open_files[0]
    if open_files:
        recency = _recency(repo, open_files)
        newest = max(recency.values())
        tied = [path for path in open_files if recency[path] == newest]
        if len(tied) == 1:
            return tied[0]
        if not display:
            raise PlanTie(
                f"{len(tied)} open plans share the newest commit, so none is active: "
                f"{', '.join(os.path.basename(path) for path in tied)}; "
                "commit to the one being worked on, close the others, or name it with --spec"
            )
    if not display or not files:
        return None
    recency = _recency(repo, files)
    return max(files, key=lambda path: (recency[path], path))


def cmd_active(args: argparse.Namespace) -> int:
    """Print the active plan file's path, or nothing when no plan is open; exit 2 when it cannot be decided."""
    try:
        found = active_plan(args.plans, args.repo or ".", args.spec, args.display)
    except (PlanTie, SliceError, IndexUnreadable, OSError, ValueError) as exc:
        print(f"slice: {exc}", file=sys.stderr)
        return 2
    if found:
        print(found)
    return 0


# ------------------------------------------------------------------ check


def _git_changed_paths(repo: str, base: str) -> List[str]:
    result = subprocess.run(
        ("git", "-C", repo, "diff", "--name-only", f"{base}..HEAD"),
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if result.returncode != 0:
        raise SliceError(f"git diff --name-only {base}..HEAD failed: {result.stderr.strip()}")
    return [line for line in result.stdout.splitlines() if line]


def cmd_check(args: argparse.Namespace) -> int:
    """Exit 0 when the diff stayed inside the slice's surface, 1 when it did not, 2 on bad input."""
    implicit_name = os.path.splitext(os.path.basename(args.spec))[0]
    try:
        slices = resolve_slices(args.spec, implicit_name)
    except (SpecPathError, SliceError, OSError) as exc:
        print(f"slice: {exc}", file=sys.stderr)
        return 2
    row = slices.get(args.slice)
    if row is None:
        print(f"slice: no slice {args.slice} in {args.spec}", file=sys.stderr)
        return 2

    try:
        changed = _git_changed_paths(args.repo or ".", args.base)
    except SliceError as exc:
        print(f"slice: {exc}", file=sys.stderr)
        return 2

    undeclared = [path for path in changed if not any(match_path(pattern, path) for pattern in row.surface)]
    untouched = [pattern for pattern in row.surface if not any(match_path(pattern, path) for path in changed)]

    exit_code = 0
    if undeclared:
        print("undeclared: " + ", ".join(undeclared))
        exit_code = 1
    if untouched:
        print("untouched: " + ", ".join(untouched))
        exit_code = 1
    return exit_code


# --------------------------------------------------------------------- CLI


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="slice", description="Validate, list, and check the slices in a spec's § Build Order."
    )
    sub = parser.add_subparsers(dest="command", required=True)

    validate_parser = sub.add_parser("validate", help="Refuse a Build Order that cannot be built as written.")
    validate_parser.add_argument("--spec", required=True, help="path to the spec")
    validate_parser.add_argument(
        "--index",
        help="the plan file holding the spec's `## Plan:` block, tasks/plans/<feature>.md; its feature link "
        "and TDD rows are checked when it already exists; when omitted, nothing is checked",
    )

    ready_parser = sub.add_parser("ready", help="List the slices ready to dispatch right now.")
    ready_parser.add_argument("--plan", required=True, help="path to the plan file, tasks/plans/<feature>.md")
    ready_parser.add_argument("--spec", required=True, help="path to the spec")

    link_parser = sub.add_parser("link", help="Print how the plan block links its feature, and whether every slice is done.")
    where = link_parser.add_mutually_exclusive_group(required=True)
    where.add_argument("--plan", help="path to one plan file, tasks/plans/<feature>.md")
    where.add_argument("--plans", help="the plan directory, tasks/plans/: every *.md in it is read")
    link_parser.add_argument("--spec", help="path to the spec; omitted, every plan block that names a spec is listed")

    active_parser = sub.add_parser("active", help="Print the active plan file, or nothing when no plan is open; exit 2 when it cannot be decided.")
    active_parser.add_argument("--plans", default=PLANS_DIR, help="the plan directory (default: tasks/plans)")
    active_parser.add_argument("--spec", help="the spec the session recorded; its plan file is active whatever its state")
    active_parser.add_argument(
        "--display", action="store_true",
        help="with no active plan, print the closed plan file whose last commit is newest (session-viz's pane)",
    )
    active_parser.add_argument("--repo", default=None, help="the git repository the plan files belong to (default: cwd)")

    readiness_parser = sub.add_parser(
        "readiness", help="Refuse a build prompt while a decision is open or a question blocks a slice.")
    readiness_parser.add_argument("--spec", required=True, help="path to the spec")
    readiness_parser.add_argument("--unattended", action="store_true", help="the run is unattended: a review is required")

    trigger_parser = sub.add_parser(
        "review-trigger", help="Decide whether the spec needs a /spec-review; on a skip, write its `> Review: skipped` line.")
    trigger_parser.add_argument("--spec", required=True, help="path to the spec")
    trigger_parser.add_argument("--unattended", action="store_true", help="the run is unattended: a review is required")

    check_parser = sub.add_parser("check", help="Check a closed slice's diff against its declared surface.")
    check_parser.add_argument("--spec", required=True, help="path to the spec")
    check_parser.add_argument("--slice", required=True, type=int, help="slice number")
    check_parser.add_argument("--base", required=True, help="base revision to diff against")
    check_parser.add_argument("--repo", default=None, help="repository to diff (default: cwd)")

    return parser


def main(argv: Optional[Sequence[str]] = None) -> int:
    args = build_parser().parse_args(argv)
    if args.command == "validate":
        return cmd_validate(args)
    if args.command == "ready":
        return cmd_ready(args)
    if args.command == "readiness":
        return cmd_readiness(args)
    if args.command == "review-trigger":
        return cmd_review_trigger(args)
    if args.command == "link":
        return cmd_link(args)
    if args.command == "active":
        return cmd_active(args)
    return cmd_check(args)


if __name__ == "__main__":
    # `ready` prints a non-ASCII separator; a Windows console defaults to
    # cp1252 and would die on it whenever PYTHONUTF8 is not exported.
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    sys.exit(main())
