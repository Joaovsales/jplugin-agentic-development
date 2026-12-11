# Close a worker batch

Set `JPLUGIN_BATCH_ID` to the same nonempty value for each worker. Keep the
variable available to both `/build` and `/wrap-up-session`. The workers give you
their draft PR numbers and head commits after the quality receipt and affected
tests pass. Keep the worker heads on hold until you close the batch.

## Worker wrap-up

Run the cached affected-test command and base used in the quality receipt.
If the project declares no affected-test command, use the covering test
files named by the gate. Report affected verification and give the
coordinator the draft PR number and head SHA. Leave a `verified` bug document
`verified`: the coordinator marks it `fixed` once the batch merges (§ *Marking the batch's bugs fixed*).

Push with `python3 <this skill>/../wrap-up-session/scripts/batch.py worker-push`.
It converts every open PR for the worker branch to draft before pushing. A failed lookup or
conversion stops the push. Create a new PR through `gh_pr.py create` with
the same batch ID in the environment. The adapter opens it as a draft.
The coordinator owns readiness for the batch.

## Coordinator close

From a clean coordinator worktree, pass the target branch, an integration
branch name that is new locally and on origin, and the worker PR numbers in
integration order. Use PRs from branches in the origin repository and set
origin to fetch and push to that repository. Pass the project's `Full suite:`
command after `--`:

```bash
python3 <this skill>/../wrap-up-session/scripts/batch.py close master batch/example 17 18 -- bash tests/run.sh
```

The command fetches each PR head from `origin`, merges the pinned commits
locally, and runs the full suite through `cached-suite.sh`. With a green
result and current PR heads and base, it pushes the verified integration
branch and marks those PRs ready. GitHub changes readiness by PR ID, so
keep worker heads held through publication. The command rechecks base and
heads after publication. If it detects drift or promotion fails, it tries
to restore draft state for the PRs it attempted to promote and withdraws
the integration ref only while it still points at the tested commit.
Address any reported rollback errors before retrying with a fresh branch
name. The repository's usual review, hosted check, and merge procedure
follows a successful close. An unchanged integration tree can reuse its
green cache record.

### Marking the batch's bugs fixed

The combined full suite the close ran is the evidence a `fixed` status claims,
so the marking waits for the batch to merge and never edits the integration
branch, which stays the tree it tested. Once every PR in the batch has merged
into the target branch:

1. **Name the documents.** Take the base and the tested integration commit the
   close printed, and list the bug documents the batch itself changed:
   `git diff --name-only <base> <tested commit> -- tasks/solutions/`, keeping
   only those whose `**Status**:` line starts with `verified`. Keep each status
   and regression test name for comparison. Leave any other `verified`
   document alone; it belongs to a fix this batch did not test.
2. **Check each bug on the merged target.** Fetch the target. For each named
   document, read it as it is on the fetched target commit. Require the same
   status and `**Regression test**:` name as on the tested commit. Run that
   test on the fetched target even when the trees match. Mark it only if
   the named test exists on the fetched target and the runner shows
   that specific test ran and passed there. Leave any other as it is and name it in the
   report — a merge can drop a fix and its test yet keep the note. When
   `git rev-parse origin/<target>^{tree}` differs from `git rev-parse <tested commit>^{tree}`
   (a PR merged out of order, a commit landed between, a conflict resolved by
   hand), the batch's suite result no longer covers the code: also run the
   project's `Full suite:` command through `cached-suite.sh` on the fetched
   target, and mark nothing until it is green.
3. **Publish through the record-only wrap-up.** On a new branch off the same
   fetched target commit, change each document step 2 cleared to `fixed — [YYYY-MM-DD]` and nothing else,
   then run `/wrap-up-session`. The edit touches only `tasks/**`, so it takes
   `closure-actions.md` § *Record-only closure*, whose target merge-base check
   runs before the push and the pull request.

## Red integration

Keep the draft PRs and retain the failing integration branch and command output.
Use the base and head commits printed by the close command to reproduce the
same inputs. Test the first half of the integration order on a fresh diagnostic
branch. For example, for the PRs above:

```bash
python3 <this skill>/../wrap-up-session/scripts/batch.py close --check-only master batch/example-probe 17 -- bash tests/run.sh
```

If that prefix passes, extend it into the second half. If it fails, halve
the prefix again. For an interaction, test the suspected branch on its own
and retain the smallest combination that reproduces the failure. If a
remote input has changed, use a local diagnostic branch at the printed base,
merge the printed head SHAs for the chosen subset, and run the same command
through `cached-suite.sh`. Send the failing branch or combination, pinned
commits, and suite output to the responsible worker or workers. After their
fixes, close a fresh integration branch with the revised list of heads.
