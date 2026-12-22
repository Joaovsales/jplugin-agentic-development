#!/usr/bin/env python3
"""diff_stat.py — classify a git diff --numstat by path type and print one line.

Reads `git diff --numstat --no-renames <base>...HEAD` from stdin or from an
explicit --base argument, and separates changed lines into "test" (tests/,
__snapshots__, fixtures) and "prod" (everything else).

Usage:
    git diff --numstat --no-renames <base>...HEAD | python3 diff_stat.py
    python3 diff_stat.py --base <sha>

Output (one line):
    diff-stat: +<add> -<del> | prod +<padd> -<pdel> | test +<tadd> -<tdel>
"""

from __future__ import annotations

import argparse
import subprocess
import sys
from typing import List, Tuple


def classify(path: str) -> str:
    """Return 'test' or 'prod' for a file path."""
    if path.startswith("tests/") or "/tests/" in path:
        return "test"
    if "/__snapshots__/" in path or path.startswith("__snapshots__/"):
        return "test"
    if "/fixtures/" in path or path.startswith("fixtures/"):
        return "test"
    return "prod"


def parse_numstat(lines: List[str]) -> Tuple[int, int, int, int]:
    """Parse numstat lines and return (prod_add, prod_del, test_add, test_del)."""
    prod_add = prod_del = test_add = test_del = 0
    for line in lines:
        line = line.strip()
        if not line:
            continue
        parts = line.split("\t")
        if len(parts) < 3:
            continue
        add_str, del_str, path = parts[0], parts[1], parts[2]
        try:
            add = int(add_str) if add_str != "-" else 0
            d = int(del_str) if del_str != "-" else 0
        except ValueError:
            continue
        bucket = classify(path)
        if bucket == "test":
            test_add += add
            test_del += d
        else:
            prod_add += add
            prod_del += d
    return prod_add, prod_del, test_add, test_del


def print_stat(prod_add: int, prod_del: int, test_add: int, test_del: int) -> None:
    """Print the one-line diff-stat."""
    total_add = prod_add + test_add
    total_del = prod_del + test_del
    print(f"diff-stat: +{total_add} -{total_del} | prod +{prod_add} -{prod_del} | test +{test_add} -{test_del}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Classify git diff --numstat by path type.")
    parser.add_argument("--base", help="Base SHA to diff against (runs git diff --numstat)")
    args = parser.parse_args()

    if args.base:
        result = subprocess.run(
            ["git", "diff", "--numstat", "--no-renames", f"{args.base}...HEAD"],
            capture_output=True, text=True, check=False,
        )
        if result.returncode != 0:
            print(f"diff-stat: error — git diff exited {result.returncode}", file=sys.stderr)
            sys.exit(1)
        lines = result.stdout.splitlines()
    else:
        lines = sys.stdin.read().splitlines()

    prod_add, prod_del, test_add, test_del = parse_numstat(lines)
    print_stat(prod_add, prod_del, test_add, test_del)


if __name__ == "__main__":
    main()