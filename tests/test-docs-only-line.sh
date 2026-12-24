#!/bin/bash
# tests/test-docs-only-line.sh — this repository's `Docs only:` declaration may
# accept only paths no test reads (#684).
#
# WHY THIS EXISTS
#
# `Docs only:` below the AGENTS.md end marker is the docs-only route: batch.py's
# docs_only_match, read from the merge base, decides whether /wrap-up-session
# runs the suite for a branch and whether the PR check demands a run record
# (pr_wrapup_check.py's record_or_docs). `Docs only: README.md docs/** specs/**`
# accepted files tests assert on — README.md's skills table and directory tree,
# specs/spec-review.md's decision rows — so a change that breaks a test could be
# routed docs-only and pushed with no local run.
#
# The whole-tree sweeps close the rest of the tree too: every tracked file
# outside tasks/ and specs/ is grepped by tests/test-repo-identity.sh,
# tests/test-instruction-budget.sh, tests/test-plugin-manifest.sh and
# tests/test-doc-conventions.sh, and specs/ is grepped by test-doc-conventions.sh
# for the retired `/slice --file`. No path under docs/ or specs/ is unread, so
# the line was deleted rather than narrowed.
#
# The routing is batch.py's own over this repository's real AGENTS.md, so a
# re-declared glob that admits a tested file fails here.
. "$(dirname "$0")/lib.sh"

AGENTS="$(under_test AGENTS.md)"
py_module .agents/skills/wrap-up-session/scripts

route() { # route <path> — batch.py's two answers for one changed path:
          # the suite route (docs_only_match) and the PR check's rule
          # (record_or_docs), from the globs this repository declares
  "$TEST_PYTHON" -c '
import sys
from pathlib import Path

import batch

declared = batch.docs_only_patterns(Path(sys.argv[1]).read_text(encoding="utf-8")) or []
path = sys.argv[2]
print("docs-only" if batch.docs_only_match(declared, path) else "suite",
      "record-not-needed" if batch.record_or_docs(declared, path) else "record-required")
' "$AGENTS" "$1"
}

if begin_case "no tested path is docs-only"; then
  assert_eq "suite record-required" "$(route README.md)" \
    "docs-only: a README.md-only change runs the suite and needs a run record (#684)"
  assert_eq "suite record-required" "$(route specs/spec-review.md)" \
    "docs-only: a specs/spec-review.md-only change runs the suite and needs a run record (#684)"

  # Non-vacuity: the same matcher still routes a path under a declared glob to
  # docs-only, and a tasks/ record still needs no run record.
  assert_eq "docs-only" "$("$TEST_PYTHON" -c 'import batch; print("docs-only" if batch.docs_only_match(["docs/**", "!docs/tests/**"], "docs/a.md") else "suite")')" \
    "docs-only: a path under a declared glob still matches"
  assert_eq "suite record-not-needed" "$(route tasks/history.md)" \
    "docs-only: a tasks/ record still passes the PR check without a run record"
fi

finish
