"""The lane catalogue — one markdown file per lane, read by `/go`.

A **lane** is what an agent runs next. `/go` reaches one by matching a goal in
plain words, or an issue's labels and text, against each lane's `cues:`
(specs/lane-catalogue.md). The frontmatter carries the cues and what the lane
ends with, the numbered steps carry what `/go` records, and the chain is
*derived* from the steps rather than declared beside them, so there is no
second statement to drift.

The grammar is the whole interface between prose and machine, so it is small:

* The **name is the filename stem** — `lanes/fix.md` defines `fix`.
* Frontmatter is `key: value` lines between `---` fences. Two keys, `cues`
  and `ends`, both required. The retired `routine` and `selects` keys are
  refused by name.
* A **step** is a line `N. text` at column 0, numbered from 1 without gaps,
  one line each — an indented line right after a step is refused, not
  silently dropped from the playbook.
* A step whose text opens with a backticked skill (`` `/name`` …) is a **skill
  step** unless it ends with ` — optional`; every other step is **inline**. The
  **chain** is the skill steps' names in order.
* A `## Reply` section is required — `/go` copies it as what the lane ends
  with, so an empty one would be recorded as evidence.

Loading is lazy. Nothing here runs at import; `catalogue()` reads the shipped
directory on first call and memoises. A lane that breaks a rule raises
:class:`LaneCatalogueError`, a :class:`ConfigError`, so it takes the path every
command already has for a broken configuration — and `doctor`, which loads
non-strictly, can still run and name the file.
"""

from __future__ import annotations

import functools
import os
import re
from dataclasses import dataclass
from typing import Dict, Mapping, NoReturn, Sequence, Tuple

from .config import ConfigError

__all__ = [
    "Lane",
    "LaneCatalogue",
    "LaneCatalogueError",
    "SHIPPED_LANES_DIR",
    "catalogue",
    "load_catalogue",
]

#: The directory shipped beside this package. Package data, not project
#: configuration: no project setting changes a lane.
SHIPPED_LANES_DIR = os.path.normpath(
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "lanes")
)

FRONTMATTER_KEYS = ("cues", "ends")
#: Keys the routine machinery read (specs/routine-agnostic.md D3). A lane that
#: still carries one is refused by name, so the stale line is found, not ignored.
RETIRED_KEYS = ("routine", "selects")
OPTIONAL_SUFFIX = "— optional"

_STEM_RE = re.compile(r"^[a-z][a-z-]*$")
_STEP_RE = re.compile(r"^(\d+)\. (.*\S)\s*$")
_HEAD_SKILL_RE = re.compile(r"^`(/[a-z][a-z0-9-]*)(?:[ `]|$)")
#: A non-blank line indented under a step: a wrapped step, which the grammar
#: refuses rather than truncates.
_CONTINUATION_RE = re.compile(r"^[ \t]+\S")
_CHECKBOX_RE = re.compile(r"^\s*-?\s*\[[ ~x]\]")
_REPLY_RE = re.compile(r"^## Reply\s*$", re.MULTILINE)


class LaneCatalogueError(ConfigError):
    """A shipped lane file cannot be read as a lane. Names the file."""


@dataclass(frozen=True)
class Lane:
    """One lane, exactly as its file states it."""

    name: str
    cues: str
    ends: str
    steps: Tuple[str, ...]
    chain: Tuple[str, ...]
    reply: str


@dataclass(frozen=True)
class LaneCatalogue:
    """Every lane, by name."""

    lanes: Mapping[str, Lane]

    def lane(self, name: str) -> Lane:
        """The lane called `name`, or a KeyError naming the known lanes."""
        try:
            return self.lanes[name]
        except KeyError:
            raise KeyError(
                f"no lane named {name!r}; known lanes: {', '.join(self.names)}"
            ) from None

    @property
    def names(self) -> Tuple[str, ...]:
        return tuple(sorted(self.lanes))


@functools.lru_cache(maxsize=None)
def catalogue() -> LaneCatalogue:
    """The shipped catalogue, read once. Raises LaneCatalogueError, never at import."""
    return load_catalogue(SHIPPED_LANES_DIR)


def load_catalogue(directory: str) -> LaneCatalogue:
    """Every `*.md` under `directory` as a catalogue, or the first refusal."""
    if not os.path.isdir(directory):
        raise LaneCatalogueError(f"lane catalogue: {directory} is not a directory")
    lanes: Dict[str, Lane] = {}
    for entry in sorted(os.listdir(directory)):
        if not entry.endswith(".md"):
            continue
        lane = _read_lane(os.path.join(directory, entry))
        lanes[lane.name] = lane
    if not lanes:
        raise LaneCatalogueError(f"lane catalogue: {directory} holds no lane files")
    return LaneCatalogue(lanes)


def _read_lane(path: str) -> Lane:
    name = os.path.splitext(os.path.basename(path))[0]
    refuse = _Refuser(path)
    if not _STEM_RE.match(name):
        refuse("the filename stem must match [a-z][a-z-]*")
    with open(path, "r", encoding="utf-8") as handle:
        text = handle.read().replace("\r\n", "\n")
    front, body = _split_frontmatter(text, refuse)
    steps = _steps(body, refuse)
    lane = Lane(
        name=name,
        cues=front.get("cues", ""),
        ends=front.get("ends", ""),
        steps=steps,
        chain=_chain(steps),
        reply=_reply(body, refuse),
    )
    _validate(lane, refuse)
    return lane


class _Refuser:
    """Raises LaneCatalogueError with the file already named, so rules stay one line."""

    def __init__(self, path: str) -> None:
        self.path = path

    def __call__(self, reason: str) -> NoReturn:
        raise LaneCatalogueError(f"lane catalogue: {self.path}: {reason}")


def _split_frontmatter(text: str, refuse) -> Tuple[Dict[str, str], str]:
    lines = text.split("\n")
    if not lines or lines[0].strip() != "---":
        refuse("must open with a --- frontmatter fence")
    try:
        close = lines.index("---", 1)
    except ValueError:
        refuse("frontmatter fence is never closed")
    front: Dict[str, str] = {}
    for line in lines[1:close]:
        if not line.strip():
            continue
        key, separator, value = line.partition(":")
        key = key.strip()
        if separator and key in RETIRED_KEYS:
            refuse(
                f"`{key}:` is retired — the harness decides when a lane runs, "
                "and an issue's labels are matched against `cues:`; delete the line"
            )
        if not separator or key not in FRONTMATTER_KEYS:
            refuse(
                f"unknown frontmatter line {line.strip()!r}; "
                f"keys are {', '.join(FRONTMATTER_KEYS)}"
            )
        front[key] = value.strip()
    return front, "\n".join(lines[close + 1:])


def _steps(body: str, refuse) -> Tuple[str, ...]:
    steps = []
    previous_was_step = False
    for line in body.split("\n"):
        if _CHECKBOX_RE.match(line):
            refuse(f"checkbox row {line.strip()!r} — /build dispatches every [ ] row it finds")
        if previous_was_step and _CONTINUATION_RE.match(line):
            refuse(
                f"step {len(steps)} wraps onto {line.strip()!r} — a step is one line; "
                "a wrapped tail would vanish from the playbook and the chain"
            )
        match = _STEP_RE.match(line)
        previous_was_step = bool(match)
        if not match:
            continue
        number, text = int(match.group(1)), match.group(2)
        if number != len(steps) + 1:
            refuse(f"step {number} follows step {len(steps)} — steps are numbered from 1 without gaps")
        steps.append(text)
    if not steps:
        refuse("no numbered steps")
    return tuple(steps)


def _chain(steps: Sequence[str]) -> Tuple[str, ...]:
    chain = []
    for text in steps:
        if text.rstrip().endswith(OPTIONAL_SUFFIX):
            continue
        match = _HEAD_SKILL_RE.match(text)
        if match:
            chain.append(match.group(1))
    return tuple(chain)


def _reply(body: str, refuse) -> str:
    match = _REPLY_RE.search(body)
    if not match:
        refuse("no `## Reply` section — /go records it as what the lane ends with")
    return body[match.end():].strip("\n")


def _validate(lane: Lane, refuse) -> None:
    if not lane.cues:
        refuse("`cues:` is required — a lane with no cues is reachable by no router")
    if not lane.ends:
        refuse("`ends:` is required — every lane names what it ends with")
