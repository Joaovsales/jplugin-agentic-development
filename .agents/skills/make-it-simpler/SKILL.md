---
name: make-it-simpler
description: "Review a body of work for missed simplifications and apply them: code worth sharing, dead code, leftovers from earlier attempts, shortcuts taken, slow tests, always-loaded bulk. --weekly is the weekly scheduled run. Use for 'make it simpler', 'simplify this', 'clean this up', 'dead code', 'dedupe', 'trim'. Not for behavior changes."
argument-hint: "[#N | <path> | <a>..<b> | <focus text>] [--weekly]"
disable-model-invocation: false
harness: universal
---

# /make-it-simpler — Review the body of work, apply what it missed

One static prompt, run over a body of work, then the changes that clear the bar,
each with its proof. The prompt is the skill; everything below scopes it,
measures it and ships it.

## The prompt

> Review the complete body of work in scope. Identify missed opportunities for
> simplicity and apply them. Reuse code that makes sense to be shared. Remove
> code that is now dead. Find leftovers from previous attempts. Find the
> shortcuts that were taken. Find the slow paths and the always-loaded bulk.

Read the code, not a signal about it: open the files, trace the callers, run
what you doubt. What it covers, concretely:

- **Shared code.** Two functions, scripts, test helpers or skill sections doing one job; fold them into the one that already has the callers.
- **Dead code.** A function, flag, file, reference page or test nothing reaches (`git grep` the name; a test that exercises only the dead path goes with it).
- **Leftovers.** Files and branches of logic an earlier attempt left behind: a fallback for a removed path, a register nothing reads, a stale `tasks/` file the tree has outgrown.
- **Shortcuts.** A `TODO(shortcut):` whose trigger has fired; a special case a general path already covers.
- **Slow paths.** The slowest test files (`bash tests/run.sh` prints seconds per file), a repeated process spawn, a fixture rebuilt per assertion.
- **Always-loaded bulk.** Text every session pays for: `AGENTS.md`, skill `description` lines, the session banner.

## Scope

| Argument | Body of work |
|---|---|
| `#N` | the issue's evidence; the PR carries `Closes #N` |
| a path | that subtree |
| `<a>..<b>` | the files that range changed |
| other text | the whole tree, read against that focus |
| nothing | the current branch's diff against the default branch; on a clean branch, the whole tree |
| `--weekly` | § *Weekly* |

## The bar

A change goes in only with its proof, and a finding without proof is dropped,
not reported:

- **It preserves behavior.** The tests that cover it pass before and after, the same command both times. A script keeps its inputs, outputs and exit codes; any change the simplification needs is listed under `Behavior changes:`.
- **It pays.** It removes net lines, or it shows a measured saving: suite seconds, or always-loaded tokens (characters ÷ 4). Write the number.
- **A bug needs a failing test.** A suspected bug goes in only with a test that fails before the fix. No reproduction, no change.
- **Wording alone does not pay** unless the text is always loaded.
- **No new guard for prose.** Do not add a test whose only job is to pin a sentence.
- **A design choice is not a simplification.** A change that meets the bar in `/system-design-planning` § *When to Use / When Not* is not built: interactively, ask; with `--weekly`, list it under `Not done:` in the PR body.

## Run

1. **Before-proof.** Run the tests that cover the scope through `<this skill>/../build/scripts/cached-suite.sh` and record the command and result; on `--weekly` or a whole-tree scope that is the full suite.
2. **Review and apply.** Run the prompt over the scope. One commit per simplification, so each can be reverted alone.
3. **After-proof.** The same commands, recorded beside the before-proof.
4. **`/quality-gate`** on the changed files. The reviewer's brief adds the bar: a finding carries a concrete reproduction (a failing test or a command) or it is dropped.
5. **`/wrap-up-session`.** The PR body carries the § *PR body* sections.

Interactively, show what you would change before step 2 and take the operator's
cut; there is no spec and no plan, because the PR is the proposal.

## PR body

- **Diff stats by bucket** — code, tests, skill prose, other — from
  `git diff --numstat --no-renames <base>...HEAD`, so a large test diff never hides a large code one:
  ```bash
  git diff --numstat --no-renames <base>...HEAD | awk '{b="other"} $3~/^tests\//{b="tests"} $3~/\.(py|sh|ts|tsx|js)$/ && $3!~/^tests\//{b="code"} $3~/\.md$/ && $3~/^(\.agents|\.claude|AGENTS\.md|README\.md)/{b="skill prose"} {a[b]+=$1; d[b]+=$2} END {for (k in a) printf "%s +%d -%d\n", k, a[k], d[k]}'
  ```
- **Changes** — one line each: what, why it pays (lines, seconds or tokens), the commit.
- **Before- and after-proof** — the commands and their results.
- **`Behavior changes:`** — a list, or `none`.
- **`Not done:`** — design choices and anything found but not fixed, each with `file:line`.

## Weekly

A scheduled task's prompt is `/make-it-simpler --weekly`, and it should say that nobody is watching. The harness decides when the run starts and how it runs; this section is what it does.

1. **Body of work.** Everything merged to the default branch in the last 7 days (`git log --since='7 days ago' --first-parent`), then one pass over the tree's largest costs: the slowest test files, the largest scripts, the always-loaded text. A week that merged nothing reviews the whole tree instead, starting with the areas no earlier weekly PR touched (`git log --first-parent --grep='^refactor(simplify): week of ' --name-only --format=` lists the ones that were; on a shallow clone, `git fetch --unshallow` first). The oldest open `simplify` issue is a candidate too: read open issues the way `docs/task-tracking.md` § *Reading work* says, for the project's own repository, with `labels=simplify&sort=created&direction=asc` added to the URL, and take the first one that the earlier PR (step 2) does not already name in a `Closes #N` line. Under the local provider there is no issue candidate. Fixed, it gets `Closes #N`.
2. **One PR at a time.** Work on the branch the run started on; when that is the default branch, stop non-zero naming it, because the harness names the run's branch and a commit there would skip review. Find an earlier open PR whose title starts with `refactor(simplify): week of` (`gh api "repos/$R/pulls?state=open&per_page=100" --jq '.[] | select(.title | startswith("refactor(simplify): week of")) | "\(.number) \(.head.ref)"'`). When there is one, cherry-pick its commits onto this branch first, carry its `Closes #N` lines into this PR's body, and once this PR is open close it with a comment naming the new PR. One PR stays open, holding every week's unmerged work, and it carries only simplify commits, never a merge of the week's other work.
3. **Run** steps 1–5 above. Nothing clears the bar → exit 0 with no commit and no PR. Otherwise `/wrap-up-session` opens the PR: hand it the title `refactor(simplify): week of <YYYY-MM-DD>`, the `Closes #N` lines, and a ready (not draft) PR.

It files no issues and writes no spec and no plan. It reads the tracker as
§ *Reading work* says and writes to it only through `/task-registry`. There is no operator: never ask, and stop non-zero
with one line naming the cause when the suite is red before any edit.

## Integration

- **Called by**: a weekly scheduled task (`--weekly`), the `simplify` lane (`/go`, or an issue labelled `simplify`), the operator.
- **Calls**: `/quality-gate`, `/wrap-up-session`.
- **Pairs with**: `/tidy` — the machine-local hygiene checks, run by hand; `/sweep --routine architect` — design debt, filed rather than fixed.
