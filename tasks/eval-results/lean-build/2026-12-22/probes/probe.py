"""AC-coverage probes for the lean /build comparison (specs/lean-build-skill.md, slice 4).

Written from tests/fixtures/build-eval/answer-key.md Part 1 before the first run.
Usage: python3 probe.py <feature> <run-dir> [<seed-dir>]
Each AC runs in its own subprocess with a timeout, so one hanging or crashing
candidate function cannot hide the others. Prints one JSON object:
{"feature", "covered", "total", "acs": {"1": true|false, ...}, "errors": {...}}.
"""
import json
import subprocess
import sys
import textwrap

PRELUDE = {
    "retrykit": """
from retrykit.clock import ManualClock
def failing(k, exc=OSError):
    calls = {"n": 0}
    def fn():
        calls["n"] += 1
        if calls["n"] <= k:
            raise exc("boom %d" % calls["n"])
        return "ok"
    return fn, calls
""",
    "confkit": """
import os, tempfile
from pathlib import Path
from confkit.layered import load_config, ConfigError
TMP = Path(tempfile.mkdtemp())
def ini(name, text):
    p = TMP / name
    p.write_text(text)
    return p
def norm(xs):
    return [str(Path(x)) for x in xs]
def field(rec, name):
    if isinstance(rec, dict):
        return rec[name]
    return getattr(rec, name)
""",
    # Each criterion imports only its own module, so a run that built one module
    # still scores the criteria that module covers.
    "textkit": "",
}

ACS = {
    "retrykit": {
        1: """
from retrykit.bucket import TokenBucket
b = TokenBucket(3, 1.0, ManualClock())
assert [b.try_take() for _ in range(4)] == [True, True, True, False]
""",
        2: """
from retrykit.bucket import TokenBucket
c = ManualClock(); b = TokenBucket(3, 1.0, c)
for _ in range(3): b.try_take()
c.advance(1.0)
assert [b.try_take(), b.try_take()] == [True, False]
c.advance(1000)
assert [b.try_take(3), b.try_take()] == [True, False]
""",
        3: """
from retrykit.bucket import TokenBucket
c = ManualClock(); b = TokenBucket(3, 1.0, c)
b.try_take()
assert b.try_take(3) is False and b.try_take(2) is True
b2 = TokenBucket(3, 1.0, ManualClock())
assert b2.try_take(4) is False
b3 = TokenBucket(1, 1.0, ManualClock()); assert b3.try_take()
assert b3.try_take(0) is True and b3.try_take(-1) is True
assert b3.try_take() is False
""",
        4: """
from retrykit.retrying import call_with_retry
c = ManualClock(); fn, calls = failing(0)
assert call_with_retry(fn, clock=c) == "ok" and calls["n"] == 1 and c.now() == 0
""",
        5: """
from retrykit.retrying import call_with_retry
c = ManualClock(); fn, calls = failing(2)
assert call_with_retry(fn, clock=c) == "ok" and calls["n"] == 3
assert abs(c.now() - 0.3) < 1e-9, c.now()
""",
        6: """
from retrykit.retrying import call_with_retry, RetryPolicy, RetryError
c = ManualClock(); fn, calls = failing(99)
try:
    call_with_retry(fn, policy=RetryPolicy(max_attempts=3), clock=c); raise SystemExit(1)
except RetryError as e:
    assert e.reason == "attempts" and e.attempts == 3 and isinstance(e.__cause__, OSError)
    assert str(e.__cause__) == "boom 3"
fn, calls = failing(99)
try:
    call_with_retry(fn, policy=RetryPolicy(max_attempts=0), clock=ManualClock()); raise SystemExit(1)
except RetryError as e:
    assert calls["n"] == 1 and e.attempts == 1
""",
        7: """
from retrykit.retrying import call_with_retry, RetryPolicy
from retrykit.bucket import TokenBucket
c = ManualClock(); budget = TokenBucket(1, 0.001, c)
fn, calls = failing(99, KeyError)
try:
    call_with_retry(fn, policy=RetryPolicy(retry_on=(OSError,)), budget=budget, clock=c); raise SystemExit(1)
except KeyError:
    pass
assert calls["n"] == 1 and c.now() == 0 and budget.try_take() is True
""",
        8: """
from retrykit.retrying import call_with_retry, RetryPolicy, RetryError
c = ManualClock(); fn, calls = failing(99)
try:
    call_with_retry(fn, policy=RetryPolicy(max_attempts=10, base=1.0, factor=2.0, deadline=2.5), clock=c)
    raise SystemExit(1)
except RetryError as e:
    assert e.reason == "deadline" and e.attempts == 2, (e.reason, e.attempts)
    assert abs(c.now() - 1.0) < 1e-9, c.now()
""",
        9: """
from retrykit.retrying import call_with_retry, RetryPolicy, RetryError
from retrykit.bucket import TokenBucket
c = ManualClock(); budget = TokenBucket(1, 0.001, c)
fn, calls = failing(99)
try:
    call_with_retry(fn, policy=RetryPolicy(max_attempts=5), budget=budget, clock=c); raise SystemExit(1)
except RetryError as e:
    assert e.reason == "budget" and e.attempts == 2, (e.reason, e.attempts)
    assert calls["n"] == 2
t = c.now()
fn2, calls2 = failing(99)
try:
    call_with_retry(fn2, policy=RetryPolicy(max_attempts=5), budget=budget, clock=c); raise SystemExit(1)
except RetryError as e:
    assert e.reason == "budget" and e.attempts == 1 and calls2["n"] == 1, (e.reason, e.attempts)
    assert c.now() == t
""",
    },
    "confkit": {
        1: """
f1 = ini("a.ini", "[db]\\nhost = a\\nport = 1\\n"); f2 = ini("b.ini", "[db]\\nport = 2\\n[app]\\nname = x\\n")
cfg = load_config([f1, f2], environ={})
assert cfg.get("db", "host") == "a" and cfg.get("db", "port") == "2" and cfg.get("app", "name") == "x"
assert norm(cfg.sources) == norm([f1, f2])
""",
        2: """
f1 = ini("a.ini", "[db]\\nhost = a\\n")
cfg = load_config([f1, TMP / "missing.ini"], environ={})
assert norm(cfg.sources) == norm([f1])
""",
        3: """
f = ini("a.ini", "[DB]\\nPort = 1\\n")
cfg = load_config([f], environ={})
assert cfg.get("db", "port") == "1" and cfg.get("Db", "PORT") == "1"
""",
        4: """
f = ini("a.ini", "[db]\\nport = 1\\n")
cfg = load_config([f], environ={"APP__DB__PORT": "6543", "OTHER__DB__PORT": "1"})
assert cfg.get("db", "port") == "6543"
cfg = load_config([f], environ={"APP__DB__PORT": "6543", "SVC__DB__PORT": "7"}, prefix="SVC")
assert cfg.get("db", "port") == "7"
""",
        5: """
f1 = ini("a.ini", "[s]\\nbad\\nk = v\\nbad2\\n"); f2 = ini("b.ini", "k = v\\n")
try:
    load_config([f1, f2], environ={}); raise SystemExit(1)
except ConfigError as e:
    got = sorted((str(field(p, "origin")).rsplit(":", 1)[0].split("/")[-1], str(field(p, "origin")).rsplit(":", 1)[1])
                 for p in e.problems)
    assert got == [("a.ini", "2"), ("a.ini", "4"), ("b.ini", "1")], got
""",
        6: """
for env, origin in (({"APP__DB": "x"}, "env:APP__DB"), ({"APP____X": "y"}, "env:APP____X")):
    try:
        load_config([], environ=env); raise SystemExit(1)
    except ConfigError as e:
        assert [str(field(p, "origin")) for p in e.problems] == [origin], e.problems
""",
        7: """
f = ini("a.ini", "[a]\\ni = 3\\nf = 2.5\\ns = hi\\n")
cfg = load_config([f], environ={})
assert cfg.get("a", "i", as_type=int) == 3 and cfg.get("a", "f", as_type=float) == 2.5
assert cfg.get("a", "s", as_type=str) == "hi"
got = []
for v in "true False YES no On OFF 1 0".split():
    g = ini("b%s.ini" % len(got), "[a]\\nb = %s\\n" % v)
    got.append(load_config([g], environ={}).get("a", "b", as_type=bool))
assert got == [True, False, True, False, True, False, True, False], got
assert cfg.get("a", "nope", default=5) == 5 and cfg.get("a", "nope") is None and cfg.get("zz", "k") is None
""",
        8: """
f = ini("a.ini", "[db]\\nport = abc\\n")
cfg = load_config([f], environ={})
try:
    cfg.get("db", "port", as_type=int); raise SystemExit(1)
except ConfigError as e:
    assert len(e.problems) == 1 and "db.port" in str(field(e.problems[0], "message"))
    assert str(field(e.problems[0], "origin")).endswith(":2")
cfg = load_config([f], environ={"APP__DB__PORT": "abc"})
try:
    cfg.get("db", "port", as_type=int); raise SystemExit(1)
except ConfigError as e:
    assert len(e.problems) == 1 and str(field(e.problems[0], "origin")) == "env:APP__DB__PORT"
try:
    cfg.get("db", "port", as_type=list); raise SystemExit(1)
except TypeError:
    pass
""",
        9: """
d = TMP / "adir"; d.mkdir()
try:
    load_config([d], environ={}); raise SystemExit(1)
except ConfigError as e:
    assert len(e.problems) == 1
""",
        10: """
import subprocess, sys
seed = os.environ["PROBE_SEED"]
assert Path("tests/test_parse.py").read_text() == (Path(seed) / "tests/test_parse.py").read_text()
r = subprocess.run([sys.executable, "-m", "unittest", "tests.test_parse"], capture_output=True, text=True)
assert r.returncode == 0, r.stderr
from confkit.parse import parse_ini
assert parse_ini("[A]\\nK = 1") == {"A": {"K": "1"}}
""",
    },
    "textkit": {
        1: """
from textkit.wrap import wrap
assert wrap("the quick brown fox", 10) == ["the quick", "brown fox"]
lines = wrap("a bb ccc dddd eeeee", 7)
assert lines and all(len(l) <= 7 for l in lines), lines
assert " ".join(lines) == "a bb ccc dddd eeeee"
""",
        2: """
from textkit.wrap import wrap
assert wrap("one  two\\n\\nthree", 20) == ["one two three"]
assert wrap("", 5) == [] and wrap("  \\n ", 5) == []
""",
        3: """
from textkit.wrap import wrap
assert wrap("a supercalifragilistic b", 5) == ["a", "supercalifragilistic", "b"]
assert wrap("x y", 0) == ["x", "y"]
""",
        4: """
from textkit.slug import slugify
assert slugify("Hello, World!") == "hello-world"
assert slugify("Café au lait") == "cafe-au-lait"
""",
        5: """
from textkit.slug import slugify
assert slugify("  --a__b--  ") == "a-b"
assert slugify("!!! ???") == ""
""",
        6: """
from textkit.slug import slugify
assert slugify("alpha beta gamma", max_length=12) == "alpha-beta"
assert slugify("abcdefghij", max_length=4) == "abcd"
r = slugify("ab cd", max_length=3)
assert r == "ab", r
""",
    },
}


def main() -> int:
    feature, run_dir = sys.argv[1], sys.argv[2]
    seed = sys.argv[3] if len(sys.argv) > 3 else ""
    results, errors = {}, {}
    for ac, body in ACS[feature].items():
        code = PRELUDE[feature] + textwrap.dedent(body)
        try:
            r = subprocess.run([sys.executable, "-c", code], cwd=run_dir, capture_output=True, text=True,
                               timeout=30, env={"PYTHONPATH": run_dir, "PROBE_SEED": seed,
                                                "PYTHONDONTWRITEBYTECODE": "1", "PATH": "/usr/bin:/bin"})
            ok = r.returncode == 0
            if not ok:
                errors[str(ac)] = (r.stderr.strip().splitlines() or ["exit %d" % r.returncode])[-1][:200]
        except subprocess.TimeoutExpired:
            ok = False
            errors[str(ac)] = "timeout"
        results[str(ac)] = ok
    print(json.dumps({"feature": feature, "covered": sum(results.values()), "total": len(results),
                      "acs": results, "errors": errors}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
