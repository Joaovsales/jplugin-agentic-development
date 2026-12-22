"""The parsed visual plan: every known section read, validated and cross-checked.

`analyse` is the one place a spec's typed content is read. It reads every
known section and diagram, then raises one `SpecError` listing each malformed
one, so an author fixes them all in one pass and the page renderer only ever
sees a plan that parsed completely.
"""

import hashlib
import re
from dataclasses import dataclass, field
from typing import Dict, List, Optional

from plan_diagrams import parse_diagram
from plan_md import Block, Document, Section, SpecError, parse_document, plain
from plan_sections import (
    BuildOrder, Criterion, Decision, Question, Risks,
    parse_build_order, parse_criteria, parse_decisions, parse_questions, parse_risks,
)


@dataclass
class Plan:
    doc: Document
    spec_path: str
    out_path: str
    sha256: str
    summary: List[Block] = field(default_factory=list)
    decisions: List[Decision] = field(default_factory=list)
    criteria: List[Criterion] = field(default_factory=list)
    build: Optional[BuildOrder] = None
    risks: Optional[Risks] = None
    questions: List[Question] = field(default_factory=list)
    diagrams: Dict[int, object] = field(default_factory=dict)  # fence line -> Flow | Sequence
    review: Optional["ReviewStatus"] = None  # the `> Review:` line's status, read from the spec alone (D13)

    @property
    def short_sha(self) -> str:
        return self.sha256[:12]


@dataclass
class Blocker:
    kind: str  # open decision | blocking question | uncovered criterion | unmitigated high-impact risk
    id: str
    title: str


def anchor(item_id: str) -> str:
    """The element id of a card: `D2` -> `d2`, `AC1.1` -> `ac1-1`."""
    return re.sub(r"[^a-z0-9]+", "-", item_id.lower()).strip("-")


def slice_anchor(number) -> str:
    """The element id of slice card `number`."""
    return "slice-%s" % number


def slice_links(numbers) -> str:
    """`1, 2` as links to their slice cards; empty when there are none."""
    return ", ".join('<a href="#%s">slice %s</a>' % (slice_anchor(n), n) for n in numbers)


def coverage(plan: Plan) -> Optional[Dict[str, List[int]]]:
    """AC id -> the slices whose ACs column names it; None when the spec is unsliced."""
    if plan.build is None:
        return None
    out: Dict[str, List[int]] = {c.id: [] for c in plan.criteria}
    for s in plan.build.slices:
        for ac in s.acs:
            for c in plan.criteria:
                if c.id == ac or c.id.split(".")[0] == ac:
                    out[c.id].append(s.number)
    return out


def is_blocking_risk(risk) -> bool:
    return risk.impact == "H" and not plain(risk.mitigation)


def blockers(plan: Plan) -> List[Blocker]:
    """Open decisions, blocking questions, uncovered ACs, unmitigated high-impact risks."""
    out = [Blocker("open decision", d.id, d.title) for d in plan.decisions if d.status == "open"]
    out += [Blocker("blocking question", q.id, q.text) for q in plan.questions if q.blocks]
    covered = coverage(plan)
    if covered is not None:
        out += [Blocker("uncovered criterion", c.id, c.text) for c in plan.criteria if not covered[c.id]]
    risks = plan.risks.items if plan.risks else []
    out += [Blocker("unmitigated high-impact risk", r.id, r.text) for r in risks if is_blocking_risk(r)]
    return out


def not_ready_ids(plan: Plan) -> List[str]:
    """Open decisions, then questions that block a slice: while any exists the
    build prompt is not executable (`/slice readiness` and the page agree)."""
    return [d.id for d in plan.decisions if d.status == "open"] + [q.id for q in plan.questions if q.blocks]


def read_plan(spec_path: str, out_path: str = "") -> Plan:
    """Parse and analyse a spec file; raises one SpecError listing every malformed known section."""
    with open(spec_path, encoding="utf-8") as fh:
        text = fh.read()
    return analyse(parse_document(text), text, spec_path, out_path)


def section_key(title: str) -> str:
    """Normalised section title used to recognise known sections."""
    return re.sub(r"\s+", " ", plain(title).lower()).strip()


def find(doc: Document, *keys: str) -> Optional[Section]:
    for section in doc.sections:
        if section_key(section.title) in keys:
            return section
    return None


def spec_sha256(text: str) -> str:
    """SHA-256 of the spec text as read (line endings normalised to LF), so a CRLF
    checkout and an LF checkout of one spec share a hash."""
    return hashlib.sha256(text.replace("\r\n", "\n").encode("utf-8")).hexdigest()


# ------------------------------------------------------------- review line ---
#
# The one reader of the `> Review:` line's grammar (specs/spec-review-trigger.md
# D19). `spec_review.py` writes the line and `slice.py` gates on it; both read
# it here, as the page does.

REVIEW_LINE = re.compile(r"^>\s*Review:")
_RV_ROW = re.compile(r"^\|\s*[*`]*RV\d+(?:-\d+)?[*`]*\s*\|")
_RUN = re.compile(r"^run (\d+) · (.*)$")
_HASH = re.compile(r"^spec ([0-9a-f]{12})$")
_FENCE = re.compile(r"^\s*(```|~~~)")


@dataclass
class ReviewStatus:
    """What review a spec carries, and whether it is of this version.

    `kind` is none, skipped, not_run, waived or reviewed. `reviewed_hash` is the
    review hash the line records, None when it records none; `stale` is True for
    a run line whose hash is not `current_hash`. `words` are a waiver's words,
    `reason` a skip's or a not-run review's reason, `record` the record file.
    """
    kind: str
    current_hash: str
    run: Optional[int] = None
    reviewed_hash: Optional[str] = None
    stale: bool = False
    words: Optional[str] = None
    reason: Optional[str] = None
    record: Optional[str] = None

    @property
    def label(self) -> str:
        """The status as the page header shows it (§ Outputs)."""
        if self.kind == "none":
            return "not reviewed"
        if self.kind == "skipped":
            return "review skipped"
        if self.kind == "not_run":
            return "run %d did not run" % self.run
        if self.kind == "waived" and self.stale:
            return "run %d waived by the owner for an earlier version (%s → %s)" % (
                self.run, self.reviewed_hash or "version not recorded", self.current_hash)
        if self.kind == "waived":
            return "run %d waived by the owner" % self.run
        if self.stale:
            return "run %d reviewed an earlier version (%s → %s)" % (
                self.run, self.reviewed_hash or "version not recorded", self.current_hash)
        return "reviewed run %d at %s" % (self.run, self.current_hash)


def title_quote(lines: List[str]) -> Optional[tuple]:
    """(title, first, end) of the blockquote under the spec's `# ` title, LF-split:
    lines[first:end] are its `>` lines, empty (first == end) when the title has
    none. None when the spec has no `# ` title."""
    start = 0
    if lines and lines[0].strip() == "---":
        start = next((i + 1 for i in range(1, len(lines)) if lines[i].strip() == "---"), 0)
    title = next((i for i in range(start, len(lines)) if lines[i].startswith("# ")), None)
    if title is None:
        return None
    first = title + 1
    while first < len(lines) and not lines[first].strip():
        first += 1
    end = first
    while end < len(lines) and lines[end].startswith(">"):
        end += 1
    return title, first, end


def review_line(text: str) -> Optional[str]:
    """The `> Review:` line of the blockquote under the spec's title, or None.
    A Review line quoted in the spec's body never stands for one."""
    lines = text.replace("\r\n", "\n").split("\n")
    quote = title_quote(lines)
    if quote is None:
        return None
    _title, first, end = quote
    return next((q for q in lines[first:end] if REVIEW_LINE.match(q)), None)


def review_sha256(text: str) -> str:
    """The review hash: the first 12 characters of `spec_sha256` over the spec
    without the title's `> Review:` line, the whole `## Build Order` section and
    every § Decisions row whose id is `RV<n>` or `RV<n>-<m>` — what the workflow
    itself rewrites after a review (D16) — with runs of blank lines as one."""
    lines = text.replace("\r\n", "\n").split("\n")
    drop = set()
    quote = title_quote(lines)
    if quote is not None:
        _title, first, end = quote
        drop.update(i for i in range(first, end) if REVIEW_LINE.match(lines[i]))
    section, fenced = None, False
    for i, line in enumerate(lines):
        if _FENCE.match(line):
            fenced = not fenced
        elif not fenced and line.startswith("## "):
            section = section_key(line[3:])
        if section == "build order" or (section == "decisions" and not fenced and _RV_ROW.match(line)):
            drop.add(i)
    # Runs of blank lines count as one, so the blank line `with_review_line` adds
    # above a first Review line changes nothing either.
    kept = re.sub(r"\n{3,}", "\n\n", "\n".join(line for i, line in enumerate(lines) if i not in drop))
    return spec_sha256(kept)[:12]


def review_status(text: str) -> ReviewStatus:
    """The review the spec's `> Review:` line records, against its current review hash.

    Forms: `skipped — <reason>`; `run <n> · <k> findings — … [· spec <hash>] · <record>`;
    `run <n> · not run — <reason> [· spec <hash>] · <record>`;
    `run <n> · waived — <words> · not run — <reason> [· spec <hash>] · <record>`.
    A run line with no `spec <hash>` predates the hash: reviewed_hash None, stale.
    A line of no known form reads as no review, so the gate asks for one.
    """
    current = review_sha256(text)
    line = review_line(text)
    body = REVIEW_LINE.sub("", line).strip() if line else ""
    if body.startswith("skipped — "):
        return ReviewStatus("skipped", current, reason=body[len("skipped — "):])
    match = _RUN.match(body)
    if not match:
        return ReviewStatus("none", current)
    parts = match.group(2).split(" · ")
    spec_at = next((i for i, p in enumerate(parts) if _HASH.match(p)), None)
    reviewed = _HASH.match(parts[spec_at]).group(1) if spec_at is not None else None
    record = parts[-1] if len(parts) > 1 and (spec_at is None or spec_at < len(parts) - 1) else None
    summary = parts[:spec_at] if spec_at is not None else (parts[:-1] if record else parts)
    status = ReviewStatus("reviewed", current, run=int(match.group(1)), reviewed_hash=reviewed,
                          stale=reviewed != current, record=record)
    if summary and summary[0].startswith("waived — ") and len(summary) > 1 and summary[1].startswith("not run — "):
        status.kind, status.words = "waived", summary[0][len("waived — "):]
        status.reason = " · ".join(summary[1:])[len("not run — "):]
    elif summary and summary[0].startswith("not run — "):
        status.kind, status.reason = "not_run", " · ".join(summary)[len("not run — "):]
    return status


def analyse(doc: Document, text: str, spec_path: str, out_path: str) -> Plan:
    plan = Plan(doc, spec_path, out_path, spec_sha256(text), review=review_status(text))
    errors: List[SpecError] = []
    _read_typed(plan, errors)
    plan.summary = _summary(doc)
    _read_diagrams(plan, errors)
    if errors:
        raise SpecError.combine(errors)
    return plan


def _collect(errors: List[SpecError], read) -> None:
    """Run one reader; a refusal is kept so the remaining sections are still read."""
    try:
        read()
    except SpecError as err:
        errors.append(err)


def _read_typed(plan: Plan, errors: List[SpecError]) -> None:
    doc = plan.doc
    build = find(doc, "build order")
    refused = len(errors)
    if build and build.blocks:  # empty: not sliced yet
        _collect(errors, lambda: setattr(plan, "build", parse_build_order(build)))
    # a refused Build Order has no slice numbers to check Blocks against
    build_ok = len(errors) == refused
    numbers = {s.number for s in plan.build.slices} if plan.build else None
    readers = (
        ("decisions", lambda s: setattr(plan, "decisions", parse_decisions(s))),
        ("acceptance criteria", lambda s: setattr(plan, "criteria", parse_criteria(s))),
        ("risks", lambda s: setattr(plan, "risks", parse_risks(s))),
        ("open questions", lambda s: setattr(plan, "questions", parse_questions(s, numbers, build_ok))),
    )
    for key, read in readers:
        section = find(doc, key)
        if section:
            _collect(errors, lambda: read(section))


def _summary(doc: Document) -> List[Block]:
    """`## Summary`, else the first paragraph of Problem or Behavior, else the preamble's."""
    section = find(doc, "summary")
    if section:
        return section.blocks
    for key in ("problem", "behavior", "behaviour", "overview"):
        section = find(doc, key)
        para = section and next((b for b in section.blocks if b.kind == "para"), None)
        if para:
            return [para]
    para = next((b for b in doc.preamble if b.kind == "para"), None)
    return [para] if para else []


def _code_blocks(blocks: List[Block]):
    for block in blocks:
        if block.kind == "code":
            yield block


def _read_diagrams(plan: Plan, errors: List[SpecError]) -> None:
    def read(block: Block) -> None:
        diagram = parse_diagram(block.lang, block.text, block.line)
        if diagram is not None:
            plan.diagrams[block.line] = diagram

    for section in [None] + plan.doc.sections:
        blocks = plan.doc.preamble if section is None else section.blocks
        for block in _code_blocks(blocks):
            _collect(errors, lambda: read(block))
