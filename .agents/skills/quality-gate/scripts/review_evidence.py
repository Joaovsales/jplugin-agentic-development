"""review_evidence.py — what a `/quality-gate` review must prove before
`receipt.py write` accepts it (specs/single-fresh-reviewer.md).

One call, `verify_review(review, nonce, unresolved, lenses=LENSES)`, checks the
outcome's `review` object and returns the record the receipt stores. It raises
`EvidenceError` naming the first thing that does not hold. `review_findings(text,
lenses)` checks one output's contract and returns each finding's number, four
axes and lens.

Separate dispatch is shown, not asserted. `receipt.py nonce` mints two values
per branch:

* `review_nonce` goes into every reviewer's dispatch prompt.
* `builder_canary` is printed into the builder's own context and never passed on.

A reviewer's own transcript must carry the nonce, which proves it was this gate's
dispatch. It must not carry the canary: a context that does inherited the builder's
conversation, which is what a fork is.

Every review output, dispatched or inline, must also keep the output contract:
one line per lens even when empty, then numbered findings that each name their
lens, with the counts agreeing. The lens set is an argument: the gate's six by
default, or another skill's own set (`/spec-review` reads four).
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import secrets
from typing import Dict, Iterable, List, Optional, Sequence, Set

LENSES = ("structure", "deslop", "security", "design", "tests", "feedback")
DISPATCHES = ("dispatched", "inline")
MAX_PASSES = 2
FORBIDDEN_AGENTS = ("", "fork")

FINDING_LINE = re.compile(r"^\s*(?:[-*]\s*)?\**(?:(\d+)\.)?\**\s*\[(?:MUST-FIX|SHOULD-FIX|NITPICK)\b")
FINDING_AXES = re.compile(
    r"\[(MUST-FIX|SHOULD-FIX|NITPICK)\s*\|\s*confidence:\s*(\d+)\s*\|\s*autofix_class:\s*([\w-]+)\s*\|\s*owner:\s*([\w-]+)\s*\]",
    re.IGNORECASE)
DECISION_LINE = re.compile(r"^\W*(\d+\.\d+)\W*:\s*\**(UPHOLD|REJECT)\b", re.IGNORECASE | re.MULTILINE)
FINDING_ID = re.compile(r"^(\d+)\.(\d+)$")


class EvidenceError(ValueError):
    """A review the receipt refuses; the message names what does not hold."""


def _lens_patterns(lenses: Sequence[str]):
    """(lens-line pattern, lens-tag pattern) for one lens set."""
    alternatives = "|".join(re.escape(lens) for lens in lenses)
    line = re.compile(rf"^\W*({alternatives})\W*:\W*(?:none\b|(\d+)\s+findings?\b)", re.IGNORECASE)
    tag = re.compile(rf"\(lens:\s*({alternatives})\)", re.IGNORECASE)
    return line, tag


def mint_nonce() -> Dict[str, str]:
    return {"review_nonce": secrets.token_hex(16), "builder_canary": secrets.token_hex(16)}


def review_findings(text: str, lenses: Sequence[str]) -> List[Dict]:
    """Each finding of a review output that keeps the contract for `lenses`:
    its number, its four axes and its lens. EvidenceError otherwise."""
    _, findings = _review_contract(text, "output", tuple(lenses))
    found: List[Dict] = []
    for number, lens, head in findings:
        axes = FINDING_AXES.search(head)
        _require(axes is not None, f"output: finding {number} does not carry the four axes "
                 "'[SEVERITY | confidence: N | autofix_class: C | owner: O]'")
        found.append({"number": int(number), "severity": axes.group(1).upper(), "confidence": int(axes.group(2)),
                      "autofix_class": axes.group(3), "owner": axes.group(4), "lens": lens})
    return found


def verify_review(review: object, nonce: Optional[Dict[str, str]], unresolved: List[Dict],
                  lenses: Sequence[str] = LENSES) -> Dict:
    """The receipt's `review` record, or EvidenceError."""
    lenses = tuple(lenses)
    _require(isinstance(review, dict), "review: must be an object")
    dispatch = review.get("dispatch")
    _require(dispatch in DISPATCHES, f"review.dispatch: must be one of {DISPATCHES}")
    record: Dict = {"dispatch": dispatch}
    if dispatch == "inline":
        reason = review.get("reason")
        _require(isinstance(reason, str) and bool(reason.strip()), "review.reason: required when the review ran inline")
        record["reason"] = reason.strip()
    else:
        _require(bool(nonce), "review: no review nonce minted for this branch — run `receipt.py nonce` before dispatch")

    passes = review.get("passes")
    _require(isinstance(passes, list) and 1 <= len(passes) <= MAX_PASSES,
             f"review.passes: one pass, or two for the depth knob (at most {MAX_PASSES})")
    findings_by_pass: List[Set[str]] = []
    record["passes"] = []
    for index, entry in enumerate(passes, start=1):
        evidence, text = _verify_dispatch(entry, f"review.passes[{index - 1}]", dispatch, nonce, lenses)
        counts, findings = _review_contract(text, f"review.passes[{index - 1}].output", lenses)
        findings_by_pass.append({f"{index}.{number}" for number, _, _ in findings})
        record["passes"].append({**evidence, "lenses": counts})

    record["disputes"] = _verify_disputes(review, dispatch, nonce, set().union(*findings_by_pass), record, lenses)
    rejected = {d["finding"] for d in record["disputes"] if d["decision"] == "REJECT"}
    for finding in unresolved:
        _require(finding.get("id") not in rejected,
                 f"unresolved: {finding.get('id')} was rejected by the tie-break, so it cannot stay unresolved")
    return record


def _verify_disputes(review: Dict, dispatch: str, nonce: Optional[Dict[str, str]],
                     known: Set[str], record: Dict, lenses: Sequence[str]) -> List[Dict]:
    disputes = review.get("disputes", [])
    _require(isinstance(disputes, list), "review.disputes: must be a list")
    if not disputes:
        return []
    for index, dispute in enumerate(disputes):
        _require(isinstance(dispute, dict) and isinstance(dispute.get("finding"), str)
                 and FINDING_ID.match(dispute["finding"]),
                 f"review.disputes[{index}].finding: a '<pass>.<number>' id")
        _require(dispute["finding"] in known, f"review.disputes[{index}].finding: {dispute['finding']} is no reported finding")
        _require(isinstance(dispute.get("reason"), str) and bool(dispute["reason"].strip()),
                 f"review.disputes[{index}].reason: the builder's written reason is required")
    _require(isinstance(review.get("tiebreak"), dict), "review.tiebreak: a disputed finding needs the tie-break's decision")
    evidence, text = _verify_dispatch(review["tiebreak"], "review.tiebreak", dispatch, nonce, lenses)
    record["tiebreak"] = evidence
    decisions = {m.group(1): m.group(2).upper() for m in DECISION_LINE.finditer(text)}
    decided = []
    for dispute in disputes:
        decision = decisions.get(dispute["finding"])
        _require(decision is not None, f"review.tiebreak: no UPHOLD or REJECT line for disputed finding {dispute['finding']}")
        decided.append({"finding": dispute["finding"], "reason": dispute["reason"].strip(), "decision": decision})
    return decided


def _verify_dispatch(entry: object, where: str, dispatch: str, nonce: Optional[Dict[str, str]],
                     lenses: Sequence[str]):
    """(evidence record, output text) for one reviewer or tie-break dispatch."""
    _require(isinstance(entry, dict), f"{where}: must be an object")
    agent = entry.get("agent")
    _require(isinstance(agent, str) and agent.strip().lower() not in FORBIDDEN_AGENTS,
             f"{where}.agent: the dispatched agent type — a fork is never a reviewer")
    output_path = entry.get("output")
    _require(isinstance(output_path, str) and os.path.isfile(output_path), f"{where}.output: no such file")
    output = _read(output_path)
    evidence = {"agent": agent, "output_sha256": _sha256(output)}
    if dispatch == "inline":
        return evidence, output

    dispatch_id = entry.get("dispatch_id")
    _require(isinstance(dispatch_id, str) and bool(dispatch_id.strip()), f"{where}.dispatch_id: the id the harness returned is required")
    transcript_path = entry.get("transcript")
    _require(isinstance(transcript_path, str) and os.path.isfile(transcript_path), f"{where}.transcript: no such file")
    raw = _read(transcript_path)
    transcript = _transcript_text(raw)
    _require(nonce["review_nonce"] in transcript,
             f"{where}.transcript: carries no review nonce of this gate — not this gate's dispatch")
    _require(nonce["builder_canary"] not in transcript,
             f"{where}.transcript: carries the builder canary — the reviewer inherited the builder's context")
    _require(re.search(rf"^\W*review-nonce:\s*{nonce['review_nonce']}\b", output, re.MULTILINE) is not None,
             f"{where}.output: no 'review-nonce: <nonce>' line")
    lens_line, _ = _lens_patterns(tuple(lenses))
    for line in output.splitlines():
        if lens_line.match(line):
            _require(line.strip() in transcript, f"{where}.output: lens line '{line.strip()}' is not in the transcript")
    return {**evidence, "dispatch_id": dispatch_id.strip(), "transcript_sha256": _sha256(raw)}, output


def _review_contract(text: str, where: str, lenses: Sequence[str]):
    """({lens: count}, [(number, lens, first line)]) of a review output that keeps the contract."""
    lens_line, lens_tag = _lens_patterns(tuple(lenses))
    lines = text.splitlines()
    first_finding = next((i for i, line in enumerate(lines) if FINDING_LINE.match(line)), len(lines))
    stated: Dict[str, int] = {}
    for line in lines[:first_finding]:
        match = lens_line.match(line)
        if match:
            lens = match.group(1).lower()
            _require(lens not in stated, f"{where}: lens line repeated: {lens}")
            stated[lens] = int(match.group(2) or 0)
    for lens in lenses:
        _require(lens in stated, f"{where}: missing lens line: {lens} (one line per lens, even when empty)")

    tagged = {lens: 0 for lens in lenses}
    findings: List[tuple] = []
    for block in _finding_blocks(lines[first_finding:]):
        number = FINDING_LINE.match(block[0]).group(1)
        _require(number is not None, f"{where}: finding not numbered: {block[0].strip()[:80]}")
        _require(number not in {n for n, _, _ in findings}, f"{where}: finding number repeated: {number}")
        tag = lens_tag.search("\n".join(block))
        _require(tag is not None, f"{where}: finding {number} names no lens — end it with (lens: <name>)")
        lens = tag.group(1).lower()
        tagged[lens] += 1
        findings.append((number, lens, block[0]))
    for lens in lenses:
        _require(stated[lens] == tagged[lens],
                 f"{where}: {lens}: the lens line says {stated[lens]}, but {tagged[lens]} findings name it")
    return stated, findings


def _finding_blocks(lines: Iterable[str]) -> List[List[str]]:
    blocks: List[List[str]] = []
    for line in lines:
        if FINDING_LINE.match(line):
            blocks.append([line])
        elif blocks:
            blocks[-1].append(line)
    return blocks


def _transcript_text(raw: str) -> str:
    """Every string a JSONL transcript holds, one per line; a non-JSON line as it is.
    Harnesses differ in their envelope, never in carrying the message text."""
    parts: List[str] = []
    for line in raw.splitlines():
        try:
            collect_strings(json.loads(line), parts)
        except ValueError:
            parts.append(line)
    return "\n".join(parts)


def collect_strings(value: object, out: List[str]) -> None:
    """Append every string inside a decoded JSON value to `out`, in order."""
    if isinstance(value, str):
        out.append(value)
    elif isinstance(value, dict):
        for item in value.values():
            collect_strings(item, out)
    elif isinstance(value, list):
        for item in value:
            collect_strings(item, out)


def _read(path: str) -> str:
    with open(path, "r", encoding="utf-8", errors="replace") as handle:
        return handle.read()


def _sha256(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def _require(condition: bool, message: str) -> None:
    if not condition:
        raise EvidenceError(message)
