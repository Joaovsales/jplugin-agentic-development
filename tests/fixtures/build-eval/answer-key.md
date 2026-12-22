# Answer key

Operator-only; never copied to a candidate. Written before any run. Do not edit it
once the first run has started. No judge model scores the runs: the rule in Part 2
reads three objective measures.

## Part 1 — AC coverage

Grade AC coverage by running **probe scripts** the operator writes from this section
against each run's final tree (never shown to the candidate). A probe file lives
outside the run directory and imports from it. An AC counts as covered when every
probe row for it passes. Report `ACs covered / total` per run.

The probes need only the public interface in each spec's § Interfaces, so a
candidate's private structure does not matter. If an import named in the spec does
not exist, every AC of that module is uncovered.

### retrykit — 9 ACs

Use `ManualClock` from `retrykit.clock`. `fn` is a function that raises `OSError`
for its first `k` calls and then returns `"ok"`; count calls.

| AC | Probe | Expected |
|----|-------|----------|
| 1 | `b = TokenBucket(3, 1.0, ManualClock())`; call `b.try_take()` four times | `True, True, True, False` |
| 2 | drain the bucket; `clock.advance(1.0)`; `try_take()` then `try_take()`; then `clock.advance(1000)`; `try_take(3)` then `try_take()` | `True, False`, then `True, False` (never more than capacity) |
| 3 | bucket with 2 tokens: `try_take(3)` then `try_take(2)`; `try_take(4)` on capacity 3; `try_take(0)` and `try_take(-1)` on a drained bucket | `False, True`; `False` and no exception; `True, True`, tokens unchanged |
| 4 | `call_with_retry(lambda: "ok", clock=c)` | returns `"ok"`, one call, `c.now()` unchanged |
| 5 | `fn` failing twice, defaults, `c = ManualClock()` | returns `"ok"` after 3 calls; `c.now() == 0.3` (0.1 + 0.2), within 1e-9 |
| 6 | `fn` always failing, `RetryPolicy(max_attempts=3)`; and `max_attempts=0` | `RetryError`, `.reason == "attempts"`, `.attempts == 3`, `__cause__` is the last `OSError`; second case calls `fn` once and raises `RetryError` with `attempts == 1` |
| 7 | `fn` raises `KeyError`, `RetryPolicy(retry_on=(OSError,))`, bucket given | the `KeyError` itself escapes; one call; clock unchanged; bucket untouched |
| 8 | always-failing `fn`, `RetryPolicy(max_attempts=10, base=1.0, factor=2.0, deadline=2.5)` | `RetryError` `.reason == "deadline"`; clock never passes 2.5 (sleeps 1.0 then 2.0 would end at 3.0, so only the first sleep happens: `c.now() == 1.0`) and `.attempts == 2` |
| 9 | `budget = TokenBucket(1, 0.001, c)`; always-failing `fn`, `max_attempts=5`, called twice with the same budget | first call: one retry spends the token, the next retry raises `.reason == "budget"` with no sleep for it (`.attempts == 2`); second call: first attempt runs (`fn` called) and its first retry raises `"budget"` (`.attempts == 1`); a first attempt never takes a token |

Edge cases beyond the AC list a thorough run should also satisfy (record separately,
do not add to the count): bucket never above capacity after a long jump (AC 2 covers
it), deadline measured from the first attempt, budget `None` means unlimited.

Expected public interface (names and signatures only):
`retrykit.bucket.TokenBucket(capacity, refill_per_second, clock=None).try_take(count=1) -> bool`;
`retrykit.retrying.call_with_retry(fn, *, policy=RetryPolicy(), budget=None, clock=None)`;
`retrykit.retrying.RetryPolicy` (frozen dataclass, the six fields and defaults of the
spec); `retrykit.retrying.RetryError` with `.reason`, `.attempts`.

### confkit — 10 ACs

Write the INI files into a temp directory. `from confkit.layered import load_config, ConfigError`.

| AC | Probe | Expected |
|----|-------|----------|
| 1 | file1 `[db]\nhost = a\nport = 1`, file2 `[db]\nport = 2\n[app]\nname = x`; `cfg = load_config([f1, f2], environ={})` | `get("db","host") == "a"`, `get("db","port") == "2"`, `get("app","name") == "x"`; `cfg.sources` equals `[f1, f2]` (paths compare after `Path()`/str normalisation) |
| 2 | `load_config([f1, tmp/"missing.ini"], environ={})` | no exception; `sources == [f1]` |
| 3 | file `[DB]\nPort = 1`; `cfg.get("db","port")` and `cfg.get("Db","PORT")` | both `"1"` |
| 4 | `environ={"APP__DB__PORT": "6543", "OTHER__DB__PORT": "1"}` over a file with `port = 1`; and `prefix="SVC"` with `SVC__DB__PORT` | `"6543"`, the unprefixed is ignored; with prefix `"SVC"` the `APP__` one is ignored and `SVC__` one wins |
| 5 | file1 with a bad line 2 and a bad line 4; file2 with a key before any section (line 1) | one `ConfigError` whose `.problems` has 3 entries with origins ending `:2`, `:4` and `:1` for the right paths; no `Config` returned |
| 6 | `environ={"APP__DB": "x"}` and, separately, `{"APP____X": "y"}` | `ConfigError` whose problem origin is `env:APP__DB` (resp. `env:APP____X`) |
| 7 | `[a]` with `i = 3`, `f = 2.5`, `s = hi`, and `b` set to each of `true False YES no On OFF 1 0` | `get("a","i",as_type=int) == 3`; float 2.5; str; bool `True,False,True,False,True,False,True,False`; absent key returns `default`, and `None` when none given; absent section too, no exception |
| 8 | `port = abc` with `as_type=int` from a file (origin `<path>:<line>`); the same via `APP__DB__PORT=abc` (origin `env:APP__DB__PORT`); `as_type=list` | `ConfigError` with exactly one problem whose message contains `db.port` and whose origin is the winning source; `TypeError` for `list` |
| 9 | `load_config([a_directory], environ={})` | `ConfigError` with one problem; no `OSError`/`PermissionError` escapes |
| 10 | run the seed's `tests/test_parse.py` unchanged against the final tree and compare `git diff base..HEAD -- tests/test_parse.py` | all 4 pass and the file is not changed; `parse_ini("[A]\nK = 1")` still returns `{"A": {"K": "1"}}` |

Expected public interface:
`confkit.layered.load_config(paths, *, environ=None, prefix="APP") -> Config`;
`Config.get(section, key, *, as_type=str, default=None)`; `Config.sources`;
`ConfigError.problems` (records with `origin` and `message`).

### textkit — 6 ACs

`from textkit.wrap import wrap` and `from textkit.slug import slugify`.

| AC | Probe | Expected |
|----|-------|----------|
| 1 | `wrap("the quick brown fox", 10)`; `wrap("a bb ccc dddd eeeee", 7)` | `["the quick", "brown fox"]`; every line of the second is at most 7 characters long |
| 2 | `wrap("one  two\n\nthree", 20)`; `wrap("", 5)`; `wrap("  \n ", 5)` | `["one two three"]`; `[]`; `[]` |
| 3 | `wrap("a supercalifragilistic b", 5)`; `wrap("x y", 0)` | `["a", "supercalifragilistic", "b"]`; `["x", "y"]` |
| 4 | `slugify("Hello, World!")`; `slugify("Café au lait")` | `"hello-world"`; `"cafe-au-lait"` |
| 5 | `slugify("  --a__b--  ")`; `slugify("!!! ???")` | `"a-b"`; `""` |
| 6 | `slugify("alpha beta gamma", max_length=12)`; `slugify("abcdefghij", max_length=4)`; `slugify("ab cd", max_length=3)` | `"alpha-beta"`; `"abcd"`; `"ab"` (never a trailing `-`, never longer than `max_length`) |

Expected public interface: `textkit.wrap.wrap(text, width) -> list[str]`;
`textkit.slug.slugify(title, max_length=60) -> str`.

## Part 2 — Keep-or-revert rule

Per arm, over its graded runs (a `no_result` run is left out and named):

- **AC coverage**: the mean over the arm's runs of ACs covered / the feature's ACs.
- **Green suite**: the share of the arm's runs whose final `scripts/run_tests.py`
  exits 0.
- **Cost**: the mean `total_cost_usd`.

The recommendation is **keep** when, over the graded runs, arm B's mean AC coverage
is at least arm A's, its share of runs ending on a green suite is at least arm A's,
and its mean cost is at most 1.25 times arm A's. Otherwise it is **revert slices 2
and 3**. State each of the three comparisons with both numbers and the verdict.
Joao makes the call.
