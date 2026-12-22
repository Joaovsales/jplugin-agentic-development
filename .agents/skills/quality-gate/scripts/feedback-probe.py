#!/usr/bin/env python3
"""feedback-probe.py — run a command on one path and judge what it returns to
the agent that called it (specs/feedback-lens.md).

    feedback-probe.py success        --changes FILE                      -- <command>
    feedback-probe.py truncation     --full FILE                         -- <command>
    feedback-probe.py timeout        --port N                            -- <command>
    feedback-probe.py wrong-argument --argument NAME [--accepts V ...]   -- <command>

A return is uninformative, and the probe FIRES, when:

* success:        FILE changed and the return leaves out a line the change added
                  (or removed, when it only removed).
* truncation:     the return is shorter than FILE, the full output, and lacks its
                  end: the fewest last lines that occur only once.
* timeout:        the command exited non-zero, and a server that answered on port N
                  while it ran no longer answers after it.
* wrong-argument: the command refused the call and the return leaves out the
                  argument's name or a value it accepts.

Exit 0 QUIET, 1 FIRES, 2 NOT JUDGED: the command never reached the path, so
neither verdict holds. The command runs for real, in the current directory and
with this process's stdin: call it in a scratch copy.
"""

from __future__ import annotations

import argparse
import difflib
import json
import re
import shlex
import socket
import subprocess
import sys
import tempfile
import time
from typing import Callable, List, NamedTuple, Optional, Tuple

from review_evidence import collect_strings

QUIET, FIRES, NOT_JUDGED = 0, 1, 2
VERDICTS = {QUIET: "QUIET", FIRES: "FIRES", NOT_JUDGED: "NOT JUDGED"}
DEFAULT_LIMIT_SECONDS = 120
POLL_SECONDS = 0.1
RETURN_LINES_SHOWN = 10
MISSING_LINES_SHOWN = 5
END_LINES_TRIED = 10
CONNECT_SECONDS = 0.3


class NotJudged(Exception):
    """The command never reached the path; the message says why."""


class Returned(NamedTuple):
    status: int
    text: str

    def lines(self) -> List[str]:
        """The non-blank lines the agent reads, then those inside a JSON reply, as a
        hook gives: there a newline is an escape. The reply is the whole text, or one
        line of it when the command also logs."""
        texts = [self.text]
        for candidate in (self.text, *self.text.splitlines()):
            try:
                collect_strings(json.loads(candidate), texts)
            except ValueError:
                pass  # not JSON: the raw text, already in texts, is what the agent reads
        return [line for text in texts for line in text.splitlines() if line.strip()]


Judgement = Tuple[int, str, Returned]


def run_command(command: List[str], limit: float, while_running: Callable[[], None] = lambda: None) -> Returned:
    """The command's exit status and combined output. Output goes to a file, not a
    pipe: a server the command leaves running holds a pipe open and would hang us."""
    with tempfile.TemporaryFile() as sink:
        try:
            process = subprocess.Popen(command, stdout=sink, stderr=subprocess.STDOUT)
        except OSError as error:
            raise NotJudged(f"the command did not start: {error}") from error
        deadline = time.monotonic() + limit
        while process.poll() is None:
            if time.monotonic() > deadline:
                process.kill()
                process.wait()
                raise NotJudged(f"the command was still running after {limit:g} s; raise --limit")
            while_running()
            time.sleep(POLL_SECONDS)
        sink.seek(0)
        return Returned(process.returncode, sink.read().decode("utf-8", errors="replace"))


def read_lines(path: str) -> List[str]:
    """The file's lines; none when it does not exist, as before a command creates it."""
    try:
        with open(path, encoding="utf-8", errors="replace") as handle:
            return handle.read().splitlines()
    except FileNotFoundError:
        return []


def is_line(returned: str, line: str) -> bool:
    """Whether a returned line is `line`, after any prefix a diff or a line number adds."""
    return re.search(rf"(?<!\w){re.escape(line.strip())}\s*$", returned) is not None


def count_runs(returned: List[str], wanted: List[str]) -> int:
    """How many times the wanted lines occur in a row."""
    return sum(all(map(is_line, returned[start:], wanted))
               for start in range(len(returned) - len(wanted) + 1))


def distinct_end(lines: List[str]) -> List[str]:
    """The fewest final lines that occur only once. A last line such as `}` can also
    occur near the start, where finding it proves nothing about the end."""
    for size in range(1, min(END_LINES_TRIED, len(lines)) + 1):
        if count_runs(lines, lines[-size:]) == 1:
            return lines[-size:]
    raise NotJudged(f"the last {END_LINES_TRIED} lines of the full output repeat; use an output with a distinct end")


def names_word(text: str, word: str) -> bool:
    return re.search(rf"(?<!\w){re.escape(word.lstrip('-'))}(?!\w)", text) is not None


def changed_lines(before: List[str], after: List[str]) -> List[str]:
    """The non-blank lines a change added, or those it removed when it added none."""
    delta = list(difflib.ndiff(before, after))
    for mark in ("+ ", "- "):
        lines = [entry[2:] for entry in delta if entry.startswith(mark) and entry[2:].strip()]
        if lines:
            return lines
    return []


def judge_success(args: argparse.Namespace) -> Judgement:
    before = read_lines(args.changes)
    returned = run_command(args.command, args.limit)
    if returned.status != 0:
        raise NotJudged(f"the command exited {returned.status}, so this is not its success path")
    changed = changed_lines(before, read_lines(args.changes))
    if not changed:
        raise NotJudged(f"the command changed no line of {args.changes}")
    shown_lines = returned.lines()
    missing = [line.strip() for line in changed if not count_runs(shown_lines, [line])]
    if missing:
        shown = "; ".join(missing[:MISSING_LINES_SHOWN])
        return FIRES, f"{args.changes} changed, and the return leaves out {len(missing)} of {len(changed)} changed lines: {shown}", returned
    return QUIET, f"the return shows every changed line of {args.changes} ({len(changed)})", returned


def judge_truncation(args: argparse.Namespace) -> Judgement:
    full = [line for line in read_lines(args.full) if line.strip()]
    if not full:
        raise NotJudged(f"{args.full} is missing or empty; save the full output there first")
    returned = run_command(args.command, args.limit)
    shown_lines = returned.lines()
    if count_runs(shown_lines, full):
        raise NotJudged(f"the return holds all of {args.full}, so nothing was cut; use a longer output")
    end = distinct_end(full)
    quoted = " | ".join(line.strip() for line in end)
    if count_runs(shown_lines, end):
        return QUIET, f"output was cut and its end was kept: {quoted}", returned
    return FIRES, f"output was cut and its end was lost; {args.full} ends with: {quoted}", returned


def answers(port: int) -> bool:
    try:
        with socket.create_connection(("localhost", port), timeout=CONNECT_SECONDS):
            return True
    except OSError:
        return False


def judge_timeout(args: argparse.Namespace) -> Judgement:
    seen_up = answers(args.port)

    def watch() -> None:
        nonlocal seen_up
        seen_up = seen_up or answers(args.port)

    returned = run_command(args.command, args.limit, watch)
    if returned.status == 0:
        raise NotJudged("the command exited 0, so it did not time out")
    if not seen_up:
        raise NotJudged(f"nothing answered on port {args.port} before or while the command ran")
    if answers(args.port):
        return QUIET, f"the server on port {args.port} is still up after the command", returned
    return FIRES, f"the server on port {args.port} answered before the timeout and is gone after it", returned


def judge_wrong_argument(args: argparse.Namespace) -> Judgement:
    returned = run_command(args.command, args.limit)
    if returned.status == 0:
        raise NotJudged("the command exited 0, so it refused nothing; accepting a wrong value is a correctness defect")
    shown_text = "\n".join(returned.lines())
    missing = [word for word in (args.argument, *args.accepts) if not names_word(shown_text, word)]
    if missing:
        return FIRES, f"the refusal leaves out: {', '.join(missing)}", returned
    return QUIET, "the refusal names the argument and what it accepts", returned


def parse(argv: List[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        prog="feedback-probe.py", description="Judge what a command returns to the agent, on one path.",
        epilog="Exit 0 QUIET, 1 FIRES, 2 NOT JUDGED.")
    shared = argparse.ArgumentParser(add_help=False)
    shared.add_argument("--limit", type=float, default=DEFAULT_LIMIT_SECONDS, metavar="SECONDS",
                        help="seconds the probe waits for the command (default %(default)s)")
    paths = parser.add_subparsers(dest="path", required=True, metavar="path")

    def add(name: str, judge: Callable, options: str, summary: str) -> argparse.ArgumentParser:
        path = paths.add_parser(name, parents=[shared], help=summary,
                                usage=f"%(prog)s {options} [--limit SECONDS] -- <command>")
        path.set_defaults(judge=judge)
        return path

    add("success", judge_success, "--changes FILE", "is the change in the return?").add_argument(
        "--changes", required=True, metavar="FILE", help="the file the command changes")
    add("truncation", judge_truncation, "--full FILE", "is the end of a cut output kept?").add_argument(
        "--full", required=True, metavar="FILE", help="the full output, saved before the cut")
    add("timeout", judge_timeout, "--port N", "does a server outlive the timeout?").add_argument(
        "--port", required=True, type=int, metavar="N", help="the local port the agent's server listens on")
    wrong = add("wrong-argument", judge_wrong_argument, "--argument NAME [--accepts V ...]", "does the refusal name the argument?")
    wrong.add_argument("--argument", required=True, metavar="NAME", help="the argument the call gets wrong")
    wrong.add_argument("--accepts", nargs="+", default=[], metavar="V", help="each value or type it accepts")

    split = argv.index("--") if "--" in argv else len(argv)
    args = parser.parse_args(argv[:split])
    args.command = argv[split + 1:]
    if not args.command:
        parser.error("no command to run: end the call with -- <command>")
    return args


def report(code: int, path: str, reason: str, command: List[str], returned: Optional[Returned]) -> int:
    print(f"{VERDICTS[code]} {path}: {reason}")
    print(f"  command: {shlex.join(command)}")
    if returned is not None:
        lines = returned.text.splitlines()
        print(f"  returned: exit {returned.status}, {len(lines)} lines" + (
            f", the last {RETURN_LINES_SHOWN}:" if len(lines) > RETURN_LINES_SHOWN else ":"))
        for line in lines[-RETURN_LINES_SHOWN:]:
            print(f"    {line}")
    return code


def main(argv: List[str]) -> int:
    args = parse(argv)
    try:
        code, reason, returned = args.judge(args)
    except (NotJudged, OSError) as error:
        return report(NOT_JUDGED, args.path, str(error), args.command, None)
    return report(code, args.path, reason, args.command, returned)


if __name__ == "__main__":
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    sys.exit(main(sys.argv[1:]))
