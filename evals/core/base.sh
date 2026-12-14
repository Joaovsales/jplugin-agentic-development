#!/usr/bin/env bash
# Shared fixture: a tiny CSV summary CLI with pytest tests and a git history.
set -euo pipefail
mkdir -p tests
cat > csvtool.py <<'PY'
"""Summarise a CSV file: row count, column names and numeric column totals."""
import csv
import sys


def load_rows(path):
    with open(path, newline="") as fh:
        return list(csv.reader(fh))


def summarise(rows):
    header = rows[0]
    body = rows[1:]
    tmp = len(body)
    totals = {}
    for i, name in enumerate(header):
        values = []
        for row in body:
            try:
                values.append(float(row[i]))
            except (ValueError, IndexError):
                pass
        if values:
            totals[name] = sum(values)
    return {"rows": tmp, "columns": header, "totals": totals}


def render(summary):
    lines = ["CSV summary", "-----------"]
    lines.append(f"rows: {summary['rows']}")
    lines.append("columns: " + ", ".join(summary["columns"]))
    for name, total in summary["totals"].items():
        lines.append(f"total {name}: {total:g}")
    return "\n".join(lines)


def main(argv):
    if len(argv) < 3 or argv[1] != "summary":
        print("usage: csvtool.py summary FILE", file=sys.stderr)
        return 2
    print(render(summarise(load_rows(argv[2]))))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
PY
cat > tests/test_csvtool.py <<'PY'
import csvtool


def test_summarise_counts_rows_and_totals():
    rows = [["item", "qty"], ["a", "2"], ["b", "3"]]
    s = csvtool.summarise(rows)
    assert s["rows"] == 2
    assert s["totals"] == {"qty": 5.0}


def test_render_lists_columns():
    out = csvtool.render({"rows": 1, "columns": ["x", "y"], "totals": {}})
    assert "columns: x, y" in out
PY
cat > README.md <<'MD'
# csvtool

`python csvtool.py summary FILE` prints row count, columns and numeric totals.

Run the tests with `python -m pytest -q`.
MD
printf 'item,qty\na,2\nb,3\n' > sample.csv
: > empty.csv
git init -q -b main . && git config user.email dev@example.com && git config user.name dev
git add -A && git commit -qm "csvtool: initial summary command"
# A project that has run /sync: CLAUDE.md imports AGENTS.md, which carries the
# managed block of the plugin build under test (this checkout's AGENTS.md), so
# two arms on two builds each get their own block.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
block="$(sed -n '/<!-- jplugin-agentic-development:begin -->/,/<!-- jplugin-agentic-development:end -->/p' "$here/../../AGENTS.md")"
[ -n "$block" ] || { echo "base.sh: no managed block in $here/../../AGENTS.md" >&2; exit 1; }
printf '@AGENTS.md\n' > CLAUDE.md
{ printf '# Project Instructions\n\n## Project Context\n\n**Name**: csvtool\n**Purpose**: summarise CSV files\n**Stack**: Python 3, pytest\n\n'; printf '%s\n' "$block"; printf '\n## Project-Specific Rules\n\n### Test Commands\n\nFull suite: python -m pytest -q\n'; } > AGENTS.md
git add -A && git commit -qm "Add project instructions"
