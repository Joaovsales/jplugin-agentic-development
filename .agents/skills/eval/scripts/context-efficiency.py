#!/usr/bin/env python3
"""context-efficiency.py — the session-efficiency baseline of issue #589 over
one `claude plugin eval --json` result whose runs were kept with `--keep-temp`.

    context-efficiency.py RESULT.json [--json]

For every run it finds the session transcript in the kept home that the run's
`tracePath` names (`<home>/config/projects/*/*.jsonl`, sub-agents beside it)
and measures, from the transcript and never from what the run said:

  reads       parent `Read` uses that delivered file text, plus bare shell reads
  rereads     reads of a path the session already read, split in two:
                necessary  the path was written since (Edit, Write, MultiEdit,
                           NotebookEdit, or a Bash command naming it), a
                           compaction fell in between, or a different range
                redundant  the same range of an unchanged file, no compaction
              A reread the harness answered with its "file unchanged" stub
              carries no text; it is counted as `stub`, not as a reread.
  first ctx   the parent's first-turn context: what it paid before any work
  compactions `compact_boundary` records in the parent
  handoff     bytes handed between contexts: each `Agent` prompt plus its
              result text, and each compaction summary
  unknown     usage the transcript cannot account for: API messages with no
              usage, tokens on a model `token_cost.py` cannot price, and the
              runner's `costUsd` minus the transcript's priced cost

Then one row per case and arm with the means. Savings are never inferred from
size alone: the table carries each run's score beside its counts. Exit 2 when a
run's home or transcript is missing.
"""

from __future__ import annotations

import argparse
import glob
import json
import os
import sys
from dataclasses import asdict, dataclass
from typing import Dict, List, Optional, Tuple

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import read_transcript as rt  # noqa: E402
import token_cost  # noqa: E402

WRITE_TOOLS = ("Edit", "Write", "MultiEdit", "NotebookEdit")


@dataclass
class RunMetrics:
    case: str
    arm: str
    score: float
    runner_cost: float
    reads: int
    shell_reads: int
    stubs: int
    rereads_necessary: int
    rereads_redundant: int
    first_context: Optional[int]
    compactions: int
    handoff_bytes: int
    agent_calls: int
    no_usage_messages: int
    unpriced_tokens: int
    transcript_cost: Optional[float]
    cost_gap: Optional[float]


def _home(trace_path: str) -> str:
    """The kept home a run's `<home>/out/trace.jsonl` sits in."""
    return os.path.dirname(os.path.dirname(trace_path))


def _session_files(home: str) -> Tuple[str, List[str]]:
    parents = [p for p in glob.glob(os.path.join(home, "config", "projects", "*", "*.jsonl"))
               if os.path.basename(p) != rt.SHUNT_LOG]
    if len(parents) != 1:
        raise rt.TranscriptError(f"{home}: expected one session transcript, found {len(parents)}")
    return parents[0], rt.subagent_transcripts(rt.session_subagents_dir(parents[0]))


def _touches(use: rt.ToolUse, path: str) -> bool:
    """Whether a tool use may have changed `path`: a write tool on it, or a Bash
    command naming it (counted as a change: the command may edit the file)."""
    if use.name in WRITE_TOOLS:
        return rt.normalize_path(str(use.input.get("file_path", ""))) == path
    if use.name == "Bash":
        command = str(use.input.get("command", ""))
        return path in command or os.path.basename(path) in command
    return False


def _range(read: rt.Read) -> Tuple[object, object]:
    return read.tool_use.input.get("offset"), read.tool_use.input.get("limit")


def _rereads(t: rt.Transcript, boundaries: List[int]) -> Tuple[int, int, int, int]:
    """(file-text reads, unchanged stubs, necessary rereads, redundant rereads)."""
    uses = t.own_tool_uses()
    last: Dict[str, rt.Read] = {}
    reads = stubs = necessary = redundant = 0
    for read in t.own_reads():
        if not read.path:
            continue
        path = read.norm_path
        if read.is_excluded:
            stubs += 1 if path in last else 0
            continue
        reads += 1
        prior = last.get(path)
        if prior is not None:
            lo, hi = prior.tool_use.line_no, read.tool_use.line_no
            changed = any(lo < u.line_no < hi and _touches(u, path) for u in uses)
            compacted = any(lo < b < hi for b in boundaries)
            if changed or compacted or _range(prior) != _range(read):
                necessary += 1
            else:
                redundant += 1
        last[path] = read
    return reads, stubs, necessary, redundant


def measure(case: str, arm: str, run: dict) -> RunMetrics:
    parent, subagents = _session_files(_home(run["tracePath"]))
    session = rt.parse_session(parent, subagents)
    t = session.parent
    reads, stubs, necessary, redundant = _rereads(t, list(t.compaction_lines))
    agents = [a for a in t.agent_calls() if not a.tool_use.sidechain]
    handoff = t.compact_summary_bytes + sum(len(a.named_text.encode()) for a in agents)
    usage = rt.session_usage(parent, subagents)
    unpriced = sum(sum(c.values()) for m, c in usage.items() if token_cost.price(m) is None)
    priced, _ = token_cost.estimate({m: c for m, c in usage.items() if token_cost.price(m) is not None})
    gap = None if priced is None else run["costUsd"] - priced
    return RunMetrics(case, arm, float(run["score"]), run["costUsd"], reads,
                      sum(1 for s in t.shell_reads() if not s.tool_use.sidechain), stubs,
                      necessary, redundant, t.first_context, t.compactions, handoff, len(agents),
                      t.no_usage_messages, unpriced, priced, gap)


NUMERIC = [f for f in RunMetrics.__dataclass_fields__ if f not in ("case", "arm")]


def _mean(values: List[Optional[float]]) -> Optional[float]:
    known = [v for v in values if v is not None]
    return sum(known) / len(known) if known else None


def _fmt(value: Optional[float]) -> str:
    if value is None:
        return "-"
    return f"{value:.3f}" if abs(value - round(value)) > 1e-9 else str(int(round(value)))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("result")
    ap.add_argument("--json", action="store_true", help="print every run's metrics as JSON")
    args = ap.parse_args()
    with open(args.result, encoding="utf-8") as fh:
        result = json.load(fh)
    runs = [measure(c["name"], arm, r) for c in result["cases"] for arm, rs in c["arms"].items() for r in rs]
    if args.json:
        print(json.dumps([asdict(r) for r in runs], indent=2))
        return 0
    groups: Dict[Tuple[str, str], List[RunMetrics]] = {}
    for r in runs:
        groups.setdefault((r.case, r.arm), []).append(r)
    rows = [[case, arm, str(len(rs)), *(_fmt(_mean([getattr(r, f) for r in rs])) for f in NUMERIC)]
            for (case, arm), rs in sorted(groups.items())]
    totals = ["all", "-", str(len(runs)), *(_fmt(_mean([getattr(r, f) for r in runs])) for f in NUMERIC)]
    print(rt.markdown_table(["case", "arm", "runs", *NUMERIC], rows + [totals]))
    return 0


if __name__ == "__main__":
    sys.exit(rt.run(main))
