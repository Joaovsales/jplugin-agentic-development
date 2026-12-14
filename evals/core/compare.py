#!/usr/bin/env python3
"""compare.py — set two `claude plugin eval --json` results of evals/core side by side.

    compare.py BEFORE.json AFTER.json

One row per case and arm: mean score, mean agent cost (USD, judge excluded)
and mean turns in each result, then the after-minus-before change. A case or
arm only one result has shows `-` on the other side. Exit 1 on a file that
is not an eval result, 2 on a usage error.
"""

from __future__ import annotations

import json
import sys
from typing import Dict, List, Optional, Tuple

Row = Tuple[float, float, float]


def load(path: str) -> Dict[Tuple[str, str], Row]:
    try:
        with open(path, encoding="utf-8") as fh:
            result = json.load(fh)
        rows = {}
        for case in result["cases"]:
            for arm, runs in case["arms"].items():
                if runs:
                    n = len(runs)
                    rows[(case["name"], arm)] = (sum(r["score"] for r in runs) / n,
                                                 sum(r["costUsd"] for r in runs) / n,
                                                 sum(r["turns"] for r in runs) / n)
        return rows
    except (OSError, ValueError, KeyError, TypeError) as exc:
        raise SystemExit(f"compare.py: {path}: not a plugin eval result — {exc!r}") from None


def _cell(row: Optional[Row]) -> List[str]:
    return ["-", "-", "-"] if row is None else [f"{row[0]:.2f}", f"{row[1]:.3f}", f"{row[2]:.1f}"]


def _change(before: Optional[Row], after: Optional[Row]) -> List[str]:
    if before is None or after is None:
        return ["-", "-", "-"]
    return [f"{after[0] - before[0]:+.2f}", f"{after[1] - before[1]:+.3f}", f"{after[2] - before[2]:+.1f}"]


def main(argv: List[str]) -> int:
    if len(argv) != 3:
        print("usage: compare.py BEFORE.json AFTER.json", file=sys.stderr)
        return 2
    before, after = load(argv[1]), load(argv[2])
    headers = ["case", "arm", "score", "cost", "turns", "score'", "cost'", "turns'", "Δscore", "Δcost", "Δturns"]
    print("| " + " | ".join(headers) + " |")
    print("|" + "---|" * len(headers))
    for key in sorted(set(before) | set(after)):
        b, a = before.get(key), after.get(key)
        print("| " + " | ".join([*key, *_cell(b), *_cell(a), *_change(b, a)]) + " |")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
