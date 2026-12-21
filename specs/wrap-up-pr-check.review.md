# Review record: specs/wrap-up-pr-check.md
> Run: 1 · general-purpose · dispatch a94c33becf739ac16 · spec 9e02fe5925e6

## Answers

| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |
|---------|------|----------|------------|-------|-------|--------|-------|
| 1 | readiness | MUST-FIX | 100 | manual | agent | applied | — |
| 2 | readiness | MUST-FIX | 90 | manual | agent | applied | — |
| 3 | design | MUST-FIX | 90 | manual | agent | applied | — |
| 4 | zoom-out | SHOULD-FIX | 75 | manual | agent | applied | — |
| 5 | comprehension | NITPICK | 75 | manual | agent | applied | — |

## Report

~~~
review-nonce: c4776429fbb27c7e515a07928a97f7e1
What this proposes: A new GitHub Actions workflow, `wrap-up-check.yml`, runs a new script, `pr_wrapup_check.py`, on every PR event. It fails a PR that changes code but shows no sign that `/wrap-up-session` ran, meaning the diff has no run record for the head branch or the body has no `Quality receipt:` line. A PR passes without either when all its paths are docs (using the base's `Docs only:` globs through a matcher shared with `batch.py`), when it only touches `tasks/`, or when its body has a `Wrap-up: skipped — <reason>` line. The check is advisory until the owner makes it required. The repo gets its own `Docs only: README.md docs/** specs/**` line.
How the existing system works, per this spec: `/wrap-up-session` opens the PR with a `Quality receipt:` line in the body, then commits and pushes a `tasks/runs/*.json` run record that carries the branch. Today the only check for skipped wrap-up is the weekly session recap, which looks at merged PRs after the fact. `batch.py mode wrap-up --base` already skips the suite when every changed path matches the base's `Docs only:` globs, reading the globs from the base so a branch cannot widen them. This repo declares no `Docs only:` line yet.
comprehension: 1 finding
zoom-out: 1 finding
readiness: 2 findings
design: 1 finding

1. [MUST-FIX | confidence: 100 | autofix_class: manual | owner: agent] specs/wrap-up-pr-check.md:87 — D8 and the Behavior paragraph point to a recap check that does not exist: there is no session-recap D18, no slice 6 and no `prs` step (lens: readiness)
  evidence: spec:16-17 "the check the weekly session recap runs over merged PRs (`specs/session-recap.md`, D18)" and spec:87 "The recap's `prs` step (session-recap slice 6) | A) calls this script's function per merged PR". Against that: specs/session-recap.md § Decisions runs only from D1 to D12 (lines 292-303), and tasks/plans/session-recap.md has only "### Slice 1/4" to "### Slice 4/4". specs/wrap-up-check-in-recap.md:49 says "The weekly recap's check is specified in `specs/session-recap.md`", and that spec does not carry it.
  failure: the builder looks for an existing merged-PR rule to "move" and finds none. It then has to guess what callable interface D8's future consumer needs (per-PR inputs, return shape) and whether this script now owns the rule. The recap work still believes another spec owns it.
2. [MUST-FIX | confidence: 90 | autofix_class: manual | owner: agent] specs/wrap-up-pr-check.md:51 — "the PR's diff" and "the base commit" are never pinned to the merge base, but the existing rule uses the merge base (lens: readiness)
  evidence: spec:43 "base and head SHAs", spec:27-29 "declared in the **base branch's** `AGENTS.md` … read from the base commit", spec:51 "`--base <sha> --head <sha>`". Against that: batch.py:209 `merge_base = git("merge-base", base, "HEAD")` and batch.py:212 reads `f"{merge_base}:AGENTS.md"`.
  failure: a builder who runs `git diff <base.sha> <head.sha>` on a PR whose base branch moved after branching also counts master's new commits as changed paths. A docs-only PR then fails, and a run record that landed on master counts as "in the diff" (which breaks AC 6). The globs may also be read from a different commit than the one `batch.py` uses, which breaks D6's "one rule".
3. [MUST-FIX | confidence: 90 | autofix_class: manual | owner: agent] specs/wrap-up-pr-check.md:38 — the failure message is said to name "the three ways to pass", but Behavior lists four (lens: design)
  evidence: spec:36-38 "Otherwise it fails with one line per missing item … and the three ways to pass", and AC 2 (spec:115) "naming … the three ways to pass". Against that, spec:21-34 lists four pass cases: 1 Wrapped up, 2 Docs only, 3 Record only, 4 Skipped on purpose.
  failure: the builder has to pick which three to print, or print four, and the AC 2 test pins whichever wording it picked. If the skip line is left out, the failing message never tells the author about the opt-out that D3 exists for.
4. [SHOULD-FIX | confidence: 75 | autofix_class: manual | owner: agent] specs/wrap-up-pr-check.md:26 — the docs-only and record-only cases are each all-or-nothing, so a docs PR that also touches `tasks/` matches neither (lens: zoom-out)
  evidence: spec:26 "every path the PR changes matches the `Docs only:` globs" and spec:30 "every changed path is under `tasks/`". AGENTS.md step 2 says a docs-only change still runs `/wrap-up-session`, which writes `tasks/` files: the run record goes to `tasks/runs/` (SKILL.md:228), and `tasks/todo.md` and `tasks/history.md` often change too.
  failure: a docs-only session that commits its run record or a todo row along with a `docs/**` or `specs/**` edit gets neither exemption and is sent back to the gate. That defeats D2 and the owner's request that doc-only sessions go without it. The fix that solves the root problem is one rule: every path matches a docs glob or is under `tasks/`.
5. [NITPICK | confidence: 75 | autofix_class: manual | owner: agent] specs/wrap-up-pr-check.md:57 — "(#584, D6)" cites a D6 that is not this spec's D6 (lens: comprehension)
  evidence: spec:57 "Wrap-up opens the PR, then commits and pushes the run record (#584, D6)". This spec's own D6 (spec:85) is "The docs-only rule". The decision meant is specs/wrap-up-check-in-recap.md D6, "Wrap-up commits and pushes the run record right after writing it".
  failure: a fresh reader follows D6 to this spec's table, finds the shared matcher, and cannot connect it to the record-after-PR ordering the edge case relies on.

## Not verified
- I did not check that `registry.globs.match_path` and `validate_pattern` can be imported from a script that runs outside `batch.py`'s `sys.path` setup (batch.py:20), which D6's import relies on.
- I did not check how GitHub's `pull_request` `edited` events behave for fork PRs.
~~~
