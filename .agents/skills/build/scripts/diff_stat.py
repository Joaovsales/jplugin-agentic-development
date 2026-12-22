#!/usr/bin/env python3
"""diff_stat.py — classify a git diff --numstat by path type and print one line.

Reads `git diff --numstat --no-renames` from stdin or from an explicit --base
argument. Classification matches `gate-integrity.py`'s `is_test_file`: a file
is "test" when its path includes a test directory (test, tests, spec, __tests__)
or its filename matches test_, -test, _test., .test., .spec. or Test..

Usage:
    git diff --numstat --no-renames <tree> | python3 diff_stat.py
    python3 diff_stat.py --base <tree-ish>

Exits 0 on success, 2 on bad usage, 1 on git error. Malformed lines are warned
to stderr and skipped. Output (one line):
    diff-stat: +<add> -<del> | prod +<padd> -<pdel> | test +<tadd> -<tdel>
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from typing import List, Tuple

# Matches gate-integrity.py's is_test_file logic.
TEST_DIRS = {"test", "tests", "spec", "__tests__"}
TEST_NAME_RE = re.compile(r"^test[_-]|_test\.|\.test\.|\.spec\.|Test\.")


def is_test_file(path: str) -> bool:
    """Return True when path is a test file, matching gate-integrity.py's logic."""
    parts = path.split("/")
    return bool(TEST_DIRS.intersection(parts[:-1])) or bool(TEST_NAME_RE.search(parts[-1]))


def parse_numstat(lines: List[str]) -> Tuple[int, int, int, int, int]:
    """Parse numstat lines; return (prod_add, prod_del, test_add, test_del, warnings).

    Malformed lines are counted in warnings.
    """
    prod_add = prod_del = test_add = test_del = 0
    warnings = 0
    for line in lines:
        line = line.strip()
        if not line:
            continue
        parts = line.split("\t")
        if len(parts) < 3:
            warnings += 1
            continue
        add_str, del_str, path = parts[0], parts[1], parts[2]
        try:
            add = int(add_str) if add_str != "-" else 0
            d = int(del_str) if del_str != "-" else 0
        except ValueError:
            warnings += 1
            continue
        if is_test_file(path):
            test_add += add
            test_del += d
        else:
            prod_add += add
            prod_del += d
    return prod_add, prod_del, test_add, test_del, warnings


def print_stat(prod_add: int, prod_del: int, test_add: int, test_del: int) -> None:
    """Print the one-line diff-stat."""
    total_add = prod_add + test_add
    total_del = prod_del + test_del
    print(f"diff-stat: +{total_add} -{total_del} | prod +{prod_add} -{prod_del} | test +{test_add} -{test_del}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Classify git diff --numstat by path type.")
    parser.add_argument("--base", help="Tree-ish to diff against (runs git diff --numstat --no-renames)")
    args = parser.parse_args()

    if args.base:
        result = subprocess.run(
            ["git", "diff", "--numstat", "--no-renames", args.base, "--"],
            capture_output=True, text=True, check=False,
        )
        if result.returncode != 0:
            print(f"diff-stat: git diff error (exit {result.returncode})", file=sys.stderr)
            sys.exit(1)
        lines = result.stdout.splitlines()
    else:
        lines = sys.stdin.read().splitlines()

    prod_add, prod_del, test_add, test_del, warnings = parse_numstat(lines)

    if warnings:
        print(f"diff-stat: {warnings} malformed line(s) skipped", file=sys.stderr)

    print_stat(prod_add, prod_del, test_add, test_del)


if __name__ == "__main__":
    main()