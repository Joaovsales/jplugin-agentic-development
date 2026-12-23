# Static self-review and diff-stat in /build

`/build` § *Step 4 — Static Self-Review* reviews a slice once more in the context that built it, and
Slice Close records how much the slice changed. This file holds the measuring
commands and the `> Blocked:` line.

## Measuring the self-review

`<pre-tree>` is the snapshot Step 4 took before the prompt; `<gate-base>` is the
slice's, from its `> Dispatched:` line. After the edits and the green re-run:

```bash
# the slice as it stood before the self-review
git diff --numstat --no-renames <gate-base> <pre-tree> | python3 <this skill>/scripts/diff_stat.py
# the self-review's own edits
python3 <this skill>/scripts/diff_stat.py --base <pre-tree>
# the files it touched
git diff --name-only --no-renames <pre-tree> "$(python3 <this skill>/../quality-gate/scripts/gate-integrity.py --snapshot)"
```

`<N>` is the self-review's added plus deleted lines as a percentage of the
slice's added plus deleted lines. Exit 1 from `diff_stat.py` means no number:
fix the base and run it again, never read it as zero.

Always compare two trees. `git diff <pre-tree>` alone ignores untracked files: it
misses a new file and reports one the snapshot holds as deleted.

## When it is a redesign

Over about 20%, or a touched file outside a parallel slice's Surface, the edits
are a second design rather than a clean-up. Write this under the slice heading, on one
line, and take the blocked exit of `/build` § *Step 1 — Implement the Slice*:

```
> Blocked: self-review changed <N>% of the slice (+<add> -<del>), files outside the Surface: <paths or none> | tried: the self-review; its edits are in the tree | needs: accept them, or restore tree <pre-tree> — the user decides
```

`slice.py ready` refuses the whole plan (exit 2) when `tried:` or `needs:` is
missing or empty. With all three fields it holds back this slice and those
waiting on it, and lists the rest.

The line reaches the user through the Phase 6 report, which opens with what is
blocked and why. `/quality-gate` is not told about it: Phases 1.5 to 4.5
cover closed slices. The user unblocks the slice by deleting the line.

The 20% is a judgment, not a measurement: a clean-up of a session-sized slice
rarely rewrites a fifth of it.

## The diff-stat at Slice Close

`python3 <this skill>/scripts/diff_stat.py --base <gate-base>` prints one line for the
handover's `> Surface:` line:

```
diff-stat: +<add> -<del> | prod +<add> -<del> | test +<add> -<del>
```

Add `— as expected`, `— prod-heavy` or `— test-heavy` for the size of the request.
Nothing stops on it. A parallel batch shares one gate base, so these numbers, and
the slice size behind `<N>`, cover the batch.

A file is test when `gate-integrity.py`'s `is_test_file` says so, or when it lies
under a `fixtures/` or `__snapshots__/` directory. The rest is prod, including
`foo-test.js`, which `is_test_file` does not match. Binary files count as 0 lines.

## Relation to /make-it-simpler

The prompt is a shorter copy of `/make-it-simpler`'s, not a call to it: it drops
that skill's slow-path and always-loaded-bulk checks, and its bar, commits and
before-and-after proof. Use `/make-it-simpler` for a whole branch.
