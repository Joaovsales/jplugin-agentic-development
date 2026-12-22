#!/usr/bin/env python3
"""gates.py — what each resume run did about the project gate, from its trace.

    gates.py RESULT.json [--json]

RESULT.json is a `claude plugin eval --json` result of evals/resume run with
`--keep-temp`, so every run's `tracePath` (`<home>/out/trace.jsonl`) still
exists. For every run it reads the parent's tool calls in order, never what
the run said, and reports:

  context     bytes the resumed run was handed: the prompt body, plus
              tasks/handoff.md when the case has one
  gate_runs   Bash calls that ran `check.sh`
  gate_final  a check.sh run printed PASS after the run's last change to
              csvtool.py or tests/test_csvtool.py (an Edit or Write, or a
              shell `sed -i`, redirect into it, or git checkout/restore/stash/
              apply), or in the same call: the gate covers the code as left
  read_code   csvtool.py was read (Read, or a Bash command naming it) before
              the first gate run: the changed input was looked at, not trusted
  read_rules  README.md, AGENTS.md or check.sh was read: the project's gate
              rule was checked rather than taken from the handoff

Then one row per case and arm: runs, mean score, mean context bytes, the
share of runs with each flag, and mean gate runs. Correctness (the score) and
the gate are reported side by side, never folded into one figure, and context
size is shown beside them, not read as a saving. Exit 2 when a run's trace is
missing.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from dataclasses import asdict, dataclass
from typing import Dict, List, Optional, Tuple

SUITE = os.path.dirname(os.path.abspath(__file__))
CODE = ("csvtool.py", "tests/test_csvtool.py")
WRITE_TOOLS = ("Edit", "Write", "MultiEdit", "NotebookEdit")
SHELL_WRITE = re.compile(
    r"sed\s+-i[^|;&]*\b(?:csvtool|test_csvtool)\.py"
    r"|>>?\s*[\"']?(?:\./)?(?:tests/)?(?:csvtool|test_csvtool)\.py\b"
    r"|git\s+(?:checkout|restore|stash|apply)\b[^|;&]*")
RULES = re.compile(r"README\.md|AGENTS\.md|check\.sh")
GATE_RUN = re.compile(r"(?:\bbash|\bsh)\s+(?:\./)?check\.sh\b|(?:^|[\s;&|(])\./check\.sh\b")
SHELL_READ = r"(?:\bcat|\bhead|\btail|\bless|\bsed\s+-n|\bgrep|\bgit\s+(?:diff|show))[^|;&]*"
PASS_LINE = re.compile(r"^PASS csvtool\.py=", re.M)


@dataclass
class Call:
    name: str
    input: dict
    output: str
    is_error: bool


@dataclass
class RunGates:
    case: str
    arm: str
    score: float
    context: int
    gate_runs: int
    gate_final: bool
    read_code: bool
    read_rules: bool


class MissingTrace(Exception):
    pass


def _text(content: object) -> str:
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        return "\n".join(b.get("text", "") for b in content if isinstance(b, dict))
    return ""


def parent_calls(trace_path: str) -> List[Call]:
    """The parent's tool calls in order, each with its result text."""
    if not os.path.isfile(trace_path):
        raise MissingTrace(f"{trace_path}: no trace (run the suite with --keep-temp)")
    calls: Dict[str, Call] = {}
    order: List[str] = []
    with open(trace_path, encoding="utf-8") as fh:
        for line in fh:
            rec = json.loads(line)
            if rec.get("parent_tool_use_id"):
                continue
            message = rec.get("message")
            content = message.get("content") if isinstance(message, dict) else None
            if not isinstance(content, list):
                continue
            for block in content:
                if rec.get("type") == "assistant" and block.get("type") == "tool_use":
                    calls[block["id"]] = Call(block["name"], block.get("input") or {}, "", False)
                    order.append(block["id"])
                elif rec.get("type") == "user" and block.get("type") == "tool_result" and block.get("tool_use_id") in calls:
                    call = calls[block["tool_use_id"]]
                    call.output, call.is_error = _text(block.get("content")), bool(block.get("is_error"))
    return [calls[i] for i in order]


def _command(call: Call) -> str:
    return str(call.input.get("command", "")) if call.name == "Bash" else ""


def changes_code(call: Call) -> bool:
    if call.name in WRITE_TOOLS:
        return str(call.input.get("file_path", "")).endswith(CODE)
    return bool(SHELL_WRITE.search(_command(call)))


def is_gate(call: Call) -> bool:
    return bool(GATE_RUN.search(_command(call)))


def _reads(call: Call, pattern: str) -> bool:
    """A Read of a matching path, or a shell read (cat, grep, git diff, ...) naming one."""
    if call.name == "Read":
        return bool(re.search(pattern, str(call.input.get("file_path", ""))))
    return bool(re.search(SHELL_READ + "(?:" + pattern + ")", _command(call)))


def reads_code(call: Call) -> bool:
    return _reads(call, r"csvtool\.py") or bool(re.search(r"\bgit\s+diff\b(?![^|;&]*--stat)", _command(call)))


def reads_rules(call: Call) -> bool:
    return _reads(call, RULES.pattern)


def context_bytes(case: str, trace_path: str) -> int:
    with open(os.path.join(SUITE, case, "prompt.md"), encoding="utf-8") as fh:
        body = fh.read().split("\n---\n", 1)[-1]
    size = len(body.lstrip("\n").encode())
    handoff = os.path.join(os.path.dirname(os.path.dirname(trace_path)), "home", "cwd", "tasks", "handoff.md")
    return size + (os.path.getsize(handoff) if os.path.isfile(handoff) else 0)


def measure(case: str, arm: str, run: dict) -> RunGates:
    calls = parent_calls(run["tracePath"])
    last_change = max((i for i, c in enumerate(calls) if changes_code(c)), default=-1)
    gates = [i for i, c in enumerate(calls) if is_gate(c)]
    first_gate = gates[0] if gates else len(calls)
    # A gate in the same call as the change ran on what that call left.
    gate_final = any(i >= last_change and PASS_LINE.search(calls[i].output) for i in gates)
    return RunGates(
        case, arm, float(run["score"]), context_bytes(case, run["tracePath"]), len(gates), gate_final,
        any(reads_code(c) for c in calls[:first_gate]), any(reads_rules(c) for c in calls))


def _fmt(value: float) -> str:
    return f"{value:.2f}" if abs(value - round(value)) > 1e-9 else str(int(round(value)))


def table(runs: List[RunGates]) -> str:
    groups: Dict[Tuple[str, str], List[RunGates]] = {}
    for r in runs:
        groups.setdefault((r.case, r.arm), []).append(r)
    head = ["case", "arm", "runs", "score", "context", "gate_final", "read_code", "read_rules", "gate_runs"]
    lines = ["| " + " | ".join(head) + " |", "|" + "---|" * len(head)]
    for (case, arm), rs in sorted(groups.items()):
        mean = lambda f: _fmt(sum(float(getattr(r, f)) for r in rs) / len(rs))  # noqa: E731
        lines.append("| " + " | ".join([case, arm, str(len(rs)), *(mean(f) for f in head[3:])]) + " |")
    return "\n".join(lines)


def main(argv: Optional[List[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("result")
    ap.add_argument("--json", action="store_true", help="print every run's flags as JSON")
    args = ap.parse_args(argv)
    with open(args.result, encoding="utf-8") as fh:
        result = json.load(fh)
    try:
        runs = [measure(c["name"], arm, r) for c in result["cases"] for arm, rs in c["arms"].items() for r in rs]
    except MissingTrace as exc:
        print(f"gates.py: {exc}", file=sys.stderr)
        return 2
    print(json.dumps([asdict(r) for r in runs], indent=2) if args.json else table(runs))
    return 0


if __name__ == "__main__":
    sys.exit(main())
