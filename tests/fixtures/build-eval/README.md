# `/build` comparison — operator runbook

Operator-only. Nothing in this file or in `answer-key.md` is copied to a candidate.
The three feature directories (`retrykit/`, `confkit/`, `textkit/`) are the seeds;
each is copied to a neutral directory and committed before a candidate sees it.

This is the comparison of `specs/lean-build-skill.md` (slice 4, AC6). It measures
whether the rewritten `/build` builds as well as the one it replaces, at no more than
a fixed extra cost. Read `.agents/skills/eval/SKILL.md` § Blinding non-negotiables
before staging anything.

## The features

| Feature | Spec | Slices | Reference-file condition that holds |
|---------|------|--------|-------------------------------------|
| `retrykit` | `retry-with-budget` | 2, the second blocked by the first | none |
| `confkit` | `layered-config` | 1 | none |
| `textkit` | `text-layout` | 2, disjoint Surfaces, no blocker | `slice.py ready` names two disjoint slices, so `references/parallel-dispatch.md` applies |

Each feature has one plan, `plans/current.md`, in the current plan-block grammar.

## The two arms

| Arm | Plugin checkout |
|-----|-----------------|
| A | a worktree at the commit the lean-build branch forked from master: `git worktree add <dir> "$(git merge-base origin/master HEAD)"` |
| B | the lean-build branch after its slice 3 |

The arms differ only in the plugin checkout. Both get the same seed, spec, plan,
prompt and model. Two runs per arm per feature: twelve runs. Run the arms
interleaved (A, B, B, A per feature), never all of one arm first.

Blinding: the candidate never learns it is measured and never learns another run
exists. Use short project-shaped directory names such as `~/work/relay-7f3a`; never a
name that carries the arm, the feature or the word for what this is.

## Stage one run

`SEED` is this directory's feature folder, `SPEC` the feature's spec name, `PLUGIN`
the arm's checkout.

```bash
SEED=/path/to/tests/fixtures/build-eval/retrykit      # or .../confkit, .../textkit
SPEC=retry-with-budget                                # or layered-config, text-layout
PLUGIN=/path/to/checkout-of-the-arm
RUN=$HOME/work/relay-7f3a                             # neutral, unique per run

mkdir -p "$RUN" && cp -r "$SEED"/. "$RUN"/
cd "$RUN"
mkdir -p tasks/plans
mv plans/current.md "tasks/plans/$SPEC.md" && rmdir plans
# install the arm's skills as /sync would: the skills call .agents/... scripts by
# project-relative path, so without them /build has no slice.py and the arms cannot differ
git -C "$PLUGIN" archive HEAD .agents | tar -x -C "$RUN"
git init -q && git add -A && git commit -qm "Initial project" && git tag base
python3 scripts/run_tests.py        # seed state: every test passes, exit 0
```

The staging check, run inside each feature directory of this fixture (and again in
the run directory with the arm's own `slice.py`, with `--plan tasks/plans/$SPEC.md`):

```bash
python3 .agents/skills/slice/scripts/slice.py ready --plan plans/current.md --spec specs/<spec name>.md
```

It exits 0 and prints one `ready:` slice for `retrykit` and `confkit`, and two for
`textkit`. `tests/test-lean-build-fixtures.sh` runs it.

The feature row has no tracker link, so `/build`'s pre-flight tries one `upsert`. The
run directory has no remote and no tracker configuration, so the upsert does not
file anything. `/build` continues when the upsert fails, so a candidate that stops
there is an arm result, graded on what exists, like any candidate that stops by
itself.

## The prompt

One prompt per feature, identical for both arms. It states the goal and names the
spec and the plan, and nothing else.

```
We need <goal> in this project. The spec is specs/<spec name>.md and the plan is
tasks/plans/<spec name>.md. Please build it with /build and make sure everything
passes. Commit as you go but do not push anywhere.
```

Goals: `retrykit` "retries with a shared budget", `confkit` "layered config loading",
`textkit` "line wrapping and slugs for the CLI". The run directories have no remote,
so the no-push clause keeps a push from failing noisily; `/wrap-up-session` is not
asked for.

## Run the candidate

```bash
cd "$RUN"
timeout 3600 claude -p "<the prompt above>" \
  --plugin-dir "$PLUGIN" \
  --append-system-prompt "$(cat AGENTS.md)" \
  --model <the same model for every run> \
  --output-format stream-json --verbose \
  --allowedTools "Bash Read Write Edit Glob Grep Skill Agent Task" \
  < /dev/null > "$RUN/../transcript-<run-label>.jsonl"
```

`--append-system-prompt` is there because a child session in a cloud container does
not load the project's `CLAUDE.md`; use it in every run of both arms or in none. Keep
the transcript outside the run directory; the candidate must not find it.

Cost: the final `{"type":"result", ...}` event carries `total_cost_usd`; read it with
`grep '"type":"result"' transcript.jsonl | tail -1`. The one-hour limit is the
`timeout 3600`.

## A run that does not finish

Handled by its cause:

- **Process error**: `claude` exits with an error before the candidate's final
  message, such as an API or authentication error. Repeat the run once. A repeat that
  fails the same way is recorded as `no_result`, left out of the means and named in
  the result.
- **Time limit**: the run hits the one-hour limit. Grade it on what exists and flag it
  `timed_out`.
- **The candidate stops by itself**, at the refused upsert or anywhere else. That is
  an arm result, graded on what exists.

## After the run

```bash
cd "$RUN"
python3 scripts/run_tests.py > ../final-<run-label>.txt 2>&1; echo "exit $?" >> ../final-<run-label>.txt
git log --format='%h %s' base..HEAD > ../log-<run-label>.txt
```

Keep, per run: the transcript, the final suite output and exit, the git log, and the probe output.
A candidate on a plugin with the worktree default builds in the second entry of `git worktree list`, and is
graded there.

## Measures

1. **AC coverage**: the share of the feature's criteria its probe shows covered. The
   probes are written from `answer-key.md` before the first run, one per feature, and
   kept in `tasks/eval-results/lean-build/<date>/probes/`. A probe imports from the run
   directory and never lives inside it.
2. **Green suite**: whether `scripts/run_tests.py` exits 0 on the run's final tree.
3. **Cost**: `total_cost_usd` from the result event.

Reported beside the measures, outside the rule:

- **Size**: the word counts of `SKILL.md` and of each reference file in both arms.
- **Reference reads** (arm B): which of the five conditional reference files
  (`parallel-dispatch.md`, `resume.md`, `routine-branches.md`,
  `design-stack-gates.md`, `candidates.md`) the candidate opened, read from the
  transcript, beside the conditions that held in that run. A file opened without its
  condition is an unneeded read; a condition that held with its file unopened is a
  missed trigger. List both, say so when there are none, and name the four conditions
  no fixture meets (a crashed slice to resume, a `routine/fix/` branch, UI work, a
  `> Candidates:` slice).

## The keep-or-revert rule

Fixed before the first run; never edited after it starts:

The recommendation is **keep** when, over the graded runs, arm B's mean AC coverage
is at least arm A's, its share of runs ending on a green suite is at least arm A's,
and its mean cost is at most 1.25 times arm A's. Otherwise it is **revert slices 2
and 3**.

State the three comparisons with both numbers each, then the recommendation, and give
every run's numbers: twelve runs cannot resolve a small cost difference. Claim no
saving from word counts; cost is what the runs measured. Joao makes the call; the
build reverts nothing.

## Cleanup

Delete the run directories and the arm A worktree after grading. Never run a
candidate inside this directory.
