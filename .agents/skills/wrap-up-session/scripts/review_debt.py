#!/usr/bin/env python3
"""review_debt.py — record a valid receipt's unfixed findings as tasks.

A quality receipt can be GO, or an approved HOLD, while it still lists findings
nobody fixed. The receipt lives under the git common dir and is gone with the
clone, so `/wrap-up-session` runs this once the receipt is valid
(specs/review-debt.md).

It reads `receipt.py findings`, runs one `task-registry.py upsert --apply` per
MUST-FIX and SHOULD-FIX, reads each task back with `show` for its reference, and
prints the PR body's `## Review debt` section on stdout. NITPICKs are listed,
not recorded. Every value reaches the registry as an argv element, never
through a shell: finding text is reviewer output about an arbitrary diff.

The task id is derived from the finding's `source` and `title`, so recording the
same receipt again updates each task instead of filing a second one. The
project's write policy decides whether a task becomes an issue or a local row
pending publication; this script never passes `--approve`.

stdout: the `## Review debt` section, or nothing when there are no findings.
stderr: one `review-debt: ...` summary line, plus each failed upsert's output.
exit:   0 recorded (or nothing to record); 1 an upsert failed; 3 the receipt is
        not valid (receipt.py's `receipt: stale <reason>` line is passed on).
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from typing import Dict, List, Optional, Sequence, Tuple

SKILLS = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
RECEIPT = os.path.join(SKILLS, "quality-gate", "scripts", "receipt.py")
REGISTRY = os.path.join(SKILLS, "task-registry", "scripts", "task-registry.py")
RECORDED = ("MUST-FIX", "SHOULD-FIX")
PENDING = "(local-pending)"


def _python(script: str, *args: str) -> subprocess.CompletedProcess:
    return subprocess.run([sys.executable, script, *args], capture_output=True, text=True)


def read_findings(base: Optional[str]) -> List[Dict]:
    result = _python(RECEIPT, "findings", *(["--base", base] if base else []))
    if result.returncode != 0:
        sys.stderr.write(result.stdout + result.stderr)
        sys.exit(result.returncode)
    return json.loads(result.stdout)


def upsert_args(finding: Dict, context: str) -> List[str]:
    tag = (f"[{finding['severity']} | confidence: {finding['confidence']} | "
           f"autofix_class: {finding['autofix_class']} | owner: {finding['owner']}]")
    return [
        "upsert", "--apply",
        "--derive-id", "review-finding", "--source", finding["source"], "--fold-title",
        "--title", finding["title"],
        "--kind", "task",
        "--summary", finding["summary"],
        "--evidence", f"{tag} {finding['location']} — {finding['summary']}",
        "--evidence", f"receipt: {finding['receipt']}" + (f" on {context}" if context else ""),
        "--criterion", "Fix it, or record why it stays",
    ]


def _task_id(upsert_stdout: str) -> str:
    """`upsert: created <id> (<destination>); ...` -> `<id>`."""
    first = upsert_stdout.strip().splitlines()[0]
    return first.split()[2]


def reference(task_id: str) -> str:
    """The task's link as `show` reports it: `[label](url)` or the bare label."""
    shown = _python(REGISTRY, "show", task_id)
    for line in shown.stdout.splitlines():
        key, _, value = line.strip().partition(":")
        if key == "external" and value.strip():
            label, _, url = value.strip().partition(" ")
            return f"[{label}]({url})" if url.startswith("http") else label
    return task_id


def record(finding: Dict, context: str) -> Tuple[str, str]:
    """Upsert one finding. Returns (state, reference): state is recorded, pending or failed."""
    result = _python(REGISTRY, *upsert_args(finding, context))
    if result.returncode != 0:
        sys.stderr.write(result.stdout + result.stderr)
        return "failed", "not recorded — upsert failed"
    task_id = _task_id(result.stdout)
    if PENDING in result.stdout:
        return "pending", f"{reference(task_id)}, publication pending"
    return "recorded", reference(task_id)


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="review_debt.py")
    parser.add_argument("--base", help="passed to receipt.py findings")
    parser.add_argument("--context", default="", help="where the receipt was cut, e.g. '<branch> @ <short-sha>'")
    args = parser.parse_args(argv)

    findings = read_findings(args.base)
    if not findings:
        print("review-debt: none", file=sys.stderr)
        return 0
    counts = {"recorded": 0, "pending": 0, "failed": 0}
    lines = []
    for finding in findings:
        if finding["severity"] in RECORDED:
            state, ref = record(finding, args.context)
            counts[state] += 1
        else:
            ref = "not recorded"
        lines.append(f"- {finding['severity']} {finding['location']} — {finding['title']} ({ref})")
    print("## Review debt\n\n" + "\n".join(lines))
    print(f"review-debt: {counts['recorded'] + counts['pending']} recorded — "
          f"{counts['pending']} publication pending, {counts['failed']} failed", file=sys.stderr)
    return 1 if counts["failed"] else 0


if __name__ == "__main__":
    sys.exit(main())
