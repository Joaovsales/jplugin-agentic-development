#!/usr/bin/env python3
"""job.py — resolve one pending job to exactly one outcome
(specs/resolve-each-wait-once.md).

    job.py start [--deadline <seconds>] -- <command> [args...]   # prints the id
    job.py wait <id> [--for <seconds>]
    job.py cancel <id>

`start` records the job and runs its command detached, so a wait can begin
before or after it ends, from any session or worktree that shares the
repository. `wait` returns the job's recorded outcome — `passed`, `failed`,
`not-run`, `cancelled` or `timeout` — or `pending` once `--for` seconds pass.
The first outcome recorded is final: a completion that arrives after `cancel`
or the deadline is noted as ignored and changes nothing.

Exit status of `wait`: 0 passed, 1 failed, 3 not-run, 4 cancelled or timeout,
5 pending, 2 usage or unknown id. Only 0 satisfies a gate.
"""
import argparse
import json
import os
import re
import secrets
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from pathlib import Path

#: Exit status per outcome; `pending` is not an outcome, only a wait that ended.
EXIT = {"passed": 0, "failed": 1, "not-run": 3, "cancelled": 4, "timeout": 4, "pending": 5}
#: The command's own exit status that means it ran nothing (cached-suite's refusal).
NOT_RUN_EXIT = 3
#: Log lines a non-passing outcome prints before its summary line.
LOG_TAIL = 40
#: Seconds between a waiter's checks: doubling from the first to the cap.
FIRST_CHECK, CHECK_CAP = 0.1, 2.0
#: A job's deadline, above cached-suite.sh's 3 h lock wait.
DEFAULT_DEADLINE = 14400
#: One wait call's bound, under the 10-minute foreground limit of Claude Code's Bash tool.
DEFAULT_FOR = 540
#: Seconds a stopped command has to exit on SIGTERM before SIGKILL.
STOP_GRACE = 10
#: Seconds a resolved record is kept; `start` removes older ones.
KEEP = 7 * 86400
#: The only id form `start` prints; anything else could name a path outside the store.
ID_FORM = re.compile(r"\d{8}T\d{6}Z-\d+-[0-9a-f]{6}")


def store() -> Path:
    try:
        common = subprocess.run(
            ["git", "rev-parse", "--path-format=absolute", "--git-common-dir"],
            capture_output=True, text=True, check=True).stdout.strip()
        return Path(common) / "jplugin-jobs"
    except (OSError, subprocess.CalledProcessError):
        return Path(tempfile.gettempdir()) / "jplugin-jobs"


def job_dir(job_id: str):
    """The id's record directory, or None (after the refusal) when there is none."""
    if not ID_FORM.fullmatch(job_id):
        print(f"job: invalid id {job_id}", file=sys.stderr)
        return None
    d = store() / job_id
    if not (d / "job.json").exists():
        print(f"job: unknown id {job_id}", file=sys.stderr)
        return None
    return d


def record(d: Path, outcome: str, code=None, *, late_note: bool = True) -> bool:
    """Write the outcome once. A later write loses, noted in `ignored`."""
    try:
        fd = os.open(d / "outcome", os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o644)
    except FileExistsError:
        if late_note:
            with open(d / "ignored", "a", encoding="utf-8") as f:
                f.write(f"job: late {outcome} ignored: outcome already recorded\n")
        return False
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump({"outcome": outcome, "exit": code}, f)
    return True


def read_outcome(d: Path):
    try:
        return json.loads((d / "outcome").read_text(encoding="utf-8"))
    except FileNotFoundError:
        return None
    except json.JSONDecodeError:
        return None  # the single write is still landing


def alive(pid_file: Path) -> bool:
    try:
        pid = int(pid_file.read_text())
        os.kill(pid, 0)
    except (FileNotFoundError, ValueError, ProcessLookupError):
        return False
    except PermissionError:
        return True
    # A dead runner nobody reaped (a container whose PID 1 is no init) still
    # answers kill 0; on Linux its state in /proc says it is a zombie.
    try:
        state = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[0]
    except (OSError, IndexError):
        return True
    return state != "Z"


def prune(root: Path) -> None:
    """Remove resolved records older than KEEP, so the store does not only grow."""
    cutoff = time.time() - KEEP
    for outcome in root.glob("*/outcome"):
        try:
            if outcome.stat().st_mtime < cutoff:
                shutil.rmtree(outcome.parent)
        except FileNotFoundError:
            pass  # another start pruned it first


def cmd_start(args) -> int:
    if not args.command:
        sys.exit("usage: job.py start [--deadline <seconds>] -- <command> [args...]")
    prune(store())
    job_id = f"{time.strftime('%Y%m%dT%H%M%SZ', time.gmtime())}-{os.getpid()}-{secrets.token_hex(3)}"
    d = store() / job_id
    d.mkdir(parents=True)
    deadline = time.time() + args.deadline
    (d / "job.json").write_text(json.dumps(
        {"command": args.command, "cwd": os.getcwd(), "deadline": deadline}), encoding="utf-8")
    runner = subprocess.Popen(
        [sys.executable, os.path.abspath(__file__), "_run", job_id],
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
        stderr=open(d / "runner.err", "w"), start_new_session=True)
    (d / "runner.pid").write_text(str(runner.pid))
    print(job_id)
    return 0


def cmd_run(args) -> int:
    """The detached runner: run the command, record what it did."""
    d = store() / args.id
    spec = json.loads((d / "job.json").read_text(encoding="utf-8"))
    with open(d / "log", "wb") as log:
        try:
            child = subprocess.Popen(spec["command"], cwd=spec["cwd"], stdin=subprocess.DEVNULL,
                                     stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
        except OSError as exc:
            log.write(f"job: cannot start: {exc}\n".encode())
            record(d, "not-run")
            return 0
        (d / "child.pid").write_text(str(child.pid))
        if read_outcome(d) is not None:
            stop(child.pid)  # cancelled before the command started
        try:
            code = child.wait(timeout=max(0.0, spec["deadline"] - time.time()))
        except subprocess.TimeoutExpired:
            record(d, "timeout")
            stop(child.pid)
            try:
                code = child.wait(timeout=STOP_GRACE)
            except subprocess.TimeoutExpired:
                os.killpg(child.pid, signal.SIGKILL)
                code = child.wait()
    outcome = "passed" if code == 0 else "not-run" if code == NOT_RUN_EXIT else "failed"
    record(d, outcome, code)
    return 0


def stop(pid: int) -> None:
    """Stop the command's whole process group, so a wrapped suite releases its lock."""
    try:
        os.killpg(pid, signal.SIGTERM)
    except (ProcessLookupError, PermissionError):
        pass


def stop_child(d: Path) -> None:
    """Stop the job's command, when the runner has started one."""
    try:
        stop(int((d / "child.pid").read_text()))
    except (FileNotFoundError, ValueError):
        pass  # not started yet: the runner checks the outcome before it waits


def report(job_id: str, d: Path, result: dict) -> int:
    outcome = result["outcome"]
    log = d / "log"
    if outcome != "passed" and log.exists():
        lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
        for line in lines[-LOG_TAIL:]:
            print(line)
    ignored = d / "ignored"
    if ignored.exists():
        sys.stderr.write(ignored.read_text(encoding="utf-8"))
    code = "-" if result.get("exit") is None else result["exit"]
    print(f"job: {job_id} {outcome} exit={code} log={log}")
    return EXIT[outcome]


def cmd_wait(args) -> int:
    d = job_dir(args.id)
    if d is None:
        return 2
    until = time.monotonic() + args.for_
    pause = FIRST_CHECK
    while True:
        result = read_outcome(d)
        if result is None and not alive(d / "runner.pid") and (d / "runner.pid").exists():
            # The runner died without recording: nothing it ran is evidence,
            # and its command, still running, must not keep a suite's lock.
            if record(d, "not-run", late_note=False):
                stop_child(d)
            result = read_outcome(d)
        if result is not None:
            return report(args.id, d, result)
        now = time.monotonic()
        if now >= until:
            print(f"job: {args.id} pending exit=- log={d / 'log'}")
            return EXIT["pending"]
        time.sleep(min(pause, until - now))
        pause = min(pause * 2, CHECK_CAP)


def cmd_cancel(args) -> int:
    d = job_dir(args.id)
    if d is None:
        return 2
    if record(d, "cancelled", late_note=False):
        stop_child(d)
        print(f"job: {args.id} cancelled")
        return 0
    result = read_outcome(d) or {"outcome": "pending"}
    print(f"job: {args.id} already {result['outcome']}")
    return 0


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(prog="job.py", description=__doc__.split("\n\n")[0])
    sub = parser.add_subparsers(dest="action", required=True)
    start = sub.add_parser("start")
    start.add_argument("--deadline", type=float, default=DEFAULT_DEADLINE)
    start.add_argument("command", nargs=argparse.REMAINDER)
    wait = sub.add_parser("wait")
    wait.add_argument("id")
    wait.add_argument("--for", dest="for_", type=float, default=DEFAULT_FOR)
    cancel = sub.add_parser("cancel")
    cancel.add_argument("id")
    run = sub.add_parser("_run")
    run.add_argument("id")
    args = parser.parse_args(argv)
    if args.action == "start" and args.command[:1] == ["--"]:
        args.command = args.command[1:]
    return {"start": cmd_start, "wait": cmd_wait, "cancel": cmd_cancel, "_run": cmd_run}[args.action](args)


if __name__ == "__main__":
    sys.exit(main())
