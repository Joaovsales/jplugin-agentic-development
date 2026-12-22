#!/usr/bin/env python3
"""diff_stat.py — how many lines changed since a base, split into production and test.

    diff_stat.py --base <tree-ish>
    git diff --numstat --no-renames <a> <b> | diff_stat.py

`--base` compares two trees: the base and a snapshot of the working tree taken
now by gate-integrity.py. A plain `git diff <tree>` ignores untracked files, so
it misses every new one and reports as deleted every one the base snapshot holds.

A file is test when gate-integrity.py's `is_test_file` says so or it lies under a
`fixtures/` or `__snapshots__/` directory; everything else is prod. Binary files
count as 0 lines. Prints one line:

    diff-stat: +<add> -<del> | prod +<add> -<del> | test +<add> -<del>

Exit 1 when there is nothing it can trust: git or the snapshot failed, or stdin
is empty, which is what a failed `git diff` leaves in a pipe. A malformed stdin
line is skipped with a warning on stderr. 2 is bad usage.
"""

from __future__ import annotations

import argparse
import importlib
import subprocess
import sys
from collections import Counter
from pathlib import Path
from typing import List, Optional, Sequence, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "quality-gate" / "scripts"))
gate = importlib.import_module("gate-integrity")  # the snapshot and test-file rule Slice Close already uses

TEST_DATA_DIRS = {"fixtures", "__snapshots__"}


def is_test_path(path: str) -> bool:
    return gate.is_test_file(path) or bool(TEST_DATA_DIRS.intersection(path.split("/")[:-1]))


def numstat_since(base: str) -> List[str]:
    """`git diff --numstat` records from `base` to the working tree, untracked files included."""
    now = gate.snapshot(".")
    diff = subprocess.run(
        ("git", "diff", "--numstat", "--no-renames", "-z", base, now, "--"),
        capture_output=True, encoding="utf-8", errors="replace",
    )
    if diff.returncode != 0:
        raise gate.NotChecked(f"git diff {base} failed: {diff.stderr.strip()}")
    return [record for record in diff.stdout.split("\0") if record]


def numstat_on_stdin() -> List[str]:
    records = [line for line in sys.stdin.read().splitlines() if line.strip()]
    if not records:
        raise gate.NotChecked("stdin is empty: the diff is empty or git failed; use --base <tree>")
    return records


def count_lines(records: Sequence[str]) -> Tuple[Counter, int]:
    """Lines per (kind, sign), and how many records were malformed."""
    counts: Counter = Counter()
    malformed = 0
    for record in records:
        fields = record.split("\t", 2)
        if len(fields) != 3 or not all(field == "-" or field.isdigit() for field in fields[:2]):
            malformed += 1
            continue
        kind = "test" if is_test_path(fields[2]) else "prod"
        for sign, field in zip("+-", fields):
            counts[kind, sign] += 0 if field == "-" else int(field)
    return counts, malformed


def main(argv: Optional[Sequence[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="Count changed lines since a base, production and test apart.")
    parser.add_argument("--base", help="commit or tree to compare the working tree with; omitted, read numstat on stdin")
    args = parser.parse_args(argv)
    try:
        records = numstat_on_stdin() if args.base is None else numstat_since(args.base)
    except (gate.NotChecked, OSError) as exc:
        print(f"diff-stat: not computed — {exc}", file=sys.stderr)
        return 1
    counts, malformed = count_lines(records)
    if malformed:
        print(f"diff-stat: {malformed} malformed line(s) skipped", file=sys.stderr)
    prod, test = ((counts[kind, "+"], counts[kind, "-"]) for kind in ("prod", "test"))
    print(f"diff-stat: +{prod[0] + test[0]} -{prod[1] + test[1]}"
          f" | prod +{prod[0]} -{prod[1]} | test +{test[0]} -{test[1]}")
    return 0


if __name__ == "__main__":
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    sys.exit(main())
