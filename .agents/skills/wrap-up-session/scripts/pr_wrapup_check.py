#!/usr/bin/env python3
"""pr_wrapup_check.py — does this pull request show that /wrap-up-session ran?

    pr_wrapup_check.py --base <sha> --head <sha> --branch <name> --body-file <file>

CI runs it on every pull request (.github/workflows/wrap-up-check.yml), and a
session can run it before pushing. It passes when any one of these holds
(specs/wrap-up-pr-check.md):

  1. wrapped up: the PR's diff adds or changes a tasks/runs/*.json record whose
     `branch` is the head branch, and the body has a `Quality receipt:` line;
  2. docs or records only: every changed path matches the merge base's
     AGENTS.md `Docs only:` globs (batch.py's rule) or is under tasks/;
  3. skipped on purpose: the body has a `Wrap-up: skipped — <reason>` line.

The PR's diff is always merge-base..head, so commits that reached the base
after the PR branched never count as its changes.

A STOP receipt fails before any of the three pass cases are considered.

Exit 0 is silent, or prints one `wrap-up: skipped — <reason>` line for a skip.
Exit 1 prints each missing item and the three ways to pass. Exit 2: the check
could not run (an unknown commit, a malformed `Docs only:` glob in the base).
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from batch import SpecPathError, base_docs_only, record_or_docs  # noqa: E402
from gh_pr import GhError, git  # noqa: E402

RECORD = re.compile(r"tasks/runs/[^/]+\.json")
RECEIPT = re.compile(r"^Quality receipt:", re.MULTILINE)
STOP_RECEIPT = re.compile(r"^Quality receipt:[ \t]*STOP(?=\s|$)", re.MULTILINE)
STOP_FAILURE = "the PR body has a STOP quality receipt. Resolve STOP and re-run /quality-gate before pushing"
SKIP = re.compile(r"^Wrap-up: skipped —(.*)$", re.MULTILINE)

WAYS = """Pass in one of three ways:
  1. wrapped up: run /wrap-up-session, which commits tasks/runs/<run>.json for this branch
     and puts its `Quality receipt:` line in the PR body;
  2. docs or records only: change only paths that match the base's AGENTS.md `Docs only:`
     globs, or paths under tasks/;
  3. skipped on purpose: add a line `Wrap-up: skipped — <reason>` to the PR body."""


def changed_paths(merge_base: str, head: str, *filters: str) -> list[str]:
    # --no-renames: a moved file counts at both paths, so code moved under docs/ is not docs.
    out = git("-c", "core.quotePath=false", "diff", "--no-renames", "--name-only", *filters, merge_base, head)
    return [line for line in out.splitlines() if line]


def records_branch(head: str, path: str, branch: str) -> bool:
    try:
        record = json.loads(git("show", f"{head}:{path}"))
    except (GhError, ValueError):
        return False
    return isinstance(record, dict) and record.get("branch") == branch


def check(base: str, head: str, branch: str, body: str) -> tuple[list[str], str | None]:
    """The missing items (empty when the PR passes) and the case it passes by.

    The case is `wrapped up`, `docs or records only` or `skipped — <reason>`,
    and None when it fails. Raises GhError for an unknown commit and
    SpecPathError for a malformed `Docs only:` glob in the base.
    """
    if STOP_RECEIPT.search(body):
        return [STOP_FAILURE], None

    merge_base = git("merge-base", base, head)
    changed = changed_paths(merge_base, head)
    declared = base_docs_only(merge_base) or []
    if all(record_or_docs(declared, path) for path in changed):
        return [], "docs or records only"

    missing = []
    skips = [match.group(1).strip() for match in SKIP.finditer(body.replace("\r\n", "\n"))]
    if any(skips):
        return [], f"skipped — {next(reason for reason in skips if reason)}"
    if skips:
        missing.append("the `Wrap-up: skipped —` line gives no reason")
    added = changed_paths(merge_base, head, "--diff-filter=AM")
    if not any(RECORD.fullmatch(path) and records_branch(head, path, branch) for path in added):
        missing.append(f"no run record for {branch} in the diff")
    if not RECEIPT.search(body.replace("\r\n", "\n")):
        missing.append("no Quality receipt: line in the PR body")
    return missing, None if missing else "wrapped up"


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--base", required=True, help="the base commit or branch")
    parser.add_argument("--head", required=True, help="the head commit")
    parser.add_argument("--branch", required=True, help="the PR's head branch name")
    parser.add_argument("--body-file", required=True, type=Path, help="a file holding the PR body")
    args = parser.parse_args(argv)
    try:
        body = args.body_file.read_text(encoding="utf-8")
        missing, case = check(args.base, args.head, args.branch, body)
    except (GhError, OSError, SpecPathError) as exc:
        print(f"wrap-up check: could not run: {exc}", file=sys.stderr)
        return 2
    if case and case.startswith("skipped"):
        print(f"wrap-up: {case}")
    if not missing:
        return 0
    if STOP_FAILURE in missing:
        print(f"wrap-up check: {STOP_FAILURE}.", file=sys.stderr)
        return 1
    print("wrap-up check: this PR changes code but shows no wrap-up.", file=sys.stderr)
    for item in missing:
        print(f"- {item}", file=sys.stderr)
    print(WAYS, file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
