#!/usr/bin/env python3
"""session_recap.py — the one writer of a session-recap data repository.

specs/session-recap.md is the contract. A weekly run of `/session-recap` lists
sessions, asks Scout-tier readers to label them, and hands everything it learns
to this script, which owns every count, date and file:

  window   the run's window, from the remote's newest snapshot of the source
  ingest   light lines (project, cloud) or label lines (local) into the pending file
  deep     event pages of one session into its deep counts and route
  local    a laptop's transcripts into full lines and prompt packets
  publish  the pending files into one snapshot, every recap, one commit, one push
  analysis the weekly recommendations into analyses/<Monday>.md

The data repository holds `config.json` (only the zone), append-only
`snapshots/<source>/<to>.jsonl`, `recaps/<Monday>.md` and
`analyses/<Monday>.md`. Work in progress lives in `.pending/<source>/`, which
is gitignored. Every read of the store comes from the fetched remote branch, so
a commit that was never pushed moves nothing.

Every subcommand prints one JSON summary line on stdout. A refusal prints its
reason on stderr and exits 2.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import math
import os
import re
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
from dataclasses import dataclass, field
from typing import Dict, Iterable, List, Mapping, Optional, Sequence, Tuple
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError, available_timezones

SKILLS_DIR = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
sys.path.insert(0, os.path.join(SKILLS_DIR, "task-registry", "scripts"))
sys.path.insert(0, os.path.join(SKILLS_DIR, "eval", "scripts"))

import read_transcript  # noqa: E402
import token_cost  # noqa: E402
from registry.lanes import catalogue  # noqa: E402
from registry.redaction import MASK, Redactor  # noqa: E402

SCHEMA = 1
SOURCE_RE = re.compile(r"[a-z0-9][a-z0-9-]{0,39}")
FILE_SAFE_ID = re.compile(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,127}")
KINDS = ("project", "cloud", "local")
SETTLE = dt.timedelta(minutes=60)
WEEK = dt.timedelta(days=7)
PENDING = ".pending"
GITHUB_API = "https://api.github.com"
PUSH_ATTEMPTS = 3
REQUEST_MAX = 200
PACKET_MAX = 8192
DEEP_CANDIDATES = 10

GOAL_CATEGORIES = ("feature", "fix", "refactor", "docs", "planning", "research", "review", "ops", "other")
OUTCOMES = ("done", "partial", "abandoned", "blocked", "unclear")
FRICTION = ("slow-tests", "permission-prompts", "tool-errors", "context-limit", "wrong-lane",
            "skill-instructions", "review-loop", "environment", "auth-or-network", "other")
FRICTION_MAX = 5
LABEL_FIELDS = ("request", "goal_category", "lane_inferred", "outcome", "corrections", "friction")
COMPUTED_FIELDS = ("session_id", "thread_title", "repo", "branch", "model", "started_at",
                   "last_activity_at", "cost_usd", "tokens")
NULLABLE_COMPUTED = ("repo", "branch")
TOKEN_KEYS = ("input", "output", "cache_read", "cache_write")
DEEP_FIELDS = ("skills", "subagents_by_type", "tool_calls", "route_source", "lane_actual", "lane_candidates")
SESSION_SPAN_MAX = dt.timedelta(days=365)   # a longer one is a mis-copied year


class Refusal(Exception):
    """A run that cannot go on: reported on stderr, exit 2."""


# --- time ---------------------------------------------------------------------

def now() -> dt.datetime:
    fixed = os.environ.get("SESSION_RECAP_NOW")
    if fixed:
        value = parse_instant(fixed)
        if value is None:
            raise Refusal(f"SESSION_RECAP_NOW is not an ISO 8601 instant: {fixed}")
        return value
    return dt.datetime.now(dt.timezone.utc)


parse_instant = read_transcript.parse_instant


def utc_iso(value: dt.datetime) -> str:
    return value.astimezone(dt.timezone.utc).isoformat().replace("+00:00", "Z")


def zone(name: str) -> ZoneInfo:
    try:
        return ZoneInfo(name)
    except (ZoneInfoNotFoundError, ValueError):
        if not available_timezones():
            # Windows CPython ships no IANA database; zoneinfo reads it from
            # the tzdata package, so every name looks unknown without it.
            raise Refusal(f"no time zone database to read {name} from — "
                          "install it with `python -m pip install tzdata`")
        raise Refusal(f"unknown time zone: {name}")


def monday_of(instant: dt.datetime, tz: ZoneInfo) -> dt.date:
    local = instant.astimezone(tz).date()
    return local - dt.timedelta(days=local.weekday())


def local_midnight(day: dt.date, tz: ZoneInfo) -> dt.datetime:
    return dt.datetime(day.year, day.month, day.day, tzinfo=tz)


def week_before(end: dt.datetime, tz: ZoneInfo) -> str:
    """The Monday of the last week a window ending at `end` (a local Monday 00:00) holds,
    counted in local days so a DST change cannot shift it."""
    return (monday_of(end, tz) - WEEK).isoformat()


def settled_to(current: dt.datetime, tz: ZoneInfo) -> dt.datetime:
    """The most recent local Monday 00:00 that is at least 60 minutes ago."""
    return local_midnight(monday_of(current - SETTLE, tz), tz)


def is_monday(text: object) -> bool:
    if not isinstance(text, str) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", text):
        return False
    try:
        return dt.date.fromisoformat(text).weekday() == 0
    except ValueError:
        return False


# --- the scrub ----------------------------------------------------------------

_REDACTOR = Redactor()
_WHITESPACE = re.compile(r"\s+")
_TOKENS = (
    re.compile(r"(?<![A-Za-z0-9_-])(?:ghp_|gho_|github_pat_|sk-)[A-Za-z0-9_-]{20,}"),
    re.compile(r"(?<![A-Za-z0-9])(?:AKIA|ASIA)[A-Z0-9]{16}(?![A-Za-z0-9])"),
    re.compile(r"(?<![A-Za-z0-9_-])xox[bp]-[A-Za-z0-9-]+"),
)
_ASSIGNMENT = re.compile(r"\b([A-Za-z_][A-Za-z0-9_]*(?:_KEY|_TOKEN|_SECRET))=\S*", re.IGNORECASE)
_HOME_PATHS = (
    re.compile(r"(?<![\w.~-])/(?:Users|home)/[^/\s]+"),
    re.compile(r"(?<![\w.~-])/root(?![\w.-])"),
)


def scrub(text: str) -> str:
    """The one scrub every stored string passes (§ Data models)."""
    out = _WHITESPACE.sub(" ", text).strip()
    out = _REDACTOR.scrub(out)
    for pattern in _TOKENS:
        out = pattern.sub(MASK, out)
    out = _ASSIGNMENT.sub(lambda m: f"{m.group(1)}={MASK}", out)
    for pattern in _HOME_PATHS:
        out = pattern.sub("~", out)
    return out


def scrub_value(value: object) -> object:
    """Every string inside `value`, keys included, scrubbed."""
    if isinstance(value, str):
        return scrub(value)
    if isinstance(value, list):
        return [scrub_value(v) for v in value]
    if isinstance(value, dict):
        return {scrub(str(k)): scrub_value(v) for k, v in value.items()}
    return value


# --- the data repository ------------------------------------------------------

def _text(output: bytes) -> str:
    """git's output as text mode would read it: UTF-8, CR LF as LF. A byte that
    is not UTF-8 refuses, rather than being rewritten into the store as U+FFFD."""
    try:
        return output.decode("utf-8").replace("\r\n", "\n")
    except UnicodeDecodeError as exc:
        raise Refusal(f"git printed text that is not UTF-8 — {exc}") from exc


def git(data: str, *args: str, check: bool = True, input_text: Optional[str] = None,
        env: Optional[Mapping[str, str]] = None) -> subprocess.CompletedProcess:
    # Bytes on the pipe: a text-mode stdin turns each \n into \r\n on Windows,
    # so a blob written there would differ from the same blob written elsewhere.
    raw = subprocess.run(["git", "-C", data, *args], capture_output=True,
                         input=None if input_text is None else input_text.encode("utf-8"),
                         env={**os.environ, **env} if env else None)
    proc = subprocess.CompletedProcess(raw.args, raw.returncode, _text(raw.stdout), _text(raw.stderr))
    if check and proc.returncode != 0:
        raise Refusal(f"git {' '.join(args)} failed: {proc.stderr.strip() or proc.stdout.strip()}")
    return proc


@dataclass
class Store:
    """The data repository as the fetched remote branch shows it."""

    data: str
    branch: str
    files: Dict[str, str] = field(default_factory=dict)
    names: Tuple[str, ...] = ()     # every path on the remote branch

    @property
    def ref(self) -> str:
        return f"refs/remotes/origin/{self.branch}"

    def config_tz(self) -> Optional[str]:
        text = self.files.get("config.json")
        if text is None:
            return None
        try:
            tz = json.loads(text).get("tz")
        except (ValueError, AttributeError):
            raise Refusal("config.json on the remote is not a JSON object with a tz")
        if not isinstance(tz, str):
            raise Refusal("config.json on the remote has no tz")
        return tz

    def snapshots(self) -> List["Snapshot"]:
        return sorted((parse_snapshot(path, text) for path, text in self.files.items()
                       if path.startswith("snapshots/") and path.endswith(".jsonl")),
                      key=lambda s: (s.to, s.source))

    def source_snapshots(self, source: str) -> List["Snapshot"]:
        return [s for s in self.snapshots() if s.source == source]

    def analysis_headers(self) -> Dict[str, Dict[str, str]]:
        headers = {}
        for path, text in self.files.items():
            match = re.fullmatch(r"analyses/(\d{4}-\d{2}-\d{2})\.md", path)
            if match:
                headers[match.group(1)] = front_matter(text)
        return headers


def checkout(data: str) -> str:
    """The branch of a data checkout, refusing a directory that is not one."""
    if not os.path.isdir(data):
        raise Refusal(f"--data is not a directory: {data}")
    top = git(data, "rev-parse", "--show-toplevel", check=False)
    if top.returncode != 0 or os.path.realpath(top.stdout.strip()) != os.path.realpath(data):
        raise Refusal(f"--data is not a git checkout: {data}")
    branch = git(data, "symbolic-ref", "--short", "HEAD", check=False)
    if branch.returncode != 0:
        raise Refusal(f"--data has a detached HEAD: {data}")
    return branch.stdout.strip()


def fetch_store(data: str) -> Store:
    branch = checkout(data)
    git(data, "fetch", "--quiet", "origin")
    store = Store(data, branch)
    if git(data, "rev-parse", "--verify", "--quiet", store.ref, check=False).returncode != 0:
        return store    # the remote has no commit on this branch yet
    store.names = tuple(filter(None, git(data, "ls-tree", "-r", "--name-only", "-z", store.ref).stdout.split("\0")))
    for name in store.names:
        if name.startswith(("snapshots/", "analyses/")) or name in ("config.json", ".gitignore"):
            store.files[name] = git(data, "show", f"{store.ref}:{name}").stdout
    return store


def front_matter(text: str) -> Dict[str, str]:
    match = re.match(r"---\n(.*?)\n---\n", text, re.DOTALL)
    if not match:
        return {}
    pairs = (line.split(":", 1) for line in match.group(1).splitlines() if ":" in line)
    return {k.strip(): v.strip() for k, v in pairs}


# --- snapshots ----------------------------------------------------------------

@dataclass
class Snapshot:
    path: str
    run: dict
    sessions: List[dict]

    @property
    def source(self) -> str:
        return self.run["source"]

    @property
    def to(self) -> dt.datetime:
        return parse_instant(self.run["to"])

    @property
    def start(self) -> dt.datetime:
        return parse_instant(self.run["from"])


def parse_snapshot(path: str, text: str) -> Snapshot:
    lines = []
    for n, raw in enumerate(text.splitlines(), 1):
        if not raw.strip():
            continue
        try:
            line = json.loads(raw)
        except ValueError:
            raise Refusal(f"{path}:{n}: not JSON")
        if not isinstance(line, dict) or line.get("schema") != SCHEMA:
            raise Refusal(f"{path}:{n}: unknown schema {line.get('schema') if isinstance(line, dict) else None!r}")
        lines.append(line)
    if not lines or lines[0].get("kind") != "run" or parse_instant(lines[0].get("to")) is None \
            or parse_instant(lines[0].get("from")) is None:
        raise Refusal(f"{path}: the first line is not a run line")
    return Snapshot(path, lines[0], lines[1:])


# --- window cost --------------------------------------------------------------

@dataclass(frozen=True)
class Observation:
    """One session line, placed in time by the `to` of its snapshot."""

    to: dt.datetime
    source: str
    line: dict

    @property
    def cost(self) -> Optional[float]:
        return self.line.get("cost_usd")

    @property
    def basis(self) -> Optional[str]:
        return self.line.get("cost_basis")


def observations(snapshots: Iterable[Snapshot]) -> Dict[str, List[Observation]]:
    by_session: Dict[str, List[Observation]] = {}
    for snap in snapshots:
        for line in snap.sessions:
            by_session.setdefault(line["session_id"], []).append(Observation(snap.to, snap.source, line))
    return by_session


def previous(history: Sequence[Observation], obs: Observation) -> Optional[Observation]:
    """The session's line from an earlier week with the same cost basis that counts
    against this one: the newest such snapshot's, the greatest cost at a shared `to`.

    A line from the same week is never earlier, whichever snapshot holds it: a
    source that catches up late re-reports the week, it does not follow it."""
    week = obs.line.get("week")
    earlier = [o for o in history if o.to < obs.to and o.basis == obs.basis and o.cost is not None
               and o.line.get("week") is not None and week is not None and o.line["week"] < week]
    if not earlier:
        return None
    newest = max(o.to for o in earlier)
    return max((o for o in earlier if o.to == newest), key=lambda o: o.cost)


def window_cost(history: Sequence[Observation], obs: Observation) -> Optional[float]:
    """The session's spend since its previous line; None for an unpriced line."""
    if obs.cost is None:
        return None
    prior = previous(history, obs)
    return round(obs.cost - (prior.cost if prior else 0.0), 6)


def window_tokens(history: Sequence[Observation], obs: Observation) -> Dict[str, int]:
    prior = previous(history, obs)
    tokens = obs.line.get("tokens") or {}
    before = prior.line.get("tokens") or {} if prior else {}
    return {k: tokens.get(k, 0) - before.get(k, 0) for k in TOKEN_KEYS}


# --- lanes and routes ---------------------------------------------------------

def runnable_lanes() -> Dict[str, Tuple[str, ...]]:
    """Runnable lane name -> chain of skill names without the slash; `none` left out."""
    lanes = catalogue()
    return {name: tuple(step.lstrip("/") for step in lanes.lane(name).chain)
            for name in lanes.names if name != "none"}


def route(skills: Sequence[str], go_lane: Optional[str] = None) -> Dict[str, object]:
    """§ Route source: the first match wins."""
    if go_lane is not None:
        return {"route_source": "go", "lane_actual": go_lane, "lane_candidates": None}
    if not skills:
        return {"route_source": "none", "lane_actual": None, "lane_candidates": None}
    first = skills[0]
    lanes = runnable_lanes()
    if first == "build":
        holders = sorted(n for n, chain in lanes.items() if "build" in chain)
        return {"route_source": "ambiguous", "lane_actual": None, "lane_candidates": holders}
    starters = sorted(n for n, chain in lanes.items() if chain and chain[0] == first)
    if len(starters) == 1:
        return {"route_source": "direct-skill", "lane_actual": starters[0], "lane_candidates": None}
    if starters:
        return {"route_source": "ambiguous", "lane_actual": None, "lane_candidates": starters}
    return {"route_source": "unrouted", "lane_actual": None, "lane_candidates": None}


UNKNOWN_ROUTE = {"route_source": "unknown", "lane_actual": None, "lane_candidates": None}


def skill_name(raw: str) -> str:
    """A skill without its plugin prefix or slash: `<plugin>:debug` and `/debug` are `debug`."""
    return raw.strip().lstrip("/").split(":")[-1]


# --- the pending files --------------------------------------------------------

@dataclass
class Pending:
    data: str
    source: str

    @property
    def dir(self) -> str:
        return os.path.join(self.data, PENDING, self.source)

    def path(self, name: str) -> str:
        return os.path.join(self.dir, name)

    def run(self) -> dict:
        try:
            with open(self.path("run.json"), encoding="utf-8") as fh:
                return json.load(fh)
        except FileNotFoundError:
            raise Refusal(f"no window for source {self.source}: run `window` first")

    def save_run(self, run: dict) -> None:
        write_json(self.path("run.json"), run)

    def light(self) -> Dict[str, dict]:
        path = self.path("light.jsonl")
        if not os.path.exists(path):
            return {}
        with open(path, encoding="utf-8") as fh:
            lines = [json.loads(line) for line in fh if line.strip()]
        return {line["session_id"]: line for line in lines}

    def has_light(self) -> bool:
        return os.path.exists(self.path("light.jsonl"))

    def save_light(self, lines: Mapping[str, dict]) -> None:
        os.makedirs(self.dir, exist_ok=True)
        with open(self.path("light.jsonl"), "w", encoding="utf-8", newline="\n") as fh:
            for sid in sorted(lines):
                fh.write(dumps(lines[sid]) + "\n")

    def deep(self) -> Dict[str, dict]:
        found = {}
        if os.path.isdir(self.dir):
            for name in sorted(os.listdir(self.dir)):
                if name.startswith("deep-") and name.endswith(".json"):
                    with open(os.path.join(self.dir, name), encoding="utf-8") as fh:
                        counts = json.load(fh)
                    found[counts["session_id"]] = counts
        return found

    def deep_path(self, session: str) -> str:
        return self.path(f"deep-{file_id(session)}.json")


def file_id(session: str) -> str:
    if not FILE_SAFE_ID.fullmatch(session):
        raise Refusal(f"session id is not a plain name: {session!r}")
    return session


def dumps(value: object) -> str:
    return json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(",", ": "))


def write_json(path: str, value: object) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(dumps(value) + "\n")


def window_of(run: dict) -> Tuple[dt.datetime, dt.datetime, ZoneInfo]:
    return parse_instant(run["from"]), parse_instant(run["to"]), zone(run["tz"])


def week_of(instant: dt.datetime, run: dict) -> str:
    """The local Monday of an instant's week, the window's last week for one at or after `to`."""
    _, end, tz = window_of(run)
    return week_before(end, tz) if instant >= end else monday_of(instant, tz).isoformat()


# --- window -------------------------------------------------------------------

def newest_run_line(store: Store, source: str) -> Optional[dict]:
    snaps = store.source_snapshots(source)
    return snaps[-1].run if snaps else None


def cmd_window(args: argparse.Namespace) -> dict:
    source = check_source(args.source)
    store = fetch_store(args.data)
    remote_tz = store.config_tz()
    if remote_tz is None and not args.tz:
        raise Refusal("the data repository has no config.json yet: pass --tz on the first run")
    if remote_tz is not None and args.tz and args.tz != remote_tz:
        raise Refusal(f"--tz {args.tz} differs from config.json's {remote_tz}")
    tz_name = remote_tz or args.tz
    tz = zone(tz_name)
    newest = newest_run_line(store, source)
    if newest is not None and newest.get("source_kind") != args.kind:
        raise Refusal(f"--kind {args.kind} differs from source {source}'s {newest.get('source_kind')}")
    end = settled_to(now(), tz)
    start = parse_instant(newest["to"]) if newest else local_midnight(end.date() - WEEK, tz)
    pending = Pending(args.data, source)
    shutil.rmtree(pending.dir, ignore_errors=True)
    os.makedirs(pending.dir)
    pending.save_run({"source": source, "source_kind": args.kind, "tz": tz_name,
                      "from": start.isoformat(), "to": end.isoformat(), "refused": 0, "invalid_labels": 0})
    return {"from": start.isoformat(), "to": end.isoformat(), "empty": start >= end}


def check_source(source: str) -> str:
    if not SOURCE_RE.fullmatch(source or ""):
        raise Refusal(f"--source is not a slug ([a-z0-9][a-z0-9-]{{0,39}}): {source!r}")
    return source


# --- ingest -------------------------------------------------------------------

class LineRefused(Exception):
    pass


def _is_count(value: object) -> bool:
    return isinstance(value, int) and not isinstance(value, bool) and value >= 0


def _is_cost(value: object) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value) and value >= 0


def validate_labels(raw: Mapping[str, object], lanes: Iterable[str]) -> Tuple[dict, int]:
    """The judged fields, each held to § Labels; an out-of-range value is null and counted."""
    labels, invalid = {}, 0

    def take(name: str, ok: bool, value: object) -> None:
        nonlocal invalid
        if raw.get(name) is None:
            labels[name] = None
        elif ok:
            labels[name] = value
        else:
            labels[name] = None
            invalid += 1

    request = raw.get("request")
    take("request", isinstance(request, str), scrub(request)[:REQUEST_MAX] if isinstance(request, str) else None)
    take("goal_category", raw.get("goal_category") in GOAL_CATEGORIES, raw.get("goal_category"))
    take("lane_inferred", raw.get("lane_inferred") in set(lanes), raw.get("lane_inferred"))
    take("outcome", raw.get("outcome") in OUTCOMES, raw.get("outcome"))
    take("corrections", _is_count(raw.get("corrections")), raw.get("corrections"))
    friction = raw.get("friction")
    friction_ok = (isinstance(friction, list) and len(friction) <= FRICTION_MAX
                   and len(set(map(str, friction))) == len(friction)
                   and all(isinstance(f, str) and f in FRICTION for f in friction))
    take("friction", friction_ok, friction)
    return labels, invalid


def validate_light(raw: object, run: dict) -> dict:
    """A light line as § Snapshots defines it, or LineRefused naming what is wrong."""
    if not isinstance(raw, dict):
        raise LineRefused("not a JSON object")
    start, end, _ = window_of(run)
    for name in COMPUTED_FIELDS:
        if name not in raw and name not in NULLABLE_COMPUTED:
            raise LineRefused(f"missing {name}")
    for name in ("session_id", "thread_title", "model"):
        if not isinstance(raw[name], str) or not raw[name].strip():
            raise LineRefused(f"{name} is not a non-empty string")
    for name in NULLABLE_COMPUTED:
        if raw.get(name) is not None and not isinstance(raw[name], str):
            raise LineRefused(f"{name} is not a string or null")
    started, active = parse_instant(raw["started_at"]), parse_instant(raw["last_activity_at"])
    if started is None or active is None:
        raise LineRefused("started_at or last_activity_at is not an ISO 8601 instant")
    if started > active:
        raise LineRefused("started_at is after last_activity_at")
    if active > now():
        raise LineRefused("last_activity_at is in the future")
    if active - started > SESSION_SPAN_MAX:
        raise LineRefused("started_at is more than a year before last_activity_at")
    if active < start:
        raise LineRefused("last active before the window's from")
    if started >= end:
        raise LineRefused("started at or after the window's to")
    if not _is_cost(raw["cost_usd"]):
        raise LineRefused("cost_usd is not a number at least 0")
    tokens = raw["tokens"]
    if not isinstance(tokens, dict) or not all(_is_count(tokens.get(k)) for k in TOKEN_KEYS):
        raise LineRefused("tokens is not {input, output, cache_read, cache_write} of counts at least 0")
    line = {name: raw.get(name) for name in COMPUTED_FIELDS}
    line["tokens"] = {k: tokens[k] for k in TOKEN_KEYS}
    line["started_at"], line["last_activity_at"] = utc_iso(started), utc_iso(active)
    return line


def read_jsonl(path: str) -> List[Tuple[int, object]]:
    try:
        with open(path, encoding="utf-8") as fh:
            raw_lines = fh.read().splitlines()
    except OSError as exc:
        raise Refusal(f"cannot read --in {path}: {exc.strerror}")
    out = []
    for n, text in enumerate(raw_lines, 1):
        if not text.strip():
            continue
        try:
            out.append((n, json.loads(text)))
        except ValueError:
            out.append((n, None))
    return out


def cmd_ingest(args: argparse.Namespace) -> dict:
    source = check_source(args.source)
    checkout(args.data)
    pending = Pending(args.data, source)
    run = pending.run()
    lanes = runnable_lanes()
    lines = pending.light()
    refused: List[str] = []
    # A session refused here and stored by a later ingest of this run is not counted as refused.
    refused_ids, unnamed = set(run.get("refused_ids", [])), run.get("refused_unnamed", 0)
    invalid = stored = 0
    for n, raw in read_jsonl(args.input):
        sid = raw.get("session_id") if isinstance(raw, dict) and isinstance(raw.get("session_id"), str) else None
        try:
            if run["source_kind"] == "local":
                sid, labels, bad = label_line(raw, lines, lanes)
                lines[sid].update(labels)
            else:
                line = validate_light(raw, run)
                labels, bad = validate_labels(raw, lanes)
                line = scrub_value(line)
                line.update(labels)
                line.update({"schema": SCHEMA, "kind": "session", "source": source,
                             "week": week_of(parse_instant(line["last_activity_at"]), run),
                             "cost_basis": "list", **UNKNOWN_ROUTE})
                sid = line["session_id"]
                lines[sid] = line
        except LineRefused as exc:
            refused.append(f"{scrub(sid) if sid is not None else f'line {n}'}: {exc}")
            if sid is None:
                unnamed += 1
            else:
                refused_ids.add(scrub(sid))
            continue
        refused_ids.discard(sid)
        invalid += bad
        stored += 1
    pending.save_light(lines)
    run["refused_ids"], run["refused_unnamed"] = sorted(refused_ids), unnamed
    run["refused"] = len(refused_ids) + unnamed
    run["invalid_labels"] = run.get("invalid_labels", 0) + invalid
    pending.save_run(run)
    candidates = [] if run["source_kind"] == "local" else deep_candidates(args.data, run, lines)
    return {"stored": stored, "refused": refused, "invalid_labels": invalid, "deep_candidates": candidates}


def label_line(raw: object, lines: Mapping[str, dict], lanes: Iterable[str]) -> Tuple[str, dict, int]:
    """A local label line: its session id, which `local` must have written, and its judged fields."""
    if not isinstance(raw, dict) or not isinstance(raw.get("session_id"), str):
        raise LineRefused("missing session_id")
    sid = raw["session_id"]
    if sid not in lines:
        raise LineRefused("no line from `local` for this session")
    labels, bad = validate_labels(raw, lanes)
    return sid, labels, bad


def deep_candidates(data: str, run: dict, lines: Mapping[str, dict]) -> List[str]:
    """Up to ten sessions, costliest window cost first."""
    store = fetch_store(data)
    history = observations(store.snapshots())
    end = parse_instant(run["to"])
    costs = []
    for sid, line in lines.items():
        obs = Observation(end, run["source"], line)
        costs.append((window_cost(history.get(sid, []), obs) or 0.0, sid))
    costs.sort(key=lambda c: (-c[0], c[1]))
    return [sid for _, sid in costs[:DEEP_CANDIDATES]]


# --- deep ---------------------------------------------------------------------

AGENT_TOOLS = ("Agent", "Task")
SKILL_FILE = re.compile(r"(?:^|[/\\])skills[/\\]([a-z0-9][a-z0-9-]*)[/\\]SKILL\.md$")
DEFAULT_SUBAGENT = "general-purpose"


@dataclass
class Counts:
    """Skills in first-use order, sub-agent types and tool calls, all within the window."""

    skills: List[str] = field(default_factory=list)
    subagents_by_type: Dict[str, int] = field(default_factory=dict)
    tool_calls: Dict[str, int] = field(default_factory=dict)

    def skill(self, raw: str) -> None:
        name = scrub(skill_name(raw))
        if name and name not in self.skills:
            self.skills.append(name)

    def tool_use(self, name: str, tool_input: Mapping[str, object]) -> None:
        name = scrub(name)
        self.tool_calls[name] = self.tool_calls.get(name, 0) + 1
        if name == "Skill" and isinstance(tool_input.get("skill"), str):
            self.skill(tool_input["skill"])
        if name == "Read" and isinstance(tool_input.get("file_path"), str):
            opened = SKILL_FILE.search(tool_input["file_path"])
            if opened:     # a session that follows a skill by reading its file
                self.skill(opened.group(1))
        if name in AGENT_TOOLS:
            kind = tool_input.get("subagent_type")
            kind = scrub(kind) if isinstance(kind, str) and kind.strip() else DEFAULT_SUBAGENT
            self.subagents_by_type[kind] = self.subagents_by_type.get(kind, 0) + 1

    def fields(self, go_lane: Optional[str] = None) -> dict:
        return {"skills": list(self.skills), "subagents_by_type": dict(sorted(self.subagents_by_type.items())),
                "tool_calls": dict(sorted(self.tool_calls.items())), **route(self.skills, go_lane)}


ENVELOPE_OPEN = re.compile(r'\A\s*<other-session nonce="([0-9a-f]+)"[^>]*>')


def unwrap_envelope(text: str) -> str:
    """The JSON inside the harness's untrusted-data envelope; text with no envelope as it is.

    Only the closing tag that carries the opening tag's nonce ends the block, and
    the JSON starts at the first line that opens an object or a list."""
    opened = ENVELOPE_OPEN.match(text)
    if opened is None:
        return text
    close = f'</other-session nonce="{opened.group(1)}">'
    end = text.rfind(close)
    if end < opened.end():
        raise ValueError("the data envelope has no closing tag with its nonce")
    lines = text[opened.end():end].splitlines()
    for n, line in enumerate(lines):
        if line.lstrip().startswith(("{", "[")):
            return "\n".join(lines[n:])
    raise ValueError("the data envelope holds no JSON")


def page_events(path: str) -> List[dict]:
    """The events of one page the event-log tool returned, as the harness saved it.

    The page is `{"ccr": {"data": [...]}}` (or `{"data": [...]}`). The harness
    saves it inside an untrusted-data envelope (`<other-session nonce="N" ...>`,
    a note, the JSON, `</other-session nonce="N">`), sometimes also as content
    blocks, `[{"type": "text", "text": "<page>"}]`; both are unwrapped first."""
    try:
        with open(path, encoding="utf-8") as fh:
            text = fh.read()
    except (OSError, ValueError) as exc:
        raise Refusal(f"cannot parse event page {path}: {exc}")
    try:
        value = json.loads(unwrap_envelope(text))
    except ValueError as exc:
        raise Refusal(f"cannot parse event page {path}: {exc}")
    if isinstance(value, list) and value and all(isinstance(b, dict) and b.get("type") == "text" for b in value):
        try:
            value = json.loads(unwrap_envelope("".join(b.get("text", "") for b in value)))
        except ValueError as exc:
            raise Refusal(f"cannot parse event page {path}: its text is not JSON ({exc})")
    if isinstance(value, dict) and isinstance(value.get("ccr"), dict):
        value = value["ccr"]
    events = value.get("data") if isinstance(value, dict) else None
    if not isinstance(events, list) or not all(isinstance(e, dict) for e in events):
        raise Refusal(f"cannot parse event page {path}: no list of events under data")
    return events


def event_message(event: Mapping[str, object]) -> Optional[dict]:
    """The API message an assistant event carries, or None for any other event."""
    body = event.get("assistant")
    if not isinstance(body, dict):
        return None
    for holder in (body, body.get("internal_anthropic_catchall")):
        if isinstance(holder, dict) and isinstance(holder.get("message"), dict):
            return holder["message"]
    return None


def count_events(pages: Sequence[str], start: dt.datetime, end: dt.datetime) -> Counts:
    """Tool uses of assistant events at or after `start` and before `end`, each counted once."""
    events = []
    for path in pages:
        for event in page_events(path):
            message = event_message(event)
            if message is None:
                continue
            at = parse_instant(event.get("created_at"))
            if at is None:
                raise Refusal(f"cannot parse event page {path}: an assistant event has no created_at")
            if start <= at < end:
                events.append((at, message))
    events.sort(key=lambda e: e[0])
    counts, seen = Counts(), set()
    for _, message in events:
        content = message.get("content")
        for block in content if isinstance(content, list) else ():
            if not isinstance(block, dict) or block.get("type") != "tool_use" or block.get("id") in seen:
                continue
            seen.add(block.get("id"))
            tool_input = block.get("input") if isinstance(block.get("input"), dict) else {}
            counts.tool_use(str(block.get("name")), tool_input)
    return counts


def cmd_deep(args: argparse.Namespace) -> dict:
    source = check_source(args.source)
    checkout(args.data)
    pending = Pending(args.data, source)
    run = pending.run()
    if args.session not in pending.light():
        raise Refusal(f"session {args.session} has no light line: ingest it first")
    if args.inline < 0:
        raise Refusal(f"--inline is a count of pages, at least 0: {args.inline}")
    start, end, _ = window_of(run)
    fields = count_events(args.pages, start, end).fields()
    if args.inline:
        fields["pages_inline"] = args.inline
    write_json(pending.deep_path(args.session), {"session_id": args.session, **fields})
    return {"session": args.session, "skills": len(fields["skills"]),
            "tool_calls": sum(fields["tool_calls"].values()), "route_source": fields["route_source"]}


# --- local --------------------------------------------------------------------

ROUTE_LINE = re.compile(r"\[ROUTE\] lane=([a-z][a-z-]*)")
TITLE_MAX = 80


def transcripts(root: str) -> List["read_transcript.Session"]:
    try:
        return read_transcript.iter_sessions(root)
    except read_transcript.TranscriptError as exc:
        raise Refusal(str(exc))


def parse_files(session: "read_transcript.Session") -> List["read_transcript.Transcript"]:
    """The main loop and each sub-agent file, parsed; a file the reader cannot read names itself."""
    try:
        return [read_transcript.parse_transcript(session.path, is_subagent=False),
                *(read_transcript.parse_transcript(p, is_subagent=True) for p in session.subagent_paths)]
    except read_transcript.TranscriptError as exc:
        raise Refusal(str(exc))


def estimated_cost(files: Sequence["read_transcript.Transcript"]) -> Tuple[Optional[float], Dict[str, Dict[str, int]]]:
    """(USD or None when a model has no price, usage per model) over a session's files."""
    usage = read_transcript.merge_usage(t.usage_by_model for t in files)
    usd, _ = token_cost.estimate(usage)
    return (round(usd, 6) if usd is not None else None), usage


def _in(window: Tuple[dt.datetime, dt.datetime], ts: Optional[str]) -> bool:
    at = parse_instant(ts)
    return at is not None and window[0] <= at < window[1]


def local_line(session: "read_transcript.Session", files: Sequence["read_transcript.Transcript"],
               run: dict) -> Tuple[dict, List[str]]:
    """A full line for one local session and its prompts in the window."""
    parent = files[0]
    start, end, _ = window_of(run)
    window = (start, end)
    timeline: List[Tuple[str, int, str, object]] = []
    for t in files:
        timeline += [(u.timestamp, 1, "tool", u) for u in t.tool_uses if _in(window, u.timestamp)]
    timeline += [(c.timestamp, 0, "command", c) for c in parent.slash_commands if _in(window, c.timestamp)]
    counts = Counts()
    for _, _, kind, item in sorted(timeline, key=lambda e: (parse_instant(e[0]), e[1])):
        if kind == "command":
            counts.skill(item.text)
        else:
            counts.tool_use(item.name, item.input)
    go_lane = next((m.group(1) for u in parent.assistant_texts if _in(window, u.timestamp)
                    for m in [ROUTE_LINE.search(u.text)] if m), None)
    usd, usage = estimated_cost(files)
    tokens = {"input": 0, "output": 0, "cache_read": 0, "cache_write": 0}
    for per_class in usage.values():
        tokens["input"] += per_class["input"]
        tokens["output"] += per_class["output"]
        tokens["cache_read"] += per_class["cache_read"]
        tokens["cache_write"] += per_class["cache_write_5m"] + per_class["cache_write_1h"]
    by_output = sorted(parent.usage_by_model.items(), key=lambda kv: (-kv[1]["output"], kv[0]))
    cwd = read_transcript.session_cwd(session.path)
    cwd = scrub(cwd) if cwd else None    # a session started in a home directory keeps no user name
    first_prompt = next((scrub(p.text) for p in parent.prompts if p.text.strip()), "")
    last_active = parse_instant(parent.last_timestamp)
    line = {
        "session_id": parent.session_id,
        "thread_title": first_prompt[:TITLE_MAX] or parent.session_id,
        "repo": os.path.basename(cwd.replace("\\", "/").rstrip("/")) if cwd else None,
        "branch": read_transcript.session_git_branch(session.path),
        "model": by_output[0][0] if by_output else "unknown",
        "started_at": utc_iso(parse_instant(parent.first_timestamp)),
        "last_activity_at": utc_iso(last_active),
        "cost_usd": usd,
        "cost_basis": "estimate" if usd is not None else "unpriced",
        "tokens": tokens,
        **{name: None for name in LABEL_FIELDS},
        **counts.fields(go_lane),
    }
    line = scrub_value(line)
    line.update({"schema": SCHEMA, "kind": "session", "source": run["source"], "week": week_of(last_active, run)})
    return line, [p.text for p in parent.prompts if _in(window, p.timestamp)]


def packet(session_id: str, prompts: Sequence[str]) -> str:
    """The session's scrubbed prompts in the window, cut to PACKET_MAX bytes."""
    text = f"# Session {session_id}\n\n" + "".join(f"- {scrub(p)}\n" for p in prompts)
    return text.encode("utf-8")[:PACKET_MAX].decode("utf-8", errors="ignore")


def active(t: "read_transcript.Transcript", start: dt.datetime, end: dt.datetime) -> bool:
    first, last = parse_instant(t.first_timestamp), parse_instant(t.last_timestamp)
    return first is not None and last is not None and first < end and last >= start


def cmd_local(args: argparse.Namespace) -> dict:
    source = check_source(args.source)
    checkout(args.data)
    pending = Pending(args.data, source)
    run = pending.run()
    if run["source_kind"] != "local":
        raise Refusal(f"source {source} is a {run['source_kind']} source: `local` reads only a local one")
    start, end, _ = window_of(run)
    lines = {}
    os.makedirs(pending.path("packets"), exist_ok=True)
    for session in transcripts(args.root):
        files = parse_files(session)
        if not active(files[0], start, end):
            continue
        line, prompts = local_line(session, files, run)
        lines[line["session_id"]] = line
        with open(pending.path(f"packets/{file_id(line['session_id'])}.md"), "w", encoding="utf-8", newline="\n") as fh:
            fh.write(packet(line["session_id"], prompts))
    pending.save_light(lines)
    return {"sessions": len(lines), "packets": len(lines)}


# --- recaps -------------------------------------------------------------------

SCHEDULED_NOTE = "Sessions that scheduled tasks start are not listed by any source, so no recap holds them."
TOP_COSTLY = 10
TOP_FRICTION = 3


def code(value: object) -> str:
    """An inline code span its own text cannot close, safe inside a table cell."""
    if value is None or value == "":
        return "—"
    text = " ".join(str(value).split())
    run = max((len(m) for m in re.findall(r"`+", text)), default=0)
    fence = "`" * (run + 1)
    pad = " " if text.startswith("`") or text.endswith("`") else ""
    return f"{fence}{pad}{text}{pad}{fence}".replace("|", "\\|")


def money(value: float) -> str:
    return f"${value:,.2f}"


@dataclass
class Entry:
    """One session in one week, counted once across sources (§ Recap)."""

    session_id: str
    label: Observation          # labels and deep counts come from this line
    cost_line: Optional[Observation]
    cost: Optional[float]       # window cost; None when unpriced

    @property
    def line(self) -> dict:
        return self.label.line

    @property
    def estimated(self) -> bool:
        return self.cost_line is not None and self.cost_line.basis == "estimate"

    @property
    def deep(self) -> bool:
        return self.line.get("depth") == "deep"


def week_entries(week: str, history: Mapping[str, List[Observation]]) -> List[Entry]:
    entries = []
    for sid in sorted(history):
        lines = [o for o in history[sid] if o.line.get("week") == week]
        if not lines:
            continue
        label = min(lines, key=lambda o: (o.line.get("depth") != "deep",
                                          -(o.cost if o.cost is not None else -1.0), o.source))
        priced = [o for o in lines if o.cost is not None]
        cost_line = min(priced, key=lambda o: (-o.cost, o.source)) if priced else None
        cost = window_cost(history[sid], cost_line) if cost_line else None
        entries.append(Entry(sid, label, cost_line, cost))
    return entries


@dataclass
class Tally:
    sessions: int = 0
    cost: float = 0.0
    estimated: float = 0.0
    deep: int = 0

    def add(self, entry: Entry) -> None:
        self.sessions += 1
        self.cost += entry.cost
        self.estimated += entry.cost if entry.estimated else 0.0
        self.deep += entry.deep

    def cells(self) -> List[str]:
        est = f" ({money(self.estimated)} estimated)" if self.estimated else ""
        return [str(self.sessions), money(self.cost) + est, str(self.deep)]


def run_week(run: dict, tz: ZoneInfo) -> str:
    """The week a run's window ends in: the week before its `to`."""
    return week_before(parse_instant(run["to"]), tz)


def run_costs(snapshots: Sequence[Snapshot]) -> Dict[str, Optional[Tuple[float, str]]]:
    """Each run's own spend by snapshot path: its cost minus the source's previous
    run line with the same run session, so a standing thread counts once."""
    costs: Dict[str, Optional[Tuple[float, str]]] = {}
    for snap in snapshots:
        run = snap.run
        if run.get("run_cost_usd") is None:
            costs[snap.path] = None
            continue
        earlier = [s.run for s in snapshots if s.source == snap.source and s.to < snap.to
                   and s.run.get("run_session_id") == run.get("run_session_id")
                   and s.run.get("run_cost_usd") is not None and run.get("run_session_id") is not None]
        before = max(earlier, key=lambda r: parse_instant(r["to"]))["run_cost_usd"] if earlier else 0.0
        costs[snap.path] = (round(run["run_cost_usd"] - before, 6), run.get("run_cost_basis") or "list")
    return costs


MCP_TOOL = re.compile(r"mcp__(.+?)__.")


def mcp_server(tool: str) -> Optional[str]:
    """The server an MCP tool name belongs to (`mcp__<server>__<tool>`), or None for any other tool."""
    found = MCP_TOOL.match(tool)
    return found.group(1) if found else None


def render_recap(week: str, snapshots: Sequence[Snapshot], history: Mapping[str, List[Observation]],
                 analysis: Optional[Mapping[str, str]], tz: ZoneInfo) -> str:
    entries = week_entries(week, history)
    kinds = {s.source: s.run.get("source_kind") for s in snapshots}
    counted = [e for e in entries if e.cost is not None]
    unpriced = [e for e in entries if e.cost is None]
    start = dt.date.fromisoformat(week)
    out = [f"# Session recap — week of {week}", "",
           f"Monday {week} 00:00 to Monday {(start + WEEK).isoformat()} 00:00, {tz.key}.", ""]

    out += ["## Totals", "", "| Scope | Sessions | Window cost | Deep reads |", "|---|---|---|---|"]
    scopes: Dict[str, Tally] = {"all": Tally()}
    for e in counted:
        for scope in ("all", f"kind {kinds.get(e.label.source)}", f"source {e.label.source}"):
            scopes.setdefault(scope, Tally()).add(e)
    for scope in sorted(scopes, key=lambda s: (s != "all", not s.startswith("kind"), s)):
        name = scope if scope == "all" else f"{scope.split(' ', 1)[0]} {code(scope.split(' ', 1)[1])}"
        out.append("| " + " | ".join([name, *scopes[scope].cells()]) + " |")
    out += ["", f"Unpriced sessions, in no total: {len(unpriced)}"
            + (" (" + ", ".join(code(e.session_id) for e in unpriced) + ")." if unpriced else "."), ""]

    out += ["## Costliest sessions", "", "| Session | Source | Window cost | Request | Outcome | Friction |",
            "|---|---|---|---|---|---|"]
    for e in sorted(counted, key=lambda e: (-e.cost, e.session_id))[:TOP_COSTLY]:
        est = " (estimated)" if e.estimated else ""
        friction = ", ".join(code(f) for f in e.line.get("friction") or []) or "—"
        out.append(f"| {code(e.session_id)} | {code(e.label.source)} | {money(e.cost)}{est} | "
                   f"{code(e.line.get('request'))} | {code(e.line.get('outcome'))} | {friction} |")
    out.append("")

    friction: Dict[str, List[str]] = {}
    for e in entries:
        for value in e.line.get("friction") or []:
            friction.setdefault(value, []).append(e.session_id)
    out += ["## Top friction", ""]
    top = sorted(friction.items(), key=lambda kv: (-len(kv[1]), kv[0]))[:TOP_FRICTION]
    out += [f"- {code(value)}: {len(sids)} — " + ", ".join(code(s) for s in sids) for value, sids in top] or ["- none"]
    out.append("")

    out += ["## Goals and outcomes", ""]
    for name in ("goal_category", "outcome"):
        tally: Dict[str, int] = {}
        for e in entries:
            key = e.line.get(name) or "unlabelled"
            tally[key] = tally.get(key, 0) + 1
        out.append(f"- {name}: " + (", ".join(f"{code(k)} {v}" for k, v in sorted(tally.items())) or "none"))
    out.append("")

    deep = [e for e in entries if e.deep]
    skills: Dict[str, int] = {}
    agents: Dict[str, int] = {}
    mcp: Dict[str, Tuple[int, int]] = {}
    for e in deep:
        for s in e.line.get("skills") or []:
            skills[s] = skills.get(s, 0) + 1
        for kind, n in (e.line.get("subagents_by_type") or {}).items():
            agents[kind] = agents.get(kind, 0) + n
        used = set()
        for tool, n in (e.line.get("tool_calls") or {}).items():
            server = mcp_server(tool)
            if server:
                calls, sessions = mcp.get(server, (0, 0))
                mcp[server] = (calls + n, sessions + (server not in used))
                used.add(server)
    mismatches = [e for e in deep if e.line.get("lane_actual") is not None
                  and e.line.get("lane_inferred") != e.line.get("lane_actual")]
    partial = [e for e in deep if e.line.get("pages_inline")]
    out += ["## Deep reads", "", f"{len(deep)} sessions read deeply"
            + (f", {len(partial)} of them in part, from the pages the harness saved: "
               + ", ".join(f"{code(e.session_id)} ({e.line['pages_inline']} inline)" for e in partial)
               if partial else "") + ".", "",
            "- Skills, by sessions: " + (", ".join(f"{code(k)} {v}" for k, v in sorted(skills.items(), key=lambda kv: (-kv[1], kv[0]))) or "none"),
            "- Sub-agent types, by dispatches: " + (", ".join(f"{code(k)} {v}" for k, v in sorted(agents.items(), key=lambda kv: (-kv[1], kv[0]))) or "none"),
            "- MCP servers, by calls (sessions): " + (", ".join(
                f"{code(k)} {calls} ({sessions})" for k, (calls, sessions)
                in sorted(mcp.items(), key=lambda kv: (-kv[1][0], kv[0]))) or "none"),
            "- Lane inferred differs from lane taken: " + (", ".join(
                f"{code(e.session_id)} inferred {code(e.line.get('lane_inferred'))}, took {code(e.line.get('lane_actual'))}"
                for e in mismatches) or "none"), ""]

    runs = [s for s in snapshots if run_week(s.run, tz) == week]
    costs = run_costs(snapshots)
    reported = [costs[s.path] for s in runs if costs[s.path] is not None]
    total = sum(c for c, _ in reported)
    estimated = sum(c for c, basis in reported if basis == "estimate")
    out += ["## What the recap cost", "",
            f"Runs whose window ends this week: {len(runs)}, {money(total)}"
            + (f" ({money(estimated)} estimated)" if estimated else "")
            + f"; {len(runs) - len(reported)} reported no cost."]
    if analysis:
        cost = analysis.get("run_cost_usd")
        out.append(f"Analysis run: {money(float(cost)) if cost not in (None, '', 'null') else 'no cost reported'}.")
    out.append("")

    week_start = local_midnight(start, tz)
    covering = sorted({(s.source, s.run.get("source_kind")) for s in snapshots if s.start <= week_start < s.to})
    out += ["## Coverage", "",
            "Sources: " + (", ".join(f"{code(src)} ({kind})" for src, kind in covering) or "none") + ".", ""]
    for s in sorted(runs, key=lambda s: s.source):
        out.append(f"- {code(s.source)} run ending {s.run['to']}: {s.run.get('refused', 0)} refused lines, "
                   f"{s.run.get('invalid_labels', 0)} invalid labels")
    out += ["", SCHEDULED_NOTE, ""]
    return "\n".join(out)


def render_recaps(snapshots: Sequence[Snapshot], analyses: Mapping[str, Mapping[str, str]], tz: ZoneInfo) -> Dict[str, str]:
    """Every week any session line names, rendered from the snapshots alone."""
    history = observations(snapshots)
    weeks = sorted({o.line["week"] for obs in history.values() for o in obs if o.line.get("week")})
    return {f"recaps/{w}.md": render_recap(w, snapshots, history, analyses.get(w), tz) for w in weeks}


# --- publishing ---------------------------------------------------------------

_GITHUB_ORIGIN = re.compile(
    r"^(?:(?:https?|ssh|git)://(?:[^@/]+@)?(?:ssh\.)?github\.com(?::\d+)?/|(?:[^@/:]+@)?(?:ssh\.)?github\.com:)"
    r"([^/]+)/([^/]+?)(?:\.git)?/?$", re.IGNORECASE)


def private_check(data: str) -> None:
    """Refuse a github.com origin that GitHub does not report as private.

    The request sends no credentials of its own; a network proxy may add some,
    so a 200 counts only with `private: true`, and a 404 passes."""
    urls = set(git(data, "config", "--get-regexp", r"^remote\.origin\.(url|pushurl)$", check=False).stdout.split()[1::2])
    # The URLs git will use once `insteadOf` / `pushInsteadOf` rewrote them: an alias
    # such as `gh:o/r` names no host until it is resolved.
    for flags in (["--all"], ["--all", "--push"]):
        urls.update(git(data, "remote", "get-url", *flags, "origin", check=False).stdout.split())
    for url in sorted(urls):
        match = _GITHUB_ORIGIN.match(url)
        if match:
            _check_github_private(*match.groups())
        elif "github.com" in url.lower():
            raise Refusal(f"private check: cannot read a GitHub repository from the origin URL {scrub(url)}")
        # another host: keeping it private is the operator's duty


def _check_github_private(owner: str, name: str) -> None:
    api = os.environ.get("SESSION_RECAP_GITHUB_API", GITHUB_API).rstrip("/")
    request = urllib.request.Request(f"{api}/repos/{owner}/{name}", headers={"Accept": "application/vnd.github+json"})
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            status, body = response.status, response.read()
    except urllib.error.HTTPError as exc:
        status, body = exc.code, b""
    except (urllib.error.URLError, OSError) as exc:
        raise Refusal(f"private check: no answer from {api} ({exc})")
    if status == 404:
        return
    if status == 200:
        try:
            if json.loads(body).get("private") is True:
                return
        except (ValueError, AttributeError):
            pass
        raise Refusal(f"private check: GitHub does not report {owner}/{name} as private")
    raise Refusal(f"private check: GitHub answered {status} for {owner}/{name}")


def tracked_dirty(data: str) -> bool:
    return bool(git(data, "status", "--porcelain", "--untracked-files=no").stdout.strip())


def _identity(data: str) -> Dict[str, str]:
    """A committer for a checkout that has none configured; the checkout's own otherwise."""
    if git(data, "config", "user.email", check=False).stdout.strip():
        return {}
    return {"GIT_AUTHOR_NAME": "session-recap", "GIT_AUTHOR_EMAIL": "session-recap@localhost",
            "GIT_COMMITTER_NAME": "session-recap", "GIT_COMMITTER_EMAIL": "session-recap@localhost"}


def commit_files(store: Store, files: Mapping[str, str], message: str) -> str:
    """One commit on top of the remote branch with `files` written, built in a
    scratch index so the working tree is untouched until the push lands."""
    data = store.data
    index = os.path.join(data, PENDING, f"index-{os.getpid()}")
    os.makedirs(os.path.dirname(index), exist_ok=True)
    env = {"GIT_INDEX_FILE": index, **_identity(data)}
    try:
        has_parent = git(data, "rev-parse", "--verify", "--quiet", store.ref, check=False).returncode == 0
        git(data, "read-tree", *([store.ref] if has_parent else ["--empty"]), env=env)
        for path in sorted(files):
            blob = git(data, "hash-object", "-w", "--stdin", input_text=files[path]).stdout.strip()
            git(data, "update-index", "--add", "--cacheinfo", f"100644,{blob},{path}", env=env)
        tree = git(data, "write-tree", env=env).stdout.strip()
        parents = ["-p", store.ref] if has_parent else []
        return git(data, "commit-tree", tree, *parents, "-m", message, env=env).stdout.strip()
    finally:
        if os.path.exists(index):
            os.remove(index)


def push_with_retry(data: str, build, message: str) -> Tuple[Store, Dict[str, str]]:
    """Fetch, build the files from the fresh remote, commit and push; a rejected
    push starts again from the fetch, three attempts in all."""
    if tracked_dirty(data):
        raise Refusal("the data checkout's tracked tree is dirty")
    private_check(data)
    for _ in range(PUSH_ATTEMPTS):
        store = fetch_store(data)
        files = build(store)
        commit = commit_files(store, files, message)
        if git(data, "push", "--quiet", "origin", f"{commit}:refs/heads/{store.branch}", check=False).returncode == 0:
            git(data, "fetch", "--quiet", "origin")
            git(data, "reset", "--quiet", "--hard", commit)
            return store, files
    raise Refusal(f"push rejected {PUSH_ATTEMPTS} times; the pending files are kept")


def gitignore(store: Store) -> Optional[str]:
    """The `.gitignore` text with `.pending/` in it, or None when the remote's already has it."""
    current = store.files.get(".gitignore")
    if current is None:
        return ".pending/\n"
    if any(line.strip() in (".pending/", ".pending", "/.pending/") for line in current.splitlines()):
        return None
    return current + ("" if current.endswith("\n") or not current else "\n") + ".pending/\n"


def store_files(store: Store, tz_name: str, extra: Mapping[str, str]) -> Dict[str, str]:
    """`extra` plus every recap re-rendered, `config.json` when the remote has none,
    and `.pending/` in `.gitignore`."""
    remote_tz = store.config_tz()
    if remote_tz is not None and remote_tz != tz_name:
        raise Refusal(f"config.json on the remote now holds {remote_tz}, not this run's {tz_name}")
    files = dict(store.files)
    files.update(extra)
    view = Store(store.data, store.branch, files)
    out = dict(extra)
    if remote_tz is None:
        out["config.json"] = dumps({"tz": tz_name}) + "\n"
    ignore = gitignore(store)
    if ignore is not None:
        out[".gitignore"] = ignore
    out.update(render_recaps(view.snapshots(), view.analysis_headers(), zone(tz_name)))
    return out


def listed_cost(raw: Optional[str]) -> Optional[float]:
    """A `--run-cost` value: a finite number at least 0, or None when not given."""
    if raw is None:
        return None
    try:
        cost = float(raw)
    except ValueError:
        cost = float("nan")
    if not math.isfinite(cost) or cost < 0:
        raise Refusal(f"--run-cost is not a finite number at least 0: {raw}")
    return cost


def run_cost(args: argparse.Namespace) -> Tuple[Optional[float], Optional[str]]:
    """(cost, basis) of the run's own session, measured now."""
    if args.run_cost is not None:
        return listed_cost(args.run_cost), "list"
    if args.root is not None:
        found = [s for s in transcripts(args.root) if read_transcript.session_id(s.path) == args.run_session]
        if not found:
            raise Refusal(f"no transcript for run session {args.run_session} under {args.root}")
        usd, _ = estimated_cost(parse_files(found[0]))
        return usd, "estimate" if usd is not None else "unpriced"
    return None, None


def snapshot_text(run: dict, lines: Mapping[str, dict], deep: Mapping[str, dict]) -> str:
    out = [dumps(run)]
    for sid in sorted(lines):
        line = dict(lines[sid])
        if sid in deep:
            line.update({k: deep[sid][k] for k in DEEP_FIELDS})
            if deep[sid].get("pages_inline"):
                line["pages_inline"] = deep[sid]["pages_inline"]
        for name in DEEP_FIELDS:
            line.setdefault(name, None)
        line["depth"] = "deep" if line.get("skills") is not None else "light"
        out.append(dumps(line))
    return "\n".join(out) + "\n"


def cmd_publish(args: argparse.Namespace) -> dict:
    source = check_source(args.source)
    checkout(args.data)
    cost, basis = run_cost(args)
    pending = Pending(args.data, source)
    run = pending.run()
    if not pending.has_light():
        raise Refusal(f"no light.jsonl in {pending.dir}: ingest (or local) first")
    lines, deep = pending.light(), pending.deep()
    _, end, tz = window_of(run)
    path = f"snapshots/{source}/{end.astimezone(tz).date().isoformat()}.jsonl"
    run_line = {"schema": SCHEMA, "kind": "run", "source": source, "source_kind": run["source_kind"],
                "from": run["from"], "to": run["to"], "tz": run["tz"], "refused": run.get("refused", 0),
                "invalid_labels": run.get("invalid_labels", 0), "run_session_id": scrub(args.run_session),
                "run_cost_usd": cost, "run_cost_basis": basis}
    text = snapshot_text(run_line, lines, deep)

    def build(store: Store) -> Dict[str, str]:
        store.snapshots()    # refuses an unknown schema before anything is written
        if path in store.files:
            raise Refusal(f"{path} is already on the remote: this window was published")
        return store_files(store, run["tz"], {path: text})

    _, files = push_with_retry(args.data, build, f"session-recap: {source} snapshot {path.rsplit('/', 1)[1][:-6]}")
    shutil.rmtree(pending.dir)
    return {"snapshot": path, "recaps": sorted(p for p in files if p.startswith("recaps/")), "sessions": len(lines)}


# --- analysis -----------------------------------------------------------------

MAX_RECOMMENDATIONS = 3
RECOMMENDATION_KINDS = ("remove", "change", "add")
RECOMMENDATION_TEXT = ("title", "target", "why", "eval", "signal")


def recommendation_problem(item: object) -> Optional[str]:
    """What breaks a recommendation's shape, or None when it holds (§ `analysis`)."""
    if not isinstance(item, dict):
        return "not an object"
    for name in RECOMMENDATION_TEXT:
        if not isinstance(item.get(name), str) or not item[name].strip():
            return f"{name} is missing or not a non-empty string"
    if item.get("kind") not in RECOMMENDATION_KINDS:
        return f"kind is not one of {', '.join(RECOMMENDATION_KINDS)}"
    sessions = item.get("sessions")
    if not isinstance(sessions, list) or not all(isinstance(s, str) for s in sessions):
        return "sessions is not a list of strings"
    return None


def read_analysis(path: str) -> Tuple[str, List[dict], List[str], str]:
    """(week, kept recommendations, what was dropped and why, notes) from the run's object."""
    try:
        with open(path, encoding="utf-8") as fh:
            value = json.load(fh)
    except (OSError, ValueError) as exc:
        raise Refusal(f"cannot read the analysis object {path}: {exc}")
    if not isinstance(value, dict):
        raise Refusal("the analysis object is not a JSON object")
    week = value.get("week")
    if not is_monday(week):
        raise Refusal(f"week is missing or not a Monday (YYYY-MM-DD): {week!r}")
    items = value.get("recommendations")
    if not isinstance(items, list):
        raise Refusal("recommendations is not a list")
    kept, dropped = [], []
    for n, item in enumerate(items, 1):
        title = item.get("title") if isinstance(item, dict) and isinstance(item.get("title"), str) else ""
        name = f"recommendation {n}" + (f" {code(scrub(title))}" if title.strip() else "")
        problem = "past the third" if n > MAX_RECOMMENDATIONS else recommendation_problem(item)
        if problem:
            dropped.append(f"{name}: {problem}")
        else:
            kept.append({k: scrub_value(item[k]) for k in ("title", "kind", "target", "sessions", "why", "eval", "signal")})
    notes = value.get("notes")
    return week, kept, dropped, scrub(notes) if isinstance(notes, str) else ""


def render_analysis(week: str, kept: Sequence[dict], dropped: Sequence[str], notes: str,
                    run_session: str, cost: Optional[float]) -> str:
    out = ["---", f"week: {week}", f"run_session_id: {run_session}",
           f"run_cost_usd: {cost if cost is not None else 'null'}",
           f"recommendations: {len(kept)}", f"dropped: {len(dropped)}", "---", "",
           f"# Harness analysis — week of {week}", "",
           f"{len(kept)} recommendations kept, {len(dropped)} dropped.", ""]
    out += [f"- Dropped {d}" for d in dropped]
    if dropped:
        out.append("")
    for n, item in enumerate(kept, 1):
        out += [f"## {n}. {code(item['title'])}", "",
                f"- Kind: {code(item['kind'])}", f"- Target: {code(item['target'])}",
                "- Sessions: " + (", ".join(code(s) for s in item["sessions"]) or "none"),
                f"- Why: {code(item['why'])}", f"- Eval: {code(item['eval'])}", f"- Signal: {code(item['signal'])}", ""]
    out += ["## Notes", "", code(notes) if notes else "none", ""]
    return "\n".join(out)


def cmd_analysis(args: argparse.Namespace) -> dict:
    checkout(args.data)
    cost = listed_cost(args.run_cost)
    week, kept, dropped, notes = read_analysis(args.input)
    path = f"analyses/{week}.md"
    text = render_analysis(week, kept, dropped, notes, scrub(args.run_session), cost)

    def build(store: Store) -> Dict[str, str]:
        if f"recaps/{week}.md" not in store.names:
            raise Refusal(f"no recap for the week of {week} on the remote")
        tz = store.config_tz()
        if tz is None:
            raise Refusal("the data repository has no config.json")
        return store_files(store, tz, {path: text})

    push_with_retry(args.data, build, f"session-recap: analysis {week}")
    return {"path": path, "recommendations": len(kept), "dropped": dropped}


# --- the command line ---------------------------------------------------------

def parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(prog="session_recap.py", description=__doc__.split("\n\n")[0])
    sub = p.add_subparsers(dest="command", required=True)

    s = sub.add_parser("window")
    s.add_argument("--data", required=True)
    s.add_argument("--source", required=True)
    s.add_argument("--kind", required=True, choices=KINDS)
    s.add_argument("--tz")
    s.set_defaults(func=cmd_window)

    s = sub.add_parser("ingest")
    s.add_argument("--data", required=True)
    s.add_argument("--source", required=True)
    s.add_argument("--in", dest="input", required=True)
    s.set_defaults(func=cmd_ingest)

    s = sub.add_parser("deep")
    s.add_argument("--data", required=True)
    s.add_argument("--source", required=True)
    s.add_argument("--session", required=True)
    s.add_argument("--inline", type=int, default=0,
                   help="pages that came back inline, not saved to a file, so went uncounted")
    s.add_argument("pages", nargs="+", metavar="PAGE")   # none saved: the run skips deep
    s.set_defaults(func=cmd_deep)

    s = sub.add_parser("local")
    s.add_argument("--data", required=True)
    s.add_argument("--source", required=True)
    s.add_argument("--root", required=True)
    s.set_defaults(func=cmd_local)

    s = sub.add_parser("publish")
    s.add_argument("--data", required=True)
    s.add_argument("--source", required=True)
    s.add_argument("--run-session", required=True)
    cost = s.add_mutually_exclusive_group()
    cost.add_argument("--run-cost")
    cost.add_argument("--root")
    s.set_defaults(func=cmd_publish)

    s = sub.add_parser("analysis")
    s.add_argument("--data", required=True)
    s.add_argument("--in", dest="input", required=True)
    s.add_argument("--run-session", required=True)
    s.add_argument("--run-cost")
    s.set_defaults(func=cmd_analysis)
    return p


def main(argv: Optional[Sequence[str]] = None) -> int:
    args = parser().parse_args(argv)
    try:
        summary = args.func(args)
    except Refusal as exc:
        print(f"session_recap: {exc}", file=sys.stderr)
        return 2
    print(dumps(summary))
    return 0


if __name__ == "__main__":
    sys.exit(main())
