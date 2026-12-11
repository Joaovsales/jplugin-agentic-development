# Lens: `security` — security and load

**Question**: "What breaks in production?" — a vulnerability (injection, auth, secrets, unsafe input handling), or a pattern that fails under the load this code actually runs at.

Tag every finding from this lens `(lens: security)`.

## Security checklist
Apply the `/security-scan` checklist (`<this skill>/../security-scan/SKILL.md`) over **the gate's own file list** — the paths the dispatch names, untracked files included, `--scope` honoured — not the `git diff --name-only` list the skill builds when it is invoked on its own.

## Load
State the load first, `Load assumed: <who and how many run this> (source: <path | none found>)`, looked up as `<this skill>/../../references/finding-model.md` § *Expected load* says, and check the same file list for its scale patterns.

Then scan the gate's own file list for wasted work on hot paths:

```bash
python3 <this skill>/../perf/scripts/scan.py --format findings <the gate's own file list>
```

It prints N+1 calls, awaits inside loops and independent awaits run one after another, each at its `file:line`. Each line is a scale finding at `confidence: 50` — a pattern match; read the loop once against the stated load and the checklist in `<this skill>/../perf/references/non-pessimization.md`: on a path that load reaches, it rises to 75; otherwise drop it with a word.
