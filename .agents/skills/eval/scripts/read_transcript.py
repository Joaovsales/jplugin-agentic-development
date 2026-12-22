#!/usr/bin/env python3
"""read_transcript.py — the one reader of Claude Code's on-disk session JSONL.

`read-incidence.py` (the baseline over a transcript root) and
`grade-read-shunt.py` (per-run metrics over an eval results directory) both
measure what the parent agent pulled into its context. Everything either of
them knows about the JSONL shape lives here, so a format change is pinned in
one place (specs/read-shunt-baseline.md § Decisions, row 12).

Shape, as observed on Claude Code 2.1.306 and pinned by
tests/fixtures/transcripts/:

  <root>/<project>/<session>.jsonl                      the main loop
  <root>/<project>/<session>/subagents/agent-<id>.jsonl  one per sub-agent

A `shunt.jsonl` gate log beside a transcript is not a session; `iter_sessions`
skips it by the name `SHUNT_LOG`. The log's shape — one `{decision, tool,
input}` object per line — is read here too (`read_shunt_log`, `ShuntDecision`),
and `find_shunt_log` locates the one the gate's hook writes under the project
it ran in, `tasks/.shunt/<session>.jsonl` (specs/read-shunt.md § Tier 0), so a
kept eval home's log can be arranged beside its transcript.

One JSON object per line. An `assistant` record carries `message.content`
(a list of blocks; a `tool_use` block has `id`, `name`, `input`) and
`message.usage`; a `user` record carries `tool_result` blocks and, beside the
message, `toolUseResult` — the tool's structured result. A `Read` of a text
file puts `{"type": "text", "file": {filePath, content, numLines, startLine,
totalLines[, truncatedByTokenCap]}}` there; an image, PDF, notebook or an
unchanged file has another `type`; an error is a bare string; older
transcripts have no `toolUseResult` at all and the block's numbered text is
the only record. A sub-agent's
lines carry `isSidechain: true` and `agentId`; older transcripts put such
lines inline in the parent's file. A `system` record with `subtype:
compact_boundary` marks a compaction. A user record whose content is text
(a string or text blocks) and that is not `isMeta` is a prompt; a typed slash
command is such a prompt holding `<command-name>/name</command-name>`. An
assistant record's `text` blocks are what the model said; `/go`'s `[ROUTE]`
line is one of them. A `Bash` use carries `input.command`, a
`Grep` use `input.path`, `-C` and `head_limit`; an `Agent` use carries
`input.prompt` and its `toolUseResult` is `{status, content, totalTokens,
totalToolUseCount, ...}` once completed — an async launch has `status:
async_launched` and no counters.

The results layout the eval CLIs share (`TRANSCRIPT_FILE`, `OUTCOME_FILE`,
`subagent_transcripts`, `write_outcome`, `read_outcome`) lives here too, so the
writer and the reader of a results directory cannot name or validate it apart.

Everything streams: one line is parsed at a time, a tool use is classified
the moment its result arrives (a result logged before its use is held until the
use arrives), and only the classification and the result's size are kept — a Read's file content is
dropped with its line — so an 800 MB root is a few minutes, not a few
gigabytes, and a session costs its line count, not its read volume.

Codex writes one rollout per session, which `parse_transcript` reads into the
same `Transcript` when the file's first record is a `session_meta` (shape as
observed on Codex CLI 0.179.0, pinned by tests/fixtures/codex/):

  <root>/<YYYY>/<MM>/<DD>/rollout-<time>-<session id>.jsonl

`session_meta.payload` carries the session `id` (the `CODEX_THREAD_ID` its
shell commands see), `cwd` and `git.branch`. A `token_usage_record` holds one
model response's `model` and `usage`; a rollout without them (older Codex)
counts the growth of each `event_msg` `token_count`'s `total_token_usage`
against the model of the latest `turn_context`. Codex's `input_tokens` include
the cached ones, so `input` is what is left after `cached_input_tokens`
(`cache_read`) and `cache_write_input_tokens` (`cache_write_5m`);
`output_tokens` include the reasoning ones. A prompt is an `event_msg`
`user_message`, or an `item_completed` `UserMessage`; an assistant `message`
response item's `output_text` is what the model said; a `function_call` or
`custom_tool_call` response item is a tool use, answered by the
`*_output` item with its `call_id`. A Codex sub-agent writes a rollout of its
own, which is a session of its own here.

A Pi session file is read too, into the same `Transcript`, so a root of Pi
sessions (`~/.pi/agent/sessions/--<cwd>--/<timestamp>_<id>.jsonl`, Pi's
docs/session-format.md, session version 3) feeds the same callers. Its first
line is a header `{"type": "session", "id", "cwd", ...}` — the id is the one
Pi exposes as `$PI_SESSION_ID` — and every later line is an entry. A
`message` entry's `message` is `{role, content, ...}`: a `user` content is a
string or text blocks (a `/skill:<name>` arrives expanded, opening with
`<skill name="<name>"`), an `assistant` content holds `text`, `thinking` and
`toolCall` (`id`, `name`, `arguments`) blocks beside `model` and `usage`
(`input`, `output`, `cacheRead`, `cacheWrite`, `cacheWrite1h` ⊆ `cacheWrite`).
A `toolResult` message, a `usage` entry and a `compaction` or
`branch_summary` entry may carry `usage` too, all billed (`_absorb_pi`), except
the copy of its parent's path a forked or cloned session opens with. Pi
logs no sub-agent files and no Read metadata, so a Pi `Transcript` has no
classified calls.

A block this module cannot read raises `TranscriptDrift` with the file and
line; a root with no transcripts raises `EmptyRoot`. Both are
`TranscriptError`, which `run()` turns into exit 2 with the message on
stderr — never a silent zero, because a zero here reads as "the parent never
bulk-reads" and decides whether a gate is built.
"""

from __future__ import annotations

import json
import os
import sys
from dataclasses import dataclass, field
from datetime import datetime
import re
from typing import Callable, Dict, Iterable, List, Mapping, Optional, Sequence, Set, Tuple, Union

DEFAULT_BYTES = 32768
DEFAULT_LINES = 800
SUBAGENTS_DIR = "subagents"
# The gate's decision log, written beside a transcript; it is JSONL but not a session.
SHUNT_LOG = "shunt.jsonl"
# Where the gate's hook writes a session's log, under the project it ran in
# (specs/read-shunt.md § Tier 0): <project>/tasks/.shunt/<session>.jsonl.
SHUNT_SOURCE_DIR = os.path.join("tasks", ".shunt")
# The runner-neutral results layout `arrange-plugin-eval-results.py` writes and
# `grade-read-shunt.py` reads: <results>/<arm>/<task>/<run>/{TRANSCRIPT_FILE,
# SUBAGENTS_DIR/agent-*.jsonl, SHUNT_LOG, OUTCOME_FILE}.
TRANSCRIPT_FILE = "transcript.jsonl"
# The classes an API message is billed by, each at its own rate (`billed_tokens`).
BILLING_CLASSES = ("input", "cache_write_5m", "cache_write_1h", "cache_read", "output")
FAST_SUFFIX = "/fast"
# A plain name: no separator, never `.` or `..`; Pi's --session-id may hold a `.`.
SESSION_ID_RE = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]*")
ROLLOUT_PREFIX = "rollout-"
_ROLLOUT_ID = re.compile(r"rollout-.*-([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\.jsonl")
OUTCOME_FILE = "outcome.json"

# `toolUseResult.type` values that are not text and therefore not a read into
# the parent's context. Anything else that is not `text` is drift, not a new
# kind of nothing.
EXCLUDED_RESULT_TYPES = frozenset({"image", "pdf", "notebook", "file_unchanged", "directory"})
_TEXT_FILE_KEYS = ("content", "numLines", "startLine", "totalLines")
# The tool uses `_classify` keeps a call for; any other use is only counted.
CLASSIFIED_TOOLS = ("Read", "Bash", "Grep", "Agent")


class TranscriptError(Exception):
    """A measurement that cannot be made. `run()` maps it to exit 2."""

    exit_code = 2


class EmptyRoot(TranscriptError):
    def __init__(self, root: str) -> None:
        super().__init__(f"no session transcripts under {root}")
        self.root = root


class TranscriptDrift(TranscriptError):
    def __init__(self, path: str, line_no: int, what: str) -> None:
        super().__init__(f"{path}:{line_no}: {what} — transcript format changed")
        self.path = path
        self.line_no = line_no


@dataclass
class ToolUse:
    id: str
    name: str
    input: dict
    line_no: int
    timestamp: Optional[str]
    sidechain: bool

    @property
    def subject(self) -> str:
        """What the call was about: its file, else its command, else its tool name."""
        return str(self.input.get("file_path") or self.input.get("command") or self.name)


@dataclass
class ToolResult:
    """What a transcript keeps of a tool_result block: its size and whether it erred."""

    tool_use_id: str
    bytes: int                 # text bytes of the tool_result block — what entered the context
    is_error: bool
    line_no: int


@dataclass
class RawResult:
    """One tool_result block with the record's `toolUseResult`, alive only while
    the use it answers is classified; `kept()` is what the transcript retains."""

    tool_use_id: str
    text: str                  # the block's text
    structured: object         # the record's `toolUseResult`, or None
    is_error: bool
    line_no: int
    bytes: int = field(init=False)

    def __post_init__(self) -> None:
        self.bytes = len(self.text.encode("utf-8"))

    def kept(self) -> ToolResult:
        return ToolResult(self.tool_use_id, self.bytes, self.is_error, self.line_no)


@dataclass(frozen=True)
class ShuntDecision:
    """One line of the gate's log: what it decided about one tool input."""

    decision: str              # the hook's word — allow, annotate, deny — counted as written
    tool: Optional[str]
    input: object
    line_no: int

    @property
    def denied(self) -> bool:
        return self.decision == "deny"

    @property
    def input_key(self) -> str:
        """One spelling for (tool, input), so two denials of the same call compare equal."""
        return json.dumps([self.tool, self.input], sort_keys=True)


@dataclass(frozen=True)
class Thresholds:
    """When a read is large: at `bytes` or `lines` (specs/read-shunt-baseline.md D3)."""

    bytes: int = DEFAULT_BYTES
    lines: int = DEFAULT_LINES


@dataclass
class Read:
    """One `Read` tool use, classified from its input and its result."""

    tool_use: ToolUse
    path: str
    kind: str                  # whole | ranged | excluded
    truncated: bool
    bytes: int                 # UTF-8 bytes of the tool_result block the parent received
    total_lines: int

    @property
    def norm_path(self) -> str:
        return normalize_path(self.path)

    @property
    def is_whole(self) -> bool:
        return self.kind == "whole"

    @property
    def is_excluded(self) -> bool:
        return self.kind == "excluded"

    def is_large(self, th: Thresholds) -> bool:
        if self.is_excluded:
            return False
        return self.bytes >= th.bytes or self.total_lines >= th.lines

    def is_whole_large(self, th: Thresholds) -> bool:
        return self.is_whole and self.is_large(th)


@dataclass
class ShellRead:
    """A parent `Bash` use that printed whole files into the context (`bare_shell_reads`)."""

    tool_use: ToolUse
    paths: Tuple[str, ...]     # normalized, one per file
    bytes: int                 # UTF-8 bytes of the result block, shared by the command's files


@dataclass
class GrepCall:
    """A parent `Grep` use: where it looked, how much context it asked for, what came back."""

    tool_use: ToolUse
    target: str                # normalized `path` input, "" when it searched the working directory
    context_lines: Optional[int]   # `-C`
    head_limit: Optional[int]
    bytes: Optional[int]       # result block bytes; None when the call went unanswered


@dataclass
class AgentCall:
    """A parent `Agent` use: the text that named paths and the sub-agent's own counters."""

    tool_use: ToolUse
    named_text: str            # the prompt, then the result's text
    total_tokens: Optional[int]
    tool_use_count: Optional[int]
    agent_id: Optional[str]    # `toolUseResult.agentId`; `subagent_session_id` names its file


Call = Union[Read, ShellRead, GrepCall, AgentCall]


def _is_own(is_subagent: bool, use: ToolUse) -> bool:
    return is_subagent or not use.sidechain


@dataclass
class Transcript:
    """A parsed transcript; only `_TranscriptBuilder.finish()` makes one, so every
    answer below is already classified when the object exists."""

    path: str
    session_id: str
    is_subagent: bool
    tool_uses: List[ToolUse]
    results: Dict[str, ToolResult]
    malformed: int
    compactions: int
    final_context: Optional[int]
    first_context: Optional[int]   # the first own turn's context: what the session paid before any work
    first_timestamp: Optional[str]
    last_timestamp: Optional[str]
    total_tokens: int          # the usage of this file's own turns summed, one count per API message
    usage_by_model: Dict[str, Dict[str, int]]   # the same usage per model and BILLING_CLASSES
    prompts: List["Utterance"]          # the file's own user messages, a typed slash command included
    assistant_texts: List["Utterance"]  # the text blocks of the file's own assistant turns
    slash_commands: List["Utterance"]   # each typed slash command, its `<command-name>`
    compaction_lines: Tuple[int, ...]   # the line of each own compact_boundary, in order
    compact_summary_bytes: int          # UTF-8 bytes of the own compaction summaries
    no_usage_messages: int              # own API messages logged with no usage (not `<synthetic>`)
    _reads: Tuple[Read, ...] = field(repr=False)
    _shell_reads: Tuple[ShellRead, ...] = field(repr=False)
    _grep_calls: Tuple[GrepCall, ...] = field(repr=False)
    _agent_calls: Tuple[AgentCall, ...] = field(repr=False)
    _own_calls: Tuple[Call, ...] = field(repr=False)
    _largest_own_result: Tuple[int, str] = field(repr=False)

    # Two frames of reference. The *file frame* (`own_*`) asks what this file's
    # own context did: a parent file's uses minus an inline sidechain's, all of
    # a `subagents/` file's. The *session frame* (`ToolUse.sidechain`,
    # `subagent_*`) asks which context of the session made a call: a
    # sub-agent's, inline or in its own file. On a `subagents/` file the two
    # coincide; `SessionReads.counted_subagent_reads` is the session frame across files.

    def own_tool_uses(self) -> List[ToolUse]:
        """File frame: the tool uses of this file's own context."""
        return [t for t in self.tool_uses if _is_own(self.is_subagent, t)]

    def reads(self) -> Tuple[Read, ...]:
        """Every Read in the file, whichever context made it, in call order."""
        return self._reads

    def own_reads(self) -> List[Read]:
        """File frame: the Reads of this file's own context."""
        return [r for r in self._reads if _is_own(self.is_subagent, r.tool_use)]

    def subagent_reads(self) -> List[Read]:
        """Session frame: the Reads a sub-agent made — inline in a parent file, or all of a `subagents/` file's."""
        return [r for r in self._reads if r.tool_use.sidechain]

    def counted_subagent_reads(self) -> List[Read]:
        """The sub-agent reads whose file text entered a context — every one but the excluded."""
        return [r for r in self.subagent_reads() if not r.is_excluded]

    def own_calls(self) -> Tuple[Call, ...]:
        """This file's own Read, shell-read, Grep and Agent calls in call order."""
        return self._own_calls

    def shell_reads(self) -> Tuple[ShellRead, ...]:
        """The parent's `Bash` uses that printed whole files, in call order."""
        return self._shell_reads

    def grep_calls(self) -> Tuple[GrepCall, ...]:
        return self._grep_calls

    def agent_calls(self) -> Tuple[AgentCall, ...]:
        return self._agent_calls

    def own_result_bytes(self) -> int:
        """The bytes the results of this file's own tool uses put into its context."""
        return sum(self.results[u.id].bytes for u in self.own_tool_uses() if u.id in self.results)

    def largest_own_result(self) -> Tuple[int, str]:
        """(bytes, subject) of the biggest result an own tool use received; (0, "") when none."""
        return self._largest_own_result


@dataclass(frozen=True)
class Utterance:
    """One piece of conversation text and the timestamp of its record."""

    timestamp: Optional[str]
    text: str


@dataclass
class Session:
    path: str
    project: str
    subagent_paths: List[str]


@dataclass
class SessionReads:
    """A session assembled from its main-loop transcript and its sub-agent files."""

    parent: Transcript
    agents: List[Transcript]
    counted_subagent_reads: List[Read]     # session frame: the parent's inline ones and every agent's, excluded dropped
    malformed: int                 # unreadable lines, summed over every file

    def subagent_totals(self) -> Tuple[Optional[int], Optional[int]]:
        """(tokens, tool uses) of the session's sub-agents, summed per Agent call:
        the call's own counters when it carries both, else the transcript its
        `agentId` names (`total_tokens`, own tool uses), else unknown. A column
        is None when any call is unknown; no Agent call is a true (0, 0)."""
        by_session = {a.session_id: a for a in self.agents}
        tokens: Optional[int] = 0
        uses: Optional[int] = 0
        for call in self.parent.agent_calls():
            if call.total_tokens is not None and call.tool_use_count is not None:
                call_tokens, call_uses = call.total_tokens, call.tool_use_count
            else:
                agent = by_session.get(subagent_session_id(call.agent_id)) if call.agent_id else None
                if agent is None:
                    return None, None
                call_tokens, call_uses = agent.total_tokens, len(agent.own_tool_uses())
            tokens, uses = tokens + call_tokens, uses + call_uses
        return tokens, uses


def normalize_path(path: str) -> str:
    """One spelling for a path the model may have written either way on Windows."""
    p = path.replace("\\", "/")
    while "//" in p:
        p = p.replace("//", "/")
    return p.rstrip("/").casefold()


def iter_sessions(root: str) -> List[Session]:
    """Every main-loop transcript under `root`, each with its sub-agent files.

    A transcript sits at `<root>/<project>/<session>.jsonl` (or directly under
    `root`); a `.jsonl` deeper than that — a plugin's own log under a project
    directory — is not a session and is not returned. A Codex rollout sits under
    numbered date folders, `<root>/<YYYY>/<MM>/<DD>/rollout-*.jsonl`."""
    sessions: List[Session] = []
    for dirpath, dirnames, filenames in os.walk(root):
        rel = os.path.relpath(dirpath, root)
        in_dates = rel != "." and all(part.isdigit() for part in rel.replace("\\", "/").split("/"))
        if rel != ".":
            # a project directory's subdirectories hold no main-loop transcript; a date folder's may
            dirnames[:] = [d for d in dirnames if in_dates and d.isdigit()]
        dirnames.sort()    # os.walk descends in listing order, which Linux leaves unsorted
        for name in sorted(filenames):
            if not name.endswith(".jsonl") or name == SHUNT_LOG:
                continue
            if in_dates and not name.startswith(ROLLOUT_PREFIX):
                continue    # in a date folder only a rollout is a session
            path = os.path.join(dirpath, name)
            project = rel.replace("\\", "/") if rel != "." else ""
            sessions.append(Session(path, project, _agent_files(session_subagents_dir(path))))
    if not sessions:
        raise EmptyRoot(root)
    return sessions


#: How far into a transcript `session_cwd` looks: the working directory is on
#: the first records, and a file that has none by then is treated as having none.
CWD_SCAN_LINES = 200


def session_cwd(transcript_path: str) -> Optional[str]:
    """The working directory a session ran in — the first record's `cwd` — or None."""
    return _first_record_value(transcript_path, "cwd")


def session_git_branch(transcript_path: str) -> Optional[str]:
    """The git branch a session started on — the first record's `gitBranch` — or None."""
    return _first_record_value(transcript_path, "gitBranch")


def _first_record_value(transcript_path: str, key: str) -> Optional[str]:
    with open(transcript_path, encoding="utf-8", errors="replace") as fh:
        for line_no, line in enumerate(fh, 1):
            if line_no > CWD_SCAN_LINES:
                break
            try:
                rec = json.loads(line)
            except ValueError:
                continue
            if isinstance(rec, dict) and rec.get("type") == "session_meta":
                rec = _codex_meta(rec)
            value = rec.get(key) if isinstance(rec, dict) else None
            if isinstance(value, str) and value:
                return value
    return None


def _codex_meta(rec: dict) -> dict:
    """A Codex `session_meta` record under the keys a Claude Code record uses."""
    payload = rec.get("payload") if isinstance(rec.get("payload"), dict) else {}
    git_info = payload.get("git") if isinstance(payload.get("git"), dict) else {}
    return {"cwd": payload.get("cwd"), "gitBranch": git_info.get("branch")}


def session_id(transcript_path: str) -> str:
    """A session's id: a Pi session's header id, a Codex rollout's the id its name
    ends with, else its transcript's name without `.jsonl`."""
    header = pi_header(transcript_path)
    if header:
        return header["id"]
    name = os.path.basename(transcript_path)
    rollout = _ROLLOUT_ID.fullmatch(name)
    return rollout.group(1) if rollout else os.path.splitext(name)[0]


def pi_header(path: str) -> Optional[dict]:
    """The header of a Pi session file — its first line, `{"type": "session", "id": ...}` — or None."""
    try:
        with open(path, encoding="utf-8", errors="replace") as fh:
            rec = json.loads(fh.readline())
    except (OSError, ValueError):
        return None
    if isinstance(rec, dict) and rec.get("type") == "session" and isinstance(rec.get("id"), str):
        return rec
    return None


def subagent_session_id(agent_id: str) -> str:
    """The session id of a sub-agent's file: `agent-<id>` (its `agent-<id>.jsonl` under `subagents/`)."""
    return f"agent-{agent_id}"


def session_subagents_dir(transcript_path: str) -> str:
    """Where Claude Code keeps a session's sub-agent files: beside its transcript,
    under the transcript's name without `.jsonl`."""
    return os.path.join(os.path.splitext(transcript_path)[0], SUBAGENTS_DIR)


def subagent_transcripts(session_dir: str) -> List[str]:
    """The sub-agent transcripts under `<session_dir>/subagents/`, sorted."""
    return _agent_files(os.path.join(session_dir, SUBAGENTS_DIR))


def _agent_files(agents_dir: str) -> List[str]:
    if not os.path.isdir(agents_dir):
        return []
    return sorted(os.path.join(agents_dir, a) for a in os.listdir(agents_dir) if a.endswith(".jsonl"))


def read_shunt_log(path: str) -> List[ShuntDecision]:
    """Every decision in a gate log; a line that is not JSON or has no decision is drift."""
    decisions: List[ShuntDecision] = []
    with open(path, encoding="utf-8") as fh:
        for line_no, line in enumerate(fh, 1):
            if not line.strip():
                continue
            try:
                entry = json.loads(line)
            except ValueError:
                raise TranscriptError(f"{path}:{line_no}: shunt log line is not JSON")
            decision = entry.get("decision") if isinstance(entry, dict) else None
            if not isinstance(decision, str):
                raise TranscriptError(f"{path}:{line_no}: shunt log entry has no decision")
            tool = entry.get("tool")
            decisions.append(ShuntDecision(decision, tool if isinstance(tool, str) else None,
                                           entry.get("input"), line_no))
    return decisions


def find_shunt_log(home: str, session: str) -> Optional[str]:
    """The log the gate's hook wrote for `session` somewhere under `home` —
    `<project>/tasks/.shunt/<session>.jsonl`, the project being wherever the
    session ran. None when no gate ran; two candidates are drift."""
    parent_name, leaf_name = os.path.normpath(SHUNT_SOURCE_DIR).split(os.sep)
    name = f"{session}.jsonl"
    found: List[str] = []
    for dirpath, dirnames, filenames in os.walk(home):
        dirnames[:] = sorted(d for d in dirnames if d not in (".git", "node_modules"))
        head, leaf = os.path.split(dirpath)
        if leaf == leaf_name and os.path.basename(head) == parent_name and name in filenames:
            found.append(os.path.join(dirpath, name))
    if len(found) > 1:
        raise TranscriptError(f"{home}: {len(found)} shunt logs for session {session}: " + ", ".join(found))
    return found[0] if found else None


def _is_score(value: object) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool)


def outcome_record(*, score: object = None, passed: object = None) -> Dict[str, object]:
    """The `outcome.json` payload for a runner's `score`, else its `passed`.

    A bool is not a score: `{"score": true}` is refused here and by `read_outcome`."""
    if _is_score(score):
        return {"score": score}
    if isinstance(passed, bool):
        return {"pass": passed}
    raise TranscriptError("run has neither score nor passed")


def write_outcome(run_dir: str, record: Dict[str, object]) -> None:
    """Write a record `outcome_record` made."""
    with open(os.path.join(run_dir, OUTCOME_FILE), "w", encoding="utf-8") as fh:
        json.dump(record, fh)


def read_outcome(run_dir: str) -> Optional[float]:
    """The run's outcome as 0..1, None when the runner recorded none."""
    path = os.path.join(run_dir, OUTCOME_FILE)
    if not os.path.exists(path):
        return None
    with open(path, encoding="utf-8") as fh:
        try:
            data = json.load(fh)
        except ValueError:
            raise TranscriptError(f"{path}:1: {OUTCOME_FILE} is not JSON")
    if isinstance(data, dict):
        if _is_score(data.get("score")):
            return float(data["score"])
        if isinstance(data.get("pass"), bool):
            return 1.0 if data["pass"] else 0.0
    raise TranscriptError(f"{path}:1: {OUTCOME_FILE} has neither score nor pass")


def _block_text(content: object) -> str:
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        return "".join(part.get("text", "") for part in content
                       if isinstance(part, dict) and part.get("type") == "text")
    return ""


_NUMBERED_LINE = re.compile(r"^\s*(\d+)\t")
# The harness prefixes some Read results (memory files, stale-file notes) with one
# or more <system-reminder> blocks before the numbered text.
_LEADING_REMINDERS = re.compile(r"^(?:\s*<system-reminder>.*?</system-reminder>)+\s*", re.DOTALL)


# What a null-result Read block says when no file text entered the context.
_NON_FILE_NOTES = ("Wasted call", "PDF file read:")


def _is_non_file_note(text: str) -> bool:
    """True when a block without metadata carries a note instead of file text:
    an empty file or an offset past its end (a bare reminder), an unchanged
    file ("Wasted call"), a PDF summary line, or nothing at all (an image)."""
    rest = _LEADING_REMINDERS.sub("", text, count=1).strip()
    return rest == "" or rest.startswith(_NON_FILE_NOTES)


def _numbered_lines(text: str) -> Optional[Tuple[int, int]]:
    """(first line number, line count) when `text` is the Read tool's `cat -n` output."""
    lines = _LEADING_REMINDERS.sub("", text, count=1).split("\n")
    first = _NUMBERED_LINE.match(lines[0]) if lines and lines[0] else None
    if first is None or not all(_NUMBERED_LINE.match(l) for l in lines if l):
        return None
    return int(first.group(1)), sum(1 for l in lines if l)


def _context_size(usage: object) -> Optional[int]:
    if not isinstance(usage, dict):
        return None
    total = 0
    for key in ("input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens"):
        value = usage.get(key, 0)
        total += value if isinstance(value, int) else 0
    return total


@dataclass
class _TranscriptBuilder:
    """The state one parse accumulates; `finish()` returns the `Transcript` and
    this scratch (use index, held results, calls, seen message ids) goes with it."""

    path: str
    is_subagent: bool
    tool_uses: List[ToolUse] = field(default_factory=list)
    results: Dict[str, ToolResult] = field(default_factory=dict)
    malformed: int = 0
    compactions: int = 0
    final_context: Optional[int] = None
    first_context: Optional[int] = None
    first_timestamp: Optional[str] = None
    last_timestamp: Optional[str] = None
    total_tokens: int = 0
    usage_by_model: Dict[str, Dict[str, int]] = field(default_factory=dict)
    prompts: List[Utterance] = field(default_factory=list)
    assistant_texts: List[Utterance] = field(default_factory=list)
    slash_commands: List[Utterance] = field(default_factory=list)
    compaction_lines: List[int] = field(default_factory=list)
    compact_summary_bytes: int = 0
    no_usage_messages: int = 0
    uses_by_id: Dict[str, ToolUse] = field(default_factory=dict)
    pending: Dict[str, RawResult] = field(default_factory=dict)
    calls: Dict[str, Call] = field(default_factory=dict)
    message_ids: Set[str] = field(default_factory=set)
    # Codex: the latest `turn_context` model, the last cumulative `token_count`, and
    # the usage counted from `token_count` growth, used when no `token_usage_record` came
    codex_model: str = "unknown"
    codex_total: Dict[str, int] = field(default_factory=dict)
    codex_count_usage: Dict[str, Dict[str, int]] = field(default_factory=dict)
    codex_prompt_kind: Optional[str] = None
    model: str = "unknown"    # Pi: the last assistant turn's model, billed for usage that names none
    started: Optional[str] = None    # Pi: the header's timestamp; an entry before it was copied by a fork

    def finish(self) -> Transcript:
        if not self.usage_by_model and self.codex_count_usage:    # an older rollout: no per-response records
            self.usage_by_model = self.codex_count_usage
            self.total_tokens = sum(sum(c.values()) for c in self.codex_count_usage.values())
        self.pending.clear()    # a result whose use never came is in `results` and nowhere else
        for use in self.tool_uses:
            if use.name in CLASSIFIED_TOOLS and use.id not in self.results:
                _classify(self, use, None)    # unanswered: the session ended, or the harness never replied
        own = [u for u in self.tool_uses if _is_own(self.is_subagent, u)]
        own_calls = tuple(self.calls[u.id] for u in own if u.id in self.calls)
        largest = (0, "")
        for use in own:
            result = self.results.get(use.id)
            if result is not None and result.bytes > largest[0]:
                largest = (result.bytes, use.subject)
        return Transcript(
            self.path, session_id(self.path), self.is_subagent, self.tool_uses, self.results,
            self.malformed, self.compactions, self.final_context, self.first_context, self.first_timestamp,
            self.last_timestamp, self.total_tokens, self.usage_by_model,
            self.prompts, self.assistant_texts, self.slash_commands,
            tuple(self.compaction_lines), self.compact_summary_bytes, self.no_usage_messages,
            _reads=tuple(self.calls[u.id] for u in self.tool_uses if u.name == "Read"),
            _shell_reads=tuple(c for c in own_calls if isinstance(c, ShellRead)),
            _grep_calls=tuple(c for c in own_calls if isinstance(c, GrepCall)),
            _agent_calls=tuple(c for c in own_calls if isinstance(c, AgentCall)),
            _own_calls=own_calls, _largest_own_result=largest)


def parse_transcript(path: str, is_subagent: Optional[bool] = None) -> Transcript:
    """Stream one JSONL transcript into its metadata, its Reads, shell reads,
    Greps and Agent calls classified.

    A Read block or a completed Agent result the module cannot read raises
    `TranscriptDrift` here, so a returned `Transcript` is a readable one."""
    if is_subagent is None:
        is_subagent = SUBAGENTS_DIR in path.replace("\\", "/").split("/")
    b = _TranscriptBuilder(path, is_subagent)
    absorb: Optional[Callable[[_TranscriptBuilder, dict, int], None]] = _absorb_pi if pi_header(path) else None
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line_no, line in enumerate(fh, 1):
            line = line.strip()
            if not line:
                continue
            try:
                rec = json.loads(line)
            except ValueError:
                b.malformed += 1
                continue
            if not isinstance(rec, dict):
                b.malformed += 1
                continue
            if absorb is None:    # the first record says which harness wrote the file
                absorb = _absorb_codex if rec.get("type") == "session_meta" else _absorb
            absorb(b, rec, line_no)
    return b.finish()


def parse_session(parent_path: str, subagent_paths: List[str]) -> SessionReads:
    """A main-loop transcript and its sub-agent files, parsed and assembled once."""
    parent = parse_transcript(parent_path, is_subagent=False)
    agents = [parse_transcript(p, is_subagent=True) for p in subagent_paths]
    counted = [r for t in (parent, *agents) for r in t.counted_subagent_reads()]
    return SessionReads(parent, agents, counted, parent.malformed + sum(a.malformed for a in agents))


def _classify(b: _TranscriptBuilder, use: ToolUse, raw: Optional[RawResult]) -> None:
    """Classify one tool use from its input and (when answered) its result, and keep the call.

    Every Read is kept, whichever context made it; a Bash, Grep or Agent use
    only when it is this file's own. A Bash that printed no file whole is no call."""
    if use.name not in CLASSIFIED_TOOLS:
        return
    if use.name == "Read":
        b.calls[use.id] = classify_read(use, raw, b.path)
    elif not _is_own(b.is_subagent, use):
        return
    elif use.name == "Bash":
        shell = classify_shell_read(use, raw)
        if shell is not None:
            b.calls[use.id] = shell
    elif use.name == "Grep":
        b.calls[use.id] = classify_grep(use, raw)
    elif use.name == "Agent":
        b.calls[use.id] = classify_agent(use, raw, b.path)


def _absorb(b: _TranscriptBuilder, rec: dict, line_no: int) -> None:
    ts = rec.get("timestamp")
    if isinstance(ts, str):
        b.first_timestamp = b.first_timestamp or ts
        b.last_timestamp = ts    # every line, sidechain included: wall time
    kind = rec.get("type")
    if kind not in ("assistant", "user", "system"):
        return    # an api-request-blob copies the request, uuid-less and with no isSidechain
    sidechain = b.is_subagent or rec.get("isSidechain") is True
    inline_sidechain = sidechain and not b.is_subagent
    if kind == "system":
        if rec.get("subtype") == "compact_boundary" and not inline_sidechain:
            b.compactions += 1
            b.compaction_lines.append(line_no)
        return
    message = rec.get("message")
    if not isinstance(message, dict):
        return
    content = message.get("content")
    if rec.get("isCompactSummary") is True and not inline_sidechain:
        b.compact_summary_bytes += len(_block_text(content).encode("utf-8"))
    if kind == "assistant" and not inline_sidechain:
        usage = message.get("usage")
        size = _context_size(usage)
        if size is not None:
            b.final_context = size
            if b.first_context is None:
                b.first_context = size
        # One API message is logged as several assistant records, one per content
        # block, each carrying the whole message's usage: count a message id once.
        message_id = message.get("id")
        if message_id not in b.message_ids:    # an id-less record counts on its own
            if isinstance(message_id, str):
                b.message_ids.add(message_id)
            if not isinstance(usage, dict) and message.get("model") != "<synthetic>":
                b.no_usage_messages += 1
            _bill(b, _model_key(message, usage), billed_tokens(usage))
    if not inline_sidechain:
        _absorb_text(b, kind, rec, content, ts if isinstance(ts, str) else None)
    if not isinstance(content, list):
        return
    results = [b for b in content if isinstance(b, dict) and b.get("type") == "tool_result"]
    for block in content:
        if not isinstance(block, dict):
            continue
        if block.get("type") == "tool_use" and str(block.get("id")) not in b.uses_by_id:
            # a resumed session re-logs a record: first wins, use and result
            use = ToolUse(str(block.get("id")), str(block.get("name")),
                          block.get("input") if isinstance(block.get("input"), dict) else {},
                          line_no, ts if isinstance(ts, str) else None, sidechain)
            b.uses_by_id[use.id] = use
            b.tool_uses.append(use)
            held = b.pending.pop(use.id, None)
            if held is not None:
                _classify(b, use, held)    # its result was logged first
    # `toolUseResult` sits beside the message, one per record, so it belongs to a
    # record with one result block; several blocks never carry one (a record
    # that did would be drift), and their Reads fall back to the block text.
    structured = rec.get("toolUseResult")
    if len(results) > 1 and structured is not None:
        raise TranscriptDrift(b.path, line_no, "several tool_result blocks share one toolUseResult")
    for block in results:
        tid = str(block.get("tool_use_id"))
        if tid in b.results:
            continue
        raw = RawResult(tid, _block_text(block.get("content")), structured, block.get("is_error") is True, line_no)
        b.results[tid] = raw.kept()
        use = b.uses_by_id.get(tid)
        if use is not None:
            _classify(b, use, raw)    # the block text and toolUseResult go out of scope with this line
        else:
            b.pending[tid] = raw     # held until its use arrives


def codex_billed_tokens(usage: object) -> Dict[str, int]:
    """A Codex usage object by `BILLING_CLASSES`: its `input_tokens` include the
    cached and cache-written ones, its `output_tokens` the reasoning ones."""
    read, written = _count(usage, "cached_input_tokens"), _count(usage, "cache_write_input_tokens")
    return {"input": max(0, _count(usage, "input_tokens") - read - written), "cache_write_5m": written,
            "cache_write_1h": 0, "cache_read": read, "output": _count(usage, "output_tokens")}


def _add_usage(into: Dict[str, Dict[str, int]], model: str, billed: Mapping[str, int]) -> None:
    per_model = into.setdefault(model, dict.fromkeys(BILLING_CLASSES, 0))
    for cls, count in billed.items():
        per_model[cls] += count


_CODEX_CALLS = {"function_call": "arguments", "custom_tool_call": "input"}
_CODEX_OUTPUTS = ("function_call_output", "custom_tool_call_output")


def _absorb_codex(b: _TranscriptBuilder, rec: dict, line_no: int) -> None:
    """One Codex rollout record (module docstring): usage, conversation text and tool calls."""
    ts = rec.get("timestamp") if isinstance(rec.get("timestamp"), str) else None
    if ts:
        b.first_timestamp = b.first_timestamp or ts
        b.last_timestamp = ts
    kind, payload = rec.get("type"), rec.get("payload")
    if not isinstance(payload, dict):
        return
    if kind == "turn_context" and isinstance(payload.get("model"), str) and payload["model"]:
        b.codex_model = payload["model"]
    elif kind == "token_usage_record":
        response = payload.get("response_id")
        if isinstance(response, str) and response in b.message_ids:
            return    # a resumed session re-logs a record
        if isinstance(response, str):
            b.message_ids.add(response)
        usage = payload.get("usage")
        billed = codex_billed_tokens(usage)
        size = _count(usage, "input_tokens")
        b.final_context = size
        b.first_context = size if b.first_context is None else b.first_context
        b.total_tokens += sum(billed.values())
        model = payload.get("model")
        _add_usage(b.usage_by_model, model if isinstance(model, str) and model else b.codex_model, billed)
    elif kind == "event_msg":
        _absorb_codex_event(b, payload, ts)
    elif kind == "response_item":
        _absorb_codex_item(b, payload, line_no, ts)


def _absorb_codex_event(b: _TranscriptBuilder, payload: dict, ts: Optional[str]) -> None:
    kind = payload.get("type")
    if kind == "token_count":
        info = payload.get("info")
        total = info.get("total_token_usage") if isinstance(info, dict) else None
        if not isinstance(total, dict):
            return    # Codex logs a count with no info before the first response
        now = {k: _count(total, k) for k in
               ("input_tokens", "cached_input_tokens", "cache_write_input_tokens", "output_tokens")}
        grown = {k: now[k] - b.codex_total.get(k, 0) for k in now}
        if any(v < 0 for v in grown.values()):
            grown = now    # the total went back: a resumed session counts afresh from zero
        b.codex_total = now
        if any(grown.values()):    # a repeated count adds nothing
            _add_usage(b.codex_count_usage, b.codex_model, codex_billed_tokens(grown))
    elif kind == "user_message" and isinstance(payload.get("message"), str):
        _codex_prompt(b, kind, payload["message"], ts)
    elif kind == "item_completed":
        item = payload.get("item")
        if isinstance(item, dict) and item.get("type") == "UserMessage":
            _codex_prompt(b, kind, "".join(c.get("text", "") for c in item.get("content") or ()
                                           if isinstance(c, dict) and isinstance(c.get("text"), str)), ts)


def _codex_prompt(b: _TranscriptBuilder, kind: str, text: str, ts: Optional[str]) -> None:
    """Keep a prompt from the first event kind that carried one: a Codex that logs
    both `user_message` and `item_completed` records each prompt in both."""
    b.codex_prompt_kind = b.codex_prompt_kind or kind
    if kind == b.codex_prompt_kind and text.strip():
        b.prompts.append(Utterance(ts, text))


def _absorb_codex_item(b: _TranscriptBuilder, payload: dict, line_no: int, ts: Optional[str]) -> None:
    kind = payload.get("type")
    if kind == "message" and payload.get("role") == "assistant":
        for block in payload.get("content") or ():
            if isinstance(block, dict) and block.get("type") == "output_text" and isinstance(block.get("text"), str):
                b.assistant_texts.append(Utterance(ts, block["text"]))
    elif kind in _CODEX_CALLS:
        call = str(payload.get("call_id"))
        if call in b.uses_by_id:
            return
        raw = payload.get(_CODEX_CALLS[kind])
        try:
            parsed = json.loads(raw) if kind == "function_call" and isinstance(raw, str) else {"input": raw}
        except ValueError:
            parsed = {"arguments": raw}
        use = ToolUse(call, str(payload.get("name")), parsed if isinstance(parsed, dict) else {"arguments": raw},
                      line_no, ts, False)
        b.uses_by_id[call] = use
        b.tool_uses.append(use)
    elif kind in _CODEX_OUTPUTS:
        call = str(payload.get("call_id"))
        if call not in b.results:
            output = payload.get("output")
            text = output if isinstance(output, str) else json.dumps(output)
            b.results[call] = RawResult(call, text, None, False, line_no).kept()


_COMMAND_NAME = re.compile(r"<command-name>\s*([^<\s]+)\s*</command-name>")
_PI_SKILL = re.compile(r'\A<skill name="([^"]+)"')
#: Pi entries other than a `message` whose `usage` is billed: an extension's
#: model work, and the summaries a compaction or a branch switch generates.
_PI_BILLED_ENTRIES = ("usage", "compaction", "branch_summary")


def _absorb_pi(b: _TranscriptBuilder, rec: dict, line_no: int) -> None:
    """One Pi session entry; the header line gives only its start time (`session_id` reads its id).

    Every entry the session wrote is billed, an abandoned branch's included: Pi
    keeps them all in one file, and the provider billed each. A `/fork`,
    `/clone` or `--fork` session opens with a copy of its parent's path, each
    entry keeping its own timestamp, which is before the new header's: those
    are the parent's turns, billed in the parent's file, so they are skipped
    whole. Usage that names no model (a compaction's, a tool's nested work) is
    billed to the model of the last assistant turn before it."""
    ts = rec.get("timestamp") if isinstance(rec.get("timestamp"), str) else None
    kind = rec.get("type")
    if kind == "session":
        b.started = ts
    elif ts and b.started and _copied(ts, b.started):
        return
    if ts:
        b.first_timestamp = b.first_timestamp or ts
        b.last_timestamp = ts
    if kind == "compaction":
        b.compactions += 1
        b.compaction_lines.append(line_no)
        b.compact_summary_bytes += len(str(rec.get("summary", "")).encode("utf-8"))
    if kind in _PI_BILLED_ENTRIES:
        model = rec.get("model")
        _bill_pi(b, model if isinstance(model, str) and model else b.model, rec.get("usage"))
        return
    message = rec.get("message") if kind == "message" else None
    if not isinstance(message, dict):
        return
    role, content = message.get("role"), message.get("content")
    if role == "assistant":
        model, usage = message.get("model"), message.get("usage")
        if isinstance(model, str) and model:
            b.model = model
        if not isinstance(usage, dict):
            b.no_usage_messages += 1
        else:
            b.final_context = sum(_count(usage, k) for k in ("input", "cacheRead", "cacheWrite"))
            b.first_context = b.final_context if b.first_context is None else b.first_context
        _bill_pi(b, b.model, usage)
        for block in content if isinstance(content, list) else ():
            if not isinstance(block, dict):
                continue
            if block.get("type") == "text" and isinstance(block.get("text"), str):
                b.assistant_texts.append(Utterance(ts, block["text"]))
            elif block.get("type") == "toolCall":
                args = block.get("arguments")
                use = ToolUse(str(block.get("id")), str(block.get("name")), args if isinstance(args, dict) else {},
                              line_no, ts, False)
                b.tool_uses.append(use)
    elif role == "user":
        text = _block_text(content)
        if text.strip():
            b.prompts.append(Utterance(ts, text))
            skill = _PI_SKILL.match(text)
            if skill:
                b.slash_commands.append(Utterance(ts, skill.group(1)))
    elif role == "toolResult":
        _bill_pi(b, b.model, message.get("usage"))


def _bill_pi(b: _TranscriptBuilder, model: str, usage: object) -> None:
    _bill(b, model, pi_billed_tokens(usage))


def _bill(b: _TranscriptBuilder, model: str, billed: Mapping[str, int]) -> None:
    """Add one API message's billed tokens to the file's total and to its model's row."""
    b.total_tokens += sum(billed.values())
    if any(billed.values()):    # Claude Code's `<synthetic>` turns bill nothing
        per_model = b.usage_by_model.setdefault(model, dict.fromkeys(BILLING_CLASSES, 0))
        for cls, count in billed.items():
            per_model[cls] += count


def _copied(ts: str, started: str) -> bool:
    """True when an entry's timestamp is before its session's header: a fork's copy."""
    at, start = parse_instant(ts), parse_instant(started)
    return at is not None and start is not None and at < start


def parse_instant(text: object) -> Optional[datetime]:
    """An aware datetime from an ISO 8601 instant with an offset or `Z`, else None."""
    if not isinstance(text, str) or not text:
        return None
    try:
        value = datetime.fromisoformat(text.replace("Z", "+00:00") if text.endswith("Z") else text)
    except ValueError:
        return None
    return value if value.tzinfo is not None else None


def pi_billed_tokens(usage: object) -> Dict[str, int]:
    """A Pi `usage` object by `BILLING_CLASSES`: `cacheWrite1h` is the one-hour
    part of `cacheWrite`, and `reasoning` is already inside `output`."""
    written = _count(usage, "cacheWrite")
    hour = min(written, _count(usage, "cacheWrite1h"))
    return {"input": _count(usage, "input"), "cache_write_5m": written - hour, "cache_write_1h": hour,
            "cache_read": _count(usage, "cacheRead"), "output": _count(usage, "output")}



def _absorb_text(b: _TranscriptBuilder, kind: str, rec: dict, content: object, ts: Optional[str]) -> None:
    """Keep the conversation text of the file's own context: a user message that is
    not a tool result or a harness note (`isMeta`), and an assistant turn's text blocks."""
    if kind == "assistant":
        for block in content if isinstance(content, list) else ():
            if isinstance(block, dict) and block.get("type") == "text" and isinstance(block.get("text"), str):
                b.assistant_texts.append(Utterance(ts, block["text"]))
        return
    if rec.get("isMeta") is True:
        return
    if isinstance(content, list) and any(isinstance(x, dict) and x.get("type") == "tool_result" for x in content):
        return
    text = _block_text(content)
    if not text.strip():
        return
    b.prompts.append(Utterance(ts, text))
    command = _COMMAND_NAME.search(text)
    if command:
        b.slash_commands.append(Utterance(ts, command.group(1)))


def _count(mapping: object, key: str) -> int:
    value = mapping.get(key, 0) if isinstance(mapping, dict) else 0
    return value if isinstance(value, int) and value >= 0 else 0


def billed_tokens(usage: object) -> Dict[str, int]:
    """Every token an API message was billed, by `BILLING_CLASSES`.

    `usage.cache_creation` splits the writes by cache lifetime; a write it does
    not place in the one-hour class (or a transcript without the split) is a
    five-minute write, the API's default lifetime."""
    written = _count(usage, "cache_creation_input_tokens")
    hour = min(written, _count(usage.get("cache_creation") if isinstance(usage, dict) else None,
                               "ephemeral_1h_input_tokens"))
    return {"input": _count(usage, "input_tokens"), "cache_write_5m": written - hour,
            "cache_write_1h": hour, "cache_read": _count(usage, "cache_read_input_tokens"),
            "output": _count(usage, "output_tokens")}


def _model_key(message: dict, usage: object) -> str:
    """The model an API message ran on, `/fast` added when it ran in fast mode (priced apart)."""
    model = message.get("model")
    name = model if isinstance(model, str) and model else "unknown"
    return name + FAST_SUFFIX if isinstance(usage, dict) and usage.get("speed") == "fast" else name


def session_usage(parent: str, subagent_paths: Sequence[str]) -> Dict[str, Dict[str, int]]:
    """Billed tokens per model and class across a session's main loop and its sub-agent files.

    Each file counts only its own turns, so nothing is counted twice. An older
    transcript that logs a sub-agent inline, with no file of its own, leaves
    that sub-agent's turns out, as every other total here does."""
    return merge_usage(t.usage_by_model for t in (
        parse_transcript(parent, is_subagent=False),
        *(parse_transcript(p, is_subagent=True) for p in subagent_paths)))


def merge_usage(usages: Iterable[Mapping[str, Mapping[str, int]]]) -> Dict[str, Dict[str, int]]:
    """Several `{model: {billing class: tokens}}` maps summed into one."""
    total: Dict[str, Dict[str, int]] = {}
    for usage in usages:
        for model, counts in usage.items():
            into = total.setdefault(model, dict.fromkeys(BILLING_CLASSES, 0))
            for cls, count in counts.items():
                into[cls] += count
    return total


def find_session(session: str, config_dir: Optional[str] = None) -> Optional[Tuple[str, List[str]]]:
    """A Claude Code session's main-loop transcript and its sub-agent files, or None.

    Claude Code keeps `<config>/projects/<project>/<session>.jsonl`, where
    `<config>` is `CLAUDE_CONFIG_DIR` or `~/.claude`. A session id that is not a
    plain name finds nothing."""
    if not SESSION_ID_RE.fullmatch(session):
        return None
    root = config_dir or os.environ.get("CLAUDE_CONFIG_DIR") or os.path.join(os.path.expanduser("~"), ".claude")
    projects = os.path.join(root, "projects")
    for project in sorted(os.listdir(projects)) if os.path.isdir(projects) else []:
        path = os.path.join(projects, project, session + ".jsonl")
        if os.path.isfile(path):
            return path, _agent_files(session_subagents_dir(path))
    return None


def classify_read(tool_use: ToolUse, result: Optional[RawResult], path: str) -> Read:
    """Whole-file, ranged or excluded, from the input plus `toolUseResult.file`."""
    file_path = tool_use.input.get("file_path")
    if result is None or result.is_error or isinstance(result.structured, str):
        # Unanswered, or an error message — nothing entered the context. A call
        # the harness could not parse (`__unparsedToolInput`) has no file_path.
        return Read(tool_use, file_path if isinstance(file_path, str) else "", "excluded", False, 0, 0)
    if not isinstance(file_path, str):
        raise TranscriptDrift(path, tool_use.line_no, "Read input has no file_path")
    excluded = Read(tool_use, file_path, "excluded", False, 0, 0)
    ranged = "offset" in tool_use.input or "limit" in tool_use.input
    kind = "ranged" if ranged else "whole"
    structured = result.structured
    if structured is None:
        # Older transcripts carry no `toolUseResult` beside a Read; the block
        # text is the tool's `cat -n` output, so the lines are counted from it
        # and the total is unknown — a whole-file read is taken at its line count.
        numbered = _numbered_lines(result.text)
        if numbered is None:
            if _is_non_file_note(result.text):
                return excluded    # unchanged, empty, PDF or image: no file text entered
            raise TranscriptDrift(path, result.line_no, "Read result has no metadata and its text is not numbered lines")
        return Read(tool_use, file_path, kind, False, result.bytes, numbered[1])
    if not isinstance(structured, dict):
        raise TranscriptDrift(path, result.line_no, "Read result is not an object, a string or null")
    result_type = structured.get("type")
    if result_type in EXCLUDED_RESULT_TYPES:
        return excluded
    file_block = structured.get("file")
    if result_type != "text" or not isinstance(file_block, dict) \
            or any(k not in file_block for k in _TEXT_FILE_KEYS) \
            or not isinstance(file_block["content"], str):
        raise TranscriptDrift(path, result.line_no, f"Read result of type {result_type!r} has no readable file block")
    num_lines, total_lines = int(file_block["numLines"]), int(file_block["totalLines"])
    truncated = not ranged and (num_lines < total_lines or file_block.get("truncatedByTokenCap") is True)
    return Read(tool_use, file_path, kind, truncated, result.bytes, total_lines)


def classify_grep(tool_use: ToolUse, result: Optional[RawResult]) -> GrepCall:
    context, head_limit = tool_use.input.get("-C"), tool_use.input.get("head_limit")
    return GrepCall(tool_use, normalize_path(str(tool_use.input.get("path", ""))),
                    context if isinstance(context, int) else None,
                    head_limit if isinstance(head_limit, int) else None,
                    result.bytes if result is not None else None)


def classify_agent(tool_use: ToolUse, result: Optional[RawResult], path: str) -> AgentCall:
    """The text an Agent call named paths in, and the counters its result carries.

    An async launch has an object result with no counters; a `completed` result
    without them is drift, and an unanswered or errored call is not."""
    parts = [str(tool_use.input.get("prompt", ""))]
    tokens: Optional[int] = None
    tool_uses: Optional[int] = None
    agent_id: Optional[str] = None
    structured = result.structured if result is not None else None
    if isinstance(structured, dict):
        content = structured.get("content")
        if isinstance(content, list):
            parts += [str(p.get("text", "")) for p in content if isinstance(p, dict)]
        elif isinstance(content, str):
            parts.append(content)
        counters = (structured.get("totalTokens"), structured.get("totalToolUseCount"))
        tokens, tool_uses = (c if isinstance(c, int) else None for c in counters)
        if isinstance(structured.get("agentId"), str):
            agent_id = structured["agentId"]
        if structured.get("status") == "completed" and None in (tokens, tool_uses):
            raise TranscriptDrift(path, result.line_no,
                                  "completed Agent result has no totalTokens and totalToolUseCount")
    return AgentCall(tool_use, "\n".join(parts), tokens, tool_uses, agent_id)


def classify_shell_read(tool_use: ToolUse, result: Optional[RawResult]) -> Optional[ShellRead]:
    """The files a `Bash` use printed whole, or None when it printed none or never answered."""
    files = bare_shell_reads(str(tool_use.input.get("command", "")))
    if not files or result is None:
        return None
    return ShellRead(tool_use, tuple(normalize_path(f) for f in files), result.bytes)


SHELL_READERS = frozenset({"cat", "head", "tail", "less", "more"})
_SEGMENT_SPLITTERS = (";", "&&", "||", "\n")
_NOT_BARE = ("|", ">", "<", "$(", "`")
# Per command, the short options that take the next word as their argument;
# every other option is a bare flag (`cat -n f` numbers lines, it takes no count).
_ARG_OPTIONS = {"head": frozenset({"-n", "-c"}), "tail": frozenset({"-n", "-c"})}


def _split_segments(command: str) -> List[str]:
    """Split on `;`, `&&`, `||` and newlines outside quotes; `|` stays inside its segment."""
    segments, buf, quote, i = [], [], None, 0
    while i < len(command):
        ch = command[i]
        if quote:
            buf.append(ch)
            if ch == quote:
                quote = None
            i += 1
            continue
        if ch in ("'", '"'):
            quote = ch
            buf.append(ch)
            i += 1
            continue
        for sep in _SEGMENT_SPLITTERS:
            if command.startswith(sep, i):
                segments.append("".join(buf))
                buf = []
                i += len(sep)
                break
        else:
            buf.append(ch)
            i += 1
    segments.append("".join(buf))
    return [s.strip() for s in segments if s.strip()]


def _words(segment: str) -> List[str]:
    """Whitespace split that honours quotes and keeps backslashes literal (Windows paths)."""
    words, buf, quote = [], [], None
    for ch in segment:
        if quote:
            if ch == quote:
                quote = None
            else:
                buf.append(ch)
        elif ch in ("'", '"'):
            quote = ch
        elif ch.isspace():
            if buf:
                words.append("".join(buf))
                buf = []
        else:
            buf.append(ch)
    if buf:
        words.append("".join(buf))
    return words


def _is_print_range(script: str) -> bool:
    body = script[:-1] if script.endswith("p") else ""
    return bool(body) and all(c.isdigit() or c in ",$" for c in body)


#: Words that only wrap the command a segment runs: an interpreter, a timer, an
#: environment edit. `runs_command` looks past them.
_WRAPPERS = ("bash", "sh", "time", "nice", "command", "exec")
_ARG_WRAPPERS = {"timeout": 1, "env": 0}
_REDIRECT = re.compile(r"^(?:\d*|&)(?:>>?|<)")


def _core_words(words: List[str]) -> List[str]:
    """`words` without leading wrappers, `VAR=value` assignments, `env` options and redirections."""
    i = 0
    while i < len(words):
        w = words[i]
        if "=" in w and not w.startswith("-") and w.split("=", 1)[0].isidentifier():
            i += 1
        elif w in _WRAPPERS:
            i += 1
        elif w in _ARG_WRAPPERS:
            i += 1 + _ARG_WRAPPERS[w]
            while i < len(words) and words[i].startswith("-"):
                i += 2 if words[i] in ("-u", "--unset", "-s", "--signal", "-k", "--kill-after") else 1
        else:
            break
    core, skip = [], False
    for w in words[i:]:
        if skip:
            skip = False
        elif _REDIRECT.match(w):
            skip = _REDIRECT.sub("", w) == ""    # a bare operator: the next word is its target
        else:
            core.append(w)
    return core


def runs_command(command: str, declared: str) -> bool:
    """True when a segment of `command` runs `declared` itself — the same words
    after wrappers, with nothing added but flags and their values. A run narrowed
    to named files (`tests/run.sh tests/test-x.sh`) or text that merely mentions
    the command (a commit message, a heredoc) is not a run of it."""
    want = _core_words(_words(declared))
    if not want:
        return False
    for segment in _split_segments(command):
        core = _core_words(_words(segment))
        if core[:len(want)] != want:
            continue
        extra = core[len(want):]
        if all(w.startswith("-") or w.isdigit() for w in extra):
            return True
    return False


def bare_shell_reads(command: str) -> List[str]:
    """The files a Bash command prints whole into the context, one entry per file.

    `cat f`, `head f`, `tail f`, `less f`, `more f` and `sed -n '1,$p' f` count;
    every file of a chained command (`cat a; cat b`) counts. A segment that is
    piped, redirected, substituted or fed a heredoc delivers nothing to the
    context and is skipped (specs/read-shunt-baseline.md § Behavior, AC3).
    """
    files: List[str] = []
    for segment in _split_segments(command):
        if any(marker in segment for marker in _NOT_BARE):
            continue
        words = _words(segment)
        if not words:
            continue
        name = os.path.basename(words[0])
        if name == "sed":
            rest = [w for w in words[1:] if w != "-n"]
            if rest and _is_print_range(rest[0]):
                files.extend(rest[1:])
            continue
        if name not in SHELL_READERS:
            continue
        rest = words[1:]
        arg_options = _ARG_OPTIONS.get(name, frozenset())
        while rest and rest[0].startswith("-"):
            opt = rest.pop(0)
            if opt in arg_options and rest:
                rest.pop(0)
        files.extend(rest)
    return files


def markdown_table(headers: Sequence[str], rows: Sequence[Sequence[str]]) -> str:
    """A header line, its rule line and one line per row."""
    def line(cells: Sequence[str]) -> str:
        return "| " + " | ".join(cells) + " |"
    rule = "|" + "|".join("---" for _ in headers) + "|"
    return "\n".join([line(headers), rule, *(line(row) for row in rows)])


def run(main: Callable[[], object]) -> int:
    """Run a CLI body; a TranscriptError is reported on stderr, prefixed with the CLI's name, and becomes exit 2."""
    try:
        code = main()
    except TranscriptError as exc:
        name = os.path.basename(sys.argv[0])
        print(f"{name[:-3] if name.endswith('.py') else name}: {exc}", file=sys.stderr)
        return exc.exit_code
    return code if isinstance(code, int) else 0
