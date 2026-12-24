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
# The whole-tree sweeps read the rest of what the line named: every tracked file
# outside tasks/ and specs/ is grepped by tests/test-repo-identity.sh,
# tests/test-instruction-budget.sh, tests/test-plugin-manifest.sh and
# tests/test-doc-conventions.sh, so all of docs/** is read; specs/ is grepped by
# test-doc-conventions.sh for the retired `/slice --file`, and the specs tests
# name are read directly. Too little is left to declare, so the line was deleted
# rather than narrowed.
#
# The routing is batch.py's own over this repository's real AGENTS.md, so a
# re-declared glob that admits a tested file fails here.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
AGENTS="$(under_test AGENTS.md)"
py_module .agents/skills/wrap-up-session/scripts

# docs_only_of <path>... — the paths batch.py routes to the docs-only skip, from
# the globs this repository declares.
docs_only_of() {
  "$TEST_PYTHON" -c '
import sys
from pathlib import Path

import batch

declared = batch.docs_only_patterns(Path(sys.argv[1]).read_text(encoding="utf-8")) or []
for path in sys.argv[2:]:
    if batch.docs_only_match(declared, path):
        print(path)
' "$AGENTS" "$@"
}

# record_rule <path> — the PR check's answer for one changed path.
record_rule() {
  "$TEST_PYTHON" -c '
import sys
from pathlib import Path

import batch

declared = batch.docs_only_patterns(Path(sys.argv[1]).read_text(encoding="utf-8")) or []
print("record-not-needed" if batch.record_or_docs(declared, sys.argv[2]) else "record-required")
' "$AGENTS" "$1"
}

if begin_case "no tested path is docs-only"; then
  assert_eq "" "$(docs_only_of README.md)" \
    "docs-only: a README.md-only change runs the suite (#684)"
  assert_eq "" "$(docs_only_of specs/spec-review.md)" \
    "docs-only: a specs/spec-review.md-only change runs the suite (#684)"
  assert_eq "record-required" "$(record_rule README.md)" \
    "docs-only: a README.md-only PR needs a run record or a skip line (#684)"
  assert_eq "record-required" "$(record_rule specs/spec-review.md)" \
    "docs-only: a specs/spec-review.md-only PR needs a run record or a skip line (#684)"

  # Every artefact the suite declares it covers — an `under_test` or `py_module`
  # argument, as tests/affected.sh reads them — is not docs-only either, so a
  # narrower re-declaration cannot quietly admit a file a test asserts on.
  # `$var` entries are shell variables a test passes, not paths.
  mapfile -t COVERED < <(bash "$REPO/tests/affected.sh" --declared "$REPO"/tests/test-*.sh \
    | awk '{print $2}' | grep -v '^\$' | sort -u)
  assert_true "docs-only: the suite declares artefacts it covers (non-vacuity)" -- \
    test "${#COVERED[@]}" -gt 0
  assert_eq "" "$(docs_only_of "${COVERED[@]}")" \
    "docs-only: no artefact a test declares it covers is routed docs-only"

  # Non-vacuity: the same matcher still routes a path under a declared glob to
  # docs-only, and a tasks/ record still needs no run record.
  assert_eq "docs-only" "$("$TEST_PYTHON" -c 'import batch; print("docs-only" if batch.docs_only_match(["docs/**", "!docs/tests/**"], "docs/a.md") else "suite")')" \
    "docs-only: a path under a declared glob still matches"
  assert_eq "record-not-needed" "$(record_rule tasks/history.md)" \
    "docs-only: a tasks/ record still passes the PR check without a run record"
fi

finish
