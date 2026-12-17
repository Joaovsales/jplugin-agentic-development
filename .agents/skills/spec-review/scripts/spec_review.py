"""spec_review.py — the bookkeeping of one `/spec-review` run (specs/spec-review.md).

    python3 spec_review.py begin    <spec>
    python3 spec_review.py findings <spec> --outcome <json>
    python3 spec_review.py record   <spec> --outcome <json>
    python3 spec_review.py waive    <spec> --words "<the owner's words>"

* **begin** numbers the run, mints its review nonce and builder canary, and
  stores all three under the git common directory of the working directory,
  keyed by branch and spec path. It writes nothing in the worktree.
* **findings** reads only: it checks the one reviewer pass of an outcome (the
  dispatch evidence and the output contract, through
  `quality-gate/scripts/review_evidence.py` with the four spec lenses) and
  prints one line per finding.
* **record** checks the same, then every answer against § Decisions, and only
  then writes `<feature>.review.md` beside the spec and the spec's `> Review:`
  line, both stamped `spec <hash>`: the review hash of the spec as it reads it
  (`plan_model.review_sha256`). Any refusal writes nothing.
* **waive** turns a review that did not run into the owner's waiver, only when
  its `RV<run>` row is settled on B and the owner's words are given: it
  rewrites the line as `waived — <words> · not run — …` and appends the same
  to the record's `> Run:` line (specs/spec-review-trigger.md D18). No
  unattended route calls it.

The script reads § Decisions through the visual-plan parser, as `slice.py`
does, and never writes it: the skill writes the `RV` rows, and `record` refuses
while a blocking finding has no `open` row.

Exit codes: 0 done, 2 refused (the message names what does not hold).
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
from typing import Dict, List, Optional, Tuple

sys.dont_write_bytecode = True  # importing the parsers must leave no __pycache__ in their skills

_SKILLS = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
for _scripts in (os.path.join(_SKILLS, "quality-gate", "scripts"), os.path.join(_SKILLS, "visual-plan", "scripts")):
    if _scripts not in sys.path:
        sys.path.insert(0, _scripts)

from plan_md import SpecError, parse_document, plain  # noqa: E402  (path set up above)
import plan_model  # noqa: E402
from plan_model import REVIEW_LINE, find, read_plan, review_sha256, review_status  # noqa: E402
from review_evidence import EvidenceError, mint_nonce, review_findings, verify_review  # noqa: E402

LENSES = ("comprehension", "zoom-out", "readiness", "design")
ANSWERS = ("applied", "declined", "open")
PARAPHRASES = ("What this proposes", "How the existing system works, per this spec")
RV_ID = re.compile(r"^RV(\d+)(?:-(\d+))?$")
RUN_LINE = re.compile(r"^>\s*Run:\s*(\d+)\b", re.MULTILINE)
CHOOSES_B = re.compile(r"^B\b")


class Refused(Exception):
    """A refusal: the message names what does not hold; nothing was written."""


# ------------------------------------------------------------------ paths ---

def record_path(spec: str) -> str:
    """`specs/<feature>.review.md` for `specs/<feature>.md`."""
    root, _ = os.path.splitext(os.path.abspath(spec))
    return root + ".review.md"


def _git(*args: str) -> str:
    result = subprocess.run(["git", *args], capture_output=True, text=True)
    if result.returncode != 0:
        raise Refused("spec-review refused: the working directory is not inside a git repository "
                      "(the run is stored under its git common directory)")
    return result.stdout.strip()


def _state_path(spec: str) -> str:
    common = _git("rev-parse", "--path-format=absolute", "--git-common-dir")
    branch = re.sub(r"[^A-Za-z0-9_.-]", "-", _git("rev-parse", "--abbrev-ref", "HEAD"))
    key = hashlib.sha256(os.path.normcase(os.path.abspath(spec)).encode("utf-8")).hexdigest()[:16]
    return os.path.join(common, "spec-reviews", f"{branch}-{key}.json")


def _spec_label(spec: str) -> str:
    """The spec as the record names it: repository-relative when it sits in the
    working directory's repository, else its file name."""
    absolute = os.path.abspath(spec)
    try:
        top = os.path.abspath(_git("rev-parse", "--show-toplevel"))
        relative = os.path.relpath(absolute, top)
    except (Refused, ValueError):
        return os.path.basename(absolute)
    return os.path.basename(absolute) if relative.startswith("..") else relative.replace(os.sep, "/")


# ------------------------------------------------------------------- spec ---

def _read(path: str) -> str:
    with open(path, encoding="utf-8", newline="") as handle:
        return handle.read()


def _require_spec(spec: str) -> None:
    if not os.path.isfile(spec):
        raise Refused(f"spec-review refused: {spec} not found")
    section = find(parse_document(_read(spec).replace("\r\n", "\n")), "decisions")
    tables = [block for block in section.blocks if block.kind == "table"] if section else []
    header = {plain(cell).lower() for cell in tables[0].rows[0]} if tables else set()
    if not ({"status", "source"} & header):
        raise Refused(f"spec-review refused: {spec} has no § Decisions table")


def _decisions(spec: str) -> Dict[str, str]:
    """{decision id: status} through the visual-plan parser, as `slice.py` reads it."""
    try:
        plan = read_plan(spec)
    except SpecError as error:
        raise Refused(f"spec-review refused: {spec}:{error.line}: {error.reason}")
    return {decision.id: decision.status for decision in plan.decisions}


def _next_run(spec: str) -> int:
    runs = [0]
    if os.path.isfile(record_path(spec)):
        runs += [int(n) for n in RUN_LINE.findall(_read(record_path(spec)))]
    runs += [int(m.group(1)) for m in map(RV_ID.match, _decisions(spec)) if m]
    return max(runs) + 1


# ------------------------------------------------------------------ state ---

def _load_state(spec: str) -> Dict:
    path = _state_path(spec)
    if not os.path.isfile(path):
        raise Refused(f"spec-review refused: no run begun for {spec} on this branch — run `spec_review.py begin` first")
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def write_atomic(path: str, text: str) -> None:
    """Replace `path` with `text` through a temp file and a rename, so an interrupted write
    leaves the old file intact. `slice.py review-trigger` writes its skip line through it."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path))
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="") as handle:
            handle.write(text)
        os.replace(tmp, path)
    except BaseException:
        if os.path.exists(tmp):
            os.unlink(tmp)
        raise


# ---------------------------------------------------------------- outcome ---

def _load_outcome(path: str) -> Dict:
    try:
        with open(path, encoding="utf-8") as handle:
            outcome = json.load(handle)
    except (OSError, ValueError) as error:
        raise Refused(f"spec-review refused: outcome {path}: {error}")
    if not isinstance(outcome, dict) or ("review" in outcome) == ("not_run" in outcome):
        raise Refused("spec-review refused: outcome: exactly one of 'review' or 'not_run'")
    return outcome


def _verified_review(review: object, state: Dict) -> Tuple[List[Dict], str, Dict]:
    """(findings, the reviewer's output, the pass) of one dispatched pass, or Refused."""
    if not isinstance(review, dict) or review.get("dispatch") != "dispatched":
        raise Refused("spec-review refused: review.dispatch: must be 'dispatched' — there is no inline spec review")
    passes = review.get("passes")
    if not isinstance(passes, list) or len(passes) != 1:
        raise Refused("spec-review refused: review.passes: exactly one pass — a spec review has no second pass")
    if review.get("disputes") or review.get("tiebreak"):
        raise Refused("spec-review refused: review: a spec review has no tie-break")
    nonce = {"review_nonce": state["review_nonce"], "builder_canary": state["builder_canary"]}
    try:
        verify_review(review, nonce, [], lenses=LENSES)
        output = _read(passes[0]["output"])
        _require_paraphrases(output)
        findings = review_findings(output, LENSES)
    except EvidenceError as error:
        raise Refused(f"spec-review refused: {error}")
    return findings, output, passes[0]


def _require_paraphrases(output: str) -> None:
    lines = output.splitlines()
    first_lens = next((i for i, line in enumerate(lines)
                       if re.match(rf"^\W*({'|'.join(map(re.escape, LENSES))})\W*:", line, re.IGNORECASE)), len(lines))
    for label in PARAPHRASES:
        pattern = re.compile(rf"^\W*{re.escape(label)}\W*:\s*\S", re.IGNORECASE)
        if not any(pattern.match(line) for line in lines[:first_lens]):
            raise EvidenceError(f"output: no '{label}:' paraphrase line before the lens lines")


# ---------------------------------------------------------------- answers ---

def _check_answers(answers: object, findings: List[Dict], run: int, decisions: Dict[str, str]) -> Dict[int, Dict]:
    if not isinstance(answers, list):
        raise Refused("spec-review refused: answers: must be a list, one answer per finding")
    by_number = {finding["number"]: finding for finding in findings}
    given: Dict[int, Dict] = {}
    for index, answer in enumerate(answers):
        where = f"answers[{index}]"
        if not isinstance(answer, dict) or not isinstance(answer.get("finding"), int):
            raise Refused(f"spec-review refused: {where}.finding: a finding number")
        number = answer["finding"]
        if number not in by_number:
            raise Refused(f"spec-review refused: {where}: finding {number} is no reported finding")
        if number in given:
            raise Refused(f"spec-review refused: {where}: finding {number} is answered twice")
        if answer.get("answer") not in ANSWERS:
            raise Refused(f"spec-review refused: {where}.answer: one of {', '.join(ANSWERS)}")
        if answer["answer"] == "declined":
            if by_number[number]["severity"] == "MUST-FIX":
                raise Refused(f"spec-review refused: finding {number} is a MUST-FIX — it is applied or open, never declined")
            basis = answer.get("basis")
            if not isinstance(basis, str) or not basis.strip():
                raise Refused(f"spec-review refused: finding {number} is declined with no reason — 'basis' is required")
        if answer["answer"] == "open":
            row = f"RV{run}-{number}"
            if decisions.get(row) != "open":
                raise Refused(f"spec-review refused: finding {number} is open, but § Decisions holds no open row {row}")
        given[number] = answer
    missing = [str(n) for n in by_number if n not in given]
    if missing:
        raise Refused(f"spec-review refused: finding {', '.join(missing)} has no answer")
    return given


def _check_this_run_rows(run: int, decisions: Dict[str, str], given: Optional[Dict[int, Dict]]) -> None:
    """Refuse an open row of this run the outcome does not explain. `given` is None for a
    review that did not run: only its `RV<run>` row is explained, and no finding row is."""
    def explained(finding: Optional[str]) -> bool:
        if finding is None:
            return given is None
        return given is not None and given.get(int(finding), {}).get("answer") == "open"
    unexplained = [rid for rid, status in decisions.items()
                   if status == "open" and (m := RV_ID.match(rid)) and int(m.group(1)) == run
                   and not explained(m.group(2))]
    if unexplained:
        raise Refused(f"spec-review refused: § Decisions holds open rows no open answer of run {run} explains: "
                      f"{', '.join(unexplained)} — remove them or answer their findings open")


def _check_no_stale_rows(run: int, decisions: Dict[str, str]) -> None:
    stale = [rid for rid, status in decisions.items()
             if status == "open" and (m := RV_ID.match(rid)) and int(m.group(1)) < run]
    if stale:
        raise Refused(f"spec-review refused: § Decisions still holds open rows of an earlier run: {', '.join(stale)} "
                      "— remove them before recording this run")


# ----------------------------------------------------------------- record ---

def _cell(text: str) -> str:
    return " ".join(text.split()).replace("|", "\\|")


def _plural(count: int, word: str) -> str:
    return f"{count} {word}" + ("" if count == 1 else "s")


def _record_text(spec: str, run: int, header: str, findings: Optional[List[Dict]], given: Dict[int, Dict], output: str) -> str:
    lines = [f"# Review record: {_spec_label(spec)}", f"> Run: {run} · {header}"]
    if findings is None:
        return "\n".join(lines) + "\n"
    lines += ["", "## Answers", "",
              "| Finding | Lens | Severity | Confidence | Class | Owner | Answer | Basis |",
              "|---------|------|----------|------------|-------|-------|--------|-------|"]
    for finding in findings:
        answer = given[finding["number"]]
        basis = {"applied": "—", "open": f"RV{run}-{finding['number']}"}.get(answer["answer"]) or _cell(answer["basis"])
        lines.append(f"| {finding['number']} | {finding['lens']} | {finding['severity']} | {finding['confidence']} | "
                     f"{finding['autofix_class']} | {finding['owner']} | {answer['answer']} | {basis} |")
    longest = max([len(m) for m in re.findall(r"~{3,}", output)] or [2])
    fence = "~" * max(3, longest + 1)
    body = output.replace("\r\n", "\n").rstrip("\n")
    lines += ["", "## Report", "", fence, body, fence]
    return "\n".join(lines) + "\n"


def review_line(text: str) -> Optional[str]:
    """The `> Review:` line of the blockquote under the spec's title, or None —
    read through `plan_model`, the one reader of the line's grammar (D19)."""
    return plan_model.review_line(text)


def with_review_line(text: str, line: str) -> str:
    """The spec with `line` as the last line of the blockquote under its title,
    replacing any earlier `> Review:` line there.

    The one writer of that line: `record` writes the run line through it, and
    `slice.py review-trigger` its skip line (specs/spec-review-trigger.md D11).
    Raises Refused when the spec has no `# ` title.
    """
    newline = "\r\n" if "\r\n" in text else "\n"
    lines = text.replace("\r\n", "\n").split("\n")
    quote = plan_model.title_quote(lines)
    if quote is None:
        raise Refused("spec-review refused: the spec has no '# ' title line to put the Review line under")
    title, first, end = quote
    if end > first:
        quote = [q for q in lines[first:end] if not REVIEW_LINE.match(q)] + [line]
        lines[first:end] = quote
    else:
        lines[title + 1:title + 1] = ["", line]
    return newline.join(lines)


def cmd_begin(args: argparse.Namespace) -> None:
    _require_spec(args.spec)
    run = _next_run(args.spec)
    pair = mint_nonce()
    state = {"run": run, "spec": os.path.abspath(args.spec), **pair}
    write_atomic(_state_path(args.spec), json.dumps(state, indent=2, sort_keys=True) + "\n")
    print(f"run: {run}")
    print(f"review-nonce: {pair['review_nonce']}")
    print(f"builder-canary: {pair['builder_canary']}")


def cmd_findings(args: argparse.Namespace) -> None:
    _require_spec(args.spec)
    state = _load_state(args.spec)
    outcome = _load_outcome(args.outcome)
    if "not_run" in outcome:
        raise Refused("spec-review refused: the outcome is not_run — there is no review to check")
    findings, _, _ = _verified_review(outcome["review"], state)
    for f in findings:
        print(f"{f['number']} {f['severity']} {f['confidence']} {f['autofix_class']} {f['owner']} {f['lens']}")


def cmd_record(args: argparse.Namespace) -> None:
    _require_spec(args.spec)
    state = _load_state(args.spec)
    run = state["run"]
    outcome = _load_outcome(args.outcome)
    decisions = _decisions(args.spec)
    record_name = os.path.basename(record_path(args.spec))
    # The review vouches for the text it settled: the spec as record reads it,
    # after the author's answers (specs/spec-review-trigger.md D16).
    stamp = f"spec {review_sha256(_read(args.spec))}"

    if "not_run" in outcome:
        reason = outcome["not_run"]
        if not isinstance(reason, str) or not reason.strip():
            raise Refused("spec-review refused: not_run: the reason the review did not run is required")
        reason = " ".join(reason.split())
        if decisions.get(f"RV{run}") != "open":
            raise Refused(f"spec-review refused: the review did not run, but § Decisions holds no open row RV{run}")
        _check_this_run_rows(run, decisions, None)
        _check_no_stale_rows(run, decisions)
        summary = f"run {run} · not run — {reason}"
        record = _record_text(args.spec, run, f"not run — {reason} · {stamp}", None, {}, "")
        open_ids = [f"RV{run}"]
    else:
        findings, output, entry = _verified_review(outcome["review"], state)
        given = _check_answers(outcome.get("answers"), findings, run, decisions)
        _check_this_run_rows(run, decisions, given)
        _check_no_stale_rows(run, decisions)
        counts = {name: sum(1 for a in given.values() if a["answer"] == name) for name in ANSWERS}
        summary = (f"run {run} · {_plural(len(findings), 'finding')} — {counts['applied']} applied, "
                   f"{counts['declined']} declined, {counts['open']} open")
        header = f"{entry['agent'].strip()} · dispatch {entry['dispatch_id'].strip()} · {stamp}"
        record = _record_text(args.spec, run, header, findings, given, output)
        open_ids = [f"RV{run}-{f['number']}" for f in findings if given[f["number"]]["answer"] == "open"]

    spec_text = with_review_line(_read(args.spec), f"> Review: {summary} · {stamp} · {record_name}")
    write_atomic(record_path(args.spec), record)
    write_atomic(os.path.abspath(args.spec), spec_text)
    print(f"✓ Review record written: {record_path(args.spec)}")
    print(f"Review: {summary}")
    if open_ids:
        print(f"open: {', '.join(open_ids)}")


def _require_waivable_row(spec: str, run: int) -> None:
    """Refuse unless `RV<run>` is settled and its chosen cell picks B (D18)."""
    try:
        decisions = {d.id: d for d in read_plan(spec).decisions}
    except SpecError as error:
        raise Refused(f"spec-review refused: {spec}:{error.line}: {error.reason}")
    row = decisions.get(f"RV{run}")
    if row is None:
        raise Refused(f"spec-review refused: § Decisions holds no row RV{run} for run {run}")
    if row.status != "settled":
        raise Refused(f"spec-review refused: RV{run} is open — settle it on B (build without a review) first")
    if not CHOOSES_B.match(plain(row.chosen).strip()):
        raise Refused(f"spec-review refused: RV{run} is settled but does not choose B — "
                      f"replace its {row.chosen_label or 'Decision'} cell with B")


def cmd_waive(args: argparse.Namespace) -> None:
    _require_spec(args.spec)
    words = " ".join((args.words or "").split())
    if not words:
        raise Refused("spec-review refused: --words: the owner's words are required — a waiver is typed by the owner")
    if "·" in words:
        raise Refused("spec-review refused: --words: '·' separates the Review line's fields — leave it out")
    text = _read(args.spec)
    status = review_status(text)
    if status.kind != "not_run":
        raise Refused(f"spec-review refused: the spec's Review line is not a review that did not run "
                      f"({status.label}) — only a `not run` review is waived")
    _require_waivable_row(args.spec, status.run)
    record = record_path(args.spec)
    if not os.path.isfile(record):
        raise Refused(f"spec-review refused: the review record {os.path.basename(record)} is missing")
    run_line = re.compile(rf"^(>\s*Run:\s*{status.run}\b.*?)(\r?)$", re.MULTILINE)
    record_text = _read(record)
    if not run_line.search(record_text):
        raise Refused(f"spec-review refused: {os.path.basename(record)} holds no `> Run: {status.run}` line")
    waiver = f"waived — {words}"
    record_text = run_line.sub(lambda m: f"{m.group(1)} · {waiver}{m.group(2)}", record_text, count=1)
    stamp = status.reviewed_hash or status.current_hash
    line = f"> Review: run {status.run} · {waiver} · not run — {status.reason} · spec {stamp} · {os.path.basename(record)}"
    spec_text = with_review_line(text, line)
    write_atomic(record, record_text)
    write_atomic(os.path.abspath(args.spec), spec_text)
    print(f"Review: run {status.run} · {waiver} · not run — {status.reason}")


def main(argv: Optional[List[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    sub = parser.add_subparsers(dest="command", required=True)
    begin = sub.add_parser("begin")
    begin.add_argument("spec")
    begin.set_defaults(func=cmd_begin)
    for name, func in (("findings", cmd_findings), ("record", cmd_record)):
        command = sub.add_parser(name)
        command.add_argument("spec")
        command.add_argument("--outcome", required=True)
        command.set_defaults(func=func)
    waive = sub.add_parser("waive")
    waive.add_argument("spec")
    waive.add_argument("--words", required=True)
    waive.set_defaults(func=cmd_waive)
    args = parser.parse_args(argv)
    try:
        args.func(args)
    except Refused as refusal:
        print(str(refusal), file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
