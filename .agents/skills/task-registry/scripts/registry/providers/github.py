"""GitHub provider, driven through the `gh` CLI.

`gh` rather than an SDK: the harness already assumes it (`/wrap-up-session` opens
PRs with it), it carries the user's existing auth, and it adds no dependency to
install. Every call is `gh api` against the REST API, never `gh issue`, `gh
label`, `gh repo` or `gh auth`: those speak GraphQL, which the Claude Code cloud
sandbox's proxy refuses while REST goes through. Every call is argv-style — no
shell string interpolation anywhere.

Two rules this adapter exists to keep:

* **The label vocabulary is the project's, not ours.** `bug`, `enhancement`,
  `design-decision`, `question`, `now`, `next`, `area/*`, `documentation`,
  `tech-debt` are *read* into the normalized model and written back untouched. An
  ordinary sync never creates, renames, or removes a label; a label the mapping
  does not know is preserved verbatim and the task still gets a kind.
* **A number is not an identity.** Matching is by the `task-id` in the body or by
  a recorded reference. Never by title.
"""

from __future__ import annotations

import json
import re
import subprocess
import urllib.parse
from datetime import datetime, timezone
from typing import Callable, Dict, List, Optional, Sequence, Tuple

from ..config import GH_AUTH_PROBE, github_remote
from ..model import (
    BLOCK_STATE_NOTES,
    CODE_SPAN_RE,
    ExternalRef,
    Task,
    TaskModelError,
    metadata_block_state,
    parse_metadata_block,
    section,
    task_from_metadata,
    upsert_metadata_block,
)
from ..lease import LEASE, UNRECORDED, Lease, lease_marker, parse_marker, parse_time
from ..redaction import redactor_for
from .base import (
    Capabilities,
    LinkResult,
    ProviderError,
    ProviderStatus,
    ProviderUnavailable,
    TrackerProvider,
    add_unique_labels,
    has_label,
    preserve_labels,
)

#: An issue's timeline is read this far for its cross-referencing pull
#: requests. Past it the linked-PR state is unknown and `select` refuses: a
#: timeline this long is pathological, and guessing re-picks work under review.
TIMELINE_LIMIT = 300
#: An issue's comments since the lease window opened are read this far. Past
#: it the holder is unknown, and `claim` and `select` refuse rather than guess.
LEASE_COMMENT_LIMIT = 300
#: Who may hold a lease: an account with write-level standing on the
#: repository. Anyone can comment on a public issue, and a stranger's marker
#: must not hold one. GitHub reports this on every comment, so no identity
#: lookup is needed, which a workflow's GITHUB_TOKEN could not make anyway.
LEASE_AUTHORS = ("OWNER", "MEMBER", "COLLABORATOR")
#: GitHub's closing keywords, and the one reference each binds to (#123):
#: `Closes #1, #2` closes only #1. A reference is `#N`, `owner/repo#N` or an
#: issue URL; an optional colon may follow the keyword. Code spans are skipped.
CLOSING_KEYWORDS = (
    "close", "closes", "closed", "fix", "fixes", "fixed", "resolve", "resolves", "resolved",
)
CLOSING_REFERENCE_RE = re.compile(
    r"\b(?:" + "|".join(CLOSING_KEYWORDS) + r")\b\s*:?\s*"
    r"(?:https?://github\.com/(?P<url_repo>[\w.-]+/[\w.-]+)/issues/(?P<url_number>\d+)"
    r"|(?P<repo>[\w.-]+/[\w.-]+)?#(?P<number>\d+))",
    re.IGNORECASE,
)
#: Lists are read `PAGE_SIZE` at a time (REST's maximum). The issue listing
#: follows GitHub's `Link: rel="next"` header; `LIST_LIMIT` bounds it to 1,000
#: pages and raises past that, since a bound that returned a partial list would
#: let a caller mistake it for the whole repository. Issues and pull requests
#: share the listing, so the bound is on entries read, not issues kept.
PAGE_SIZE = 100
LIST_LIMIT = 100_000
#: An issue's native blockers are read this far. Past it the list is partial
#: and the read refuses, since a missed open blocker would let a routine pick
#: blocked work.
BLOCKER_LIMIT = 300
#: The REST record of an issue names its native parent by API URL.
API_ISSUE_URL_RE = re.compile(r"^https://api\.github\.com/repos/([\w.-]+/[\w.-]+)/issues/(\d+)$")
#: Same reasoning for the label vocabulary. It backs a pass/fail gate now, so a
#: silently truncated read would report existing labels as missing.
LABEL_LIST_LIMIT = 1000
GITHUB_API_VERSION = "2026-03-10"
#: GitHub issue references are numbers. Enforced before a reference reaches argv,
#: so a crafted index row cannot smuggle a second flag into a `gh` invocation.
REF_RE = re.compile(r"^[0-9]+$")


class GitHubProvider(TrackerProvider):
    name = "github"
    capabilities = Capabilities(
        comments=True,
        labels=True,
        offline=False,
        atomic_updates=False,
    )
    url_markers = ("github.com",)

    @classmethod
    def reference_label(cls, ref: ExternalRef) -> str:
        return ref.id if ref.id.startswith("#") else f"#{ref.id}"

    @classmethod
    def keyword_reference(cls, raw: str) -> Optional[str]:
        """`raw` as a closing keyword takes it: `owner/repo#N` for a URL or qualified reference, `#N` for a bare number or `#N`; None for anything else.

        One reference grammar for `Closes <ref>` writers and readers alike: a URL
        into another repo keeps its repo, so the keyword cannot close this repo's
        issue of the same number.
        """
        raw = raw.strip()
        if raw.isdigit():
            return "#" + raw
        references = closing_references_in("Closes " + raw) if len(raw.split()) == 1 else []
        if not references:
            return None
        repo, number = references[0]
        return f"{repo}#{number}"

    def __init__(self, config, gate=None) -> None:
        super().__init__(config, gate)
        self.repository = config.repository
        self.redact = redactor_for(config)
        self._known_labels: Optional[Sequence[str]] = None
        self._repository_id: Optional[str] = None

    # ---------------------------------------------------------------- discovery
    def discover(self) -> ProviderStatus:
        try:
            code, output = self._run(list(GH_AUTH_PROBE), check=False)
        except ProviderUnavailable as exc:
            return ProviderStatus(False, str(exc))
        if code != 0:
            return ProviderStatus(
                False,
                "gh is unavailable or unauthenticated — run `gh auth login` "
                f"({self.redact(output.strip().splitlines()[-1]) if output.strip() else 'no output'})",
            )
        try:
            self._repo()
        except ProviderError as exc:
            return ProviderStatus(False, str(exc))
        return ProviderStatus(True, f"gh authenticated for {self.repository}")

    # -------------------------------------------------------------------- reads
    def list_tasks(self, open_only: bool = False) -> List[Task]:
        return [self._to_task(issue) for issue in self._list_issues("open" if open_only else "all")]

    def linked_pr_state(self, task: Task) -> Optional[Dict[str, str]]:
        """The task's cross-referencing pull requests, read off its REST timeline.

        Only `cross-referenced` events whose source is a pull request count; an
        issue that mentions the task counts for nothing. Any open pull request,
        here or elsewhere, leaves the task in flight -- a PR that merely
        mentions it over-excludes, which is the chosen side of the error. With
        none open, the first pull request of this repository that merged with
        a closing keyword naming the task strands it (#146), unless a human has
        reopened the task since. A pull request whose state is missing counts
        as open; a timeline past TIMELINE_LIMIT answers None.
        """
        if task.external is None:
            return {}
        number = self._number(task.external)
        events, complete = self._paged(f"issues/{number}/timeline", TIMELINE_LIMIT)
        if not complete:
            return None
        pulls = [
            event["source"]["issue"]
            for event in events
            if event.get("event") == "cross-referenced"
            and "pull_request" in ((event.get("source") or {}).get("issue") or {})
        ]
        if any((pull.get("state") or "").lower() != "closed" for pull in pulls):
            return {"unresolved_linked_pr": "true"}
        state = {"unresolved_linked_pr": "false"}
        if task.extra.get("state_reason") == "reopened":
            return state
        for pull in pulls:
            if (pull.get("pull_request") or {}).get("merged_at") and self._closes_here(pull, number):
                state["merged_linked_pr"] = f"#{pull.get('number')}"
                break
        return state

    def _closes_here(self, pull: Dict, number: str) -> bool:
        """Is this a pull request of THIS repository whose body closes issue `number`?

        `closes` cannot reach a merge in another repository, so one there never
        strands an issue here -- it only ever excludes while open.
        """
        repository = (pull.get("repository_url") or "").rsplit("/repos/", 1)[-1].lower()
        if repository != self._repo().lower():
            return False
        return any(
            repo in ("", repository) and issue == number
            for repo, issue in closing_references_in(pull.get("body") or "")
        )

    def _list_issues(self, state: str = "all") -> List[Dict]:
        """Every issue in the repository; pull requests dropped, anything partial refused.

        REST lists pull requests among the issues, marked by a `pull_request`
        key, and has no filter that leaves them out, so they are read and then
        discarded before normalization. The traversal follows the `Link:
        rel="next"` header GitHub sends and checks every response against it: a
        listing that cannot be shown complete raises, so no caller can take a
        shortened pool for the whole one.
        """
        entries: List[Dict] = []
        seen: set = set()
        target = self._path(f"issues?state={state}&per_page={PAGE_SIZE}&page=1")
        for number in range(1, LIST_LIMIT // PAGE_SIZE + 1):
            batch, links = self._linked_page(target, number)
            entries.extend(batch)
            following = links.get("next")
            if following is None:
                return [entry for entry in entries if "pull_request" not in entry]
            if len(batch) < PAGE_SIZE:
                raise ProviderError(
                    f"github: issue page {number} held {len(batch)} entries but GitHub "
                    "advertised a next page — refusing a listing that contradicts itself"
                )
            target = self._next_target(following, number, state)
            if target in seen:
                raise ProviderError("github: the issue listing's next link repeated a page")
            seen.add(target)
        self.result_truncated = True
        raise ProviderError(
            f"github: issue list was still returning pages at the {LIST_LIMIT}-entry "
            "runaway guard, so this run cannot have seen every issue"
        )

    def _linked_page(self, target: str, number: int) -> Tuple[List[Dict], Dict[str, str]]:
        """One issue page and its `Link` relations, refusing a response that is not whole.

        `gh api --include` prints the status line and headers, a blank line, then
        the body. Blank output, a missing header block, a non-200 status, a
        non-array body, or a page past the first with no `prev` relation is a
        response that cannot be told apart from a stripped one, so it raises.
        """
        _, output = self._run(["gh", "api", "--include", target])
        split = re.search(r"\r?\n\r?\n", output)
        head, body = (output[: split.start()], output[split.end() :]) if split else (output, "")
        lines = head.splitlines()
        if split is None or not lines or not re.match(r"HTTP/\S+\s+200\b", lines[0]):
            raise ProviderError(
                f"github: issue page {number} came back without a 200 header block — "
                "refusing to read it as a page"
            )
        links: Dict[str, str] = {}
        for line in lines[1:]:
            name, _, value = line.partition(":")
            if name.strip().lower() == "link":
                links.update(_link_relations(value, number))
        if number > 1 and "prev" not in links:
            raise ProviderError(
                f"github: issue page {number} carried no prev link — refusing a page "
                "that is not part of the advertised listing"
            )
        try:
            batch = json.loads(body.strip() or "null")
        except json.JSONDecodeError as exc:
            raise ProviderError(f"github: issue page {number} body was not JSON — {exc}") from exc
        if not isinstance(batch, list) or any(not isinstance(entry, dict) for entry in batch):
            raise ProviderError(f"github: issue page {number} was not an array of objects")
        if number > 1 and not batch:
            raise ProviderError(
                f"github: issue page {number} was empty although the previous page "
                "advertised it — refusing a shortened listing"
            )
        return batch, links

    def _next_target(self, url: str, number: int, state: str = "all") -> str:
        """The `gh api` path of a `rel="next"` URL, accepted only as this repository's issue list.

        GitHub names the repository either by `repos/<owner>/<name>` or by the
        numeric `repositories/<id>` form with an opaque cursor. The first is
        compared with this repository; the second cannot be, so the id the
        first continuation names is pinned and every later one must match it.
        The listing's own filters must survive in the query.
        """
        parts = urllib.parse.urlsplit(url)
        path = parts.path.strip("/")
        query = urllib.parse.parse_qs(parts.query)
        named = re.fullmatch(r"repos/([^/]+/[^/]+)/issues", path)
        numeric = re.fullmatch(r"repositories/(\d+)/issues", path)
        same_name = named is not None and named.group(1).lower() == self._repo().lower()
        if numeric:
            self._repository_id = self._repository_id or numeric.group(1)
        if (
            parts.hostname is None
            or not (same_name or (numeric and numeric.group(1) == self._repository_id))
            or query.get("state") != [state]
            or query.get("per_page") != [str(PAGE_SIZE)]
        ):
            raise ProviderError(
                f"github: issue page {number}'s next link {url!r} is not this repository's issue listing"
            )
        return f"{path}?{parts.query}"

    def get_task(self, ref: ExternalRef) -> Task:
        payload = self._json(["gh", "api", self._path("issues", self._number(ref))])
        return self._to_task(payload)

    def resolve_reference(self, raw: str) -> Optional[ExternalRef]:
        if not raw:
            return None
        candidate = raw.strip()
        if candidate.startswith("http"):
            return self._url_reference(candidate)
        number = candidate.lstrip("#")
        if not number.isdigit():
            return None
        return ExternalRef(
            "github", number, f"https://github.com/{self._repo()}/issues/{number}"
        )

    def _url_reference(self, candidate: str) -> Optional[ExternalRef]:
        parsed = urllib.parse.urlsplit(candidate)
        parts = [part for part in parsed.path.split("/") if part]
        if parsed.hostname != "github.com" or len(parts) != 4 or parts[2] != "issues":
            raise ProviderError(f"github: {candidate!r} is not a canonical GitHub issue URL")
        if not self._is_this_repo(parts[0], parts[1]):
            raise ProviderError(
                f"github: issue URL belongs to {'/'.join(parts[:2])}, not {self._repo()}"
            )
        return ExternalRef("github", parts[3], candidate) if parts[3].isdigit() else None

    def closing_references(self, raw: str) -> List[ExternalRef]:
        """The issues a merged PR's closing keywords name, whatever their state.

        GitHub fires those keywords only for some mergers: a merge made with a
        workflow's GITHUB_TOKEN closes nothing (#146), so this read is how the
        merger finds out what the merge still owes. REST exposes no closing
        relation, so the body is read with the parser the stranded check
        shares (Decision 13); `merged` is read because REST's `state` is
        `closed` for a merged and an abandoned pull request alike.
        """
        number = self._number(ExternalRef("github", str(raw)))
        pull = self._json(["gh", "api", self._path("pulls", number)])
        if not pull.get("merged"):
            raise ProviderError(
                f"github: #{number} is not merged (state {pull.get('state') or 'unknown'}) — "
                "run this after the merge"
            )
        here, elsewhere = [], []
        for repo, issue in closing_references_in(pull.get("body") or ""):
            if repo and repo != self._repo().lower():
                elsewhere.append(f"{repo}#{issue}")
            elif all(ref.id != issue for ref in here):
                here.append(
                    ExternalRef("github", issue, f"https://github.com/{self._repo()}/issues/{issue}")
                )
        if elsewhere:
            raise ProviderError(
                f"github: #{number} closes {', '.join(elsewhere)}, outside {self._repo()} — "
                "close those there; nothing was closed"
            )
        return here

    # ------------------------------------------------------------------- writes
    def create_task(self, task: Task) -> Task:
        self.gate.authorize(f"create issue for {task.id}", self.name)
        created = self._write("POST", self._path("issues"), {
            "title": task.title,
            "body": self._body_for(task, existing=""),
            "labels": list(self._writable_labels(task)),
        })
        ref = self.resolve_reference(str(created.get("html_url") or ""))
        if ref is None:
            raise ProviderError(
                f"github: issue created for {task.id} but the response carried no issue "
                f"URL: {self.redact(json.dumps(created)[:200])}"
            )
        return task.with_(external=ref)

    def update_task(self, task: Task) -> Task:
        return self._update_task(task)

    def claim_task(self, task: Task, validate_labels: Callable[[Sequence[str]], None]) -> Task:
        return self._update_task(task, validate_labels=validate_labels)

    def _update_task(
        self, task: Task, *, validate_labels: Optional[Callable[[Sequence[str]], None]] = None,
        parent: Optional[str] = None,
    ) -> Task:
        if task.external is None:
            raise ProviderError(f"github: cannot update {task.id} — it has no issue reference")
        self.gate.authorize(f"update issue #{task.external.id} for {task.id}", self.name)
        number = self._number(task.external)
        current = self._json(["gh", "api", self._path("issues", number)])
        existing_labels = [label["name"] for label in current.get("labels", [])]
        if validate_labels is not None:
            validate_labels(existing_labels)
        body = current.get("body") or ""
        written = _written_links(task, body)
        if parent is not None:
            written = written.with_(parent=parent)
        payload = {"body": self._body_for(written, existing=body)}
        if task.title.strip() and task.title.strip() != (current.get("title") or "").strip():
            payload["title"] = task.title
        additions = [
            label for label in self._writable_labels(task) if not has_label(existing_labels, label)
        ]
        self._write("PATCH", self._path("issues", number), payload)
        if not additions:
            return task
        # REST has no single call that edits a body and adds labels. A failure
        # here lands after the PATCH, so it says what already happened: the
        # operator retries the labels, not a body the issue already carries.
        try:
            self._add_issue_labels(number, additions)
        except ProviderError as exc:
            raise ProviderError(
                f"github: issue #{number}: body written, but adding label(s) "
                f"{', '.join(additions)} failed — {_unprefixed(exc)}"
            ) from exc
        return task

    def add_labels(self, task: Task, labels: Sequence[str]) -> None:
        if task.external is None:
            raise ProviderError(f"github: cannot label {task.id} — it has no issue reference")
        requested = tuple(label.strip() for label in labels)
        if not requested or any(not label for label in requested):
            raise ProviderError("github: additive labels must be nonblank")
        self.gate.authorize(f"add labels to issue #{task.external.id}", self.name)
        known = {label.casefold(): label for label in self.known_labels() or ()}
        missing = [label for label in requested if label.casefold() not in known]
        if missing:
            raise ProviderError("github: cannot add unknown label(s): " + ", ".join(missing))
        present = {label.casefold() for label in task.labels}
        additions = list(add_unique_labels(
            (), (known[label.casefold()] for label in requested if label.casefold() not in present)
        ))
        if not additions:
            return
        self._add_issue_labels(self._number(task.external), additions)

    claim_leases_supported = True
    #: The REST issue listing lagged an issue filed seconds earlier (#561).
    listing_settle_seconds = 3

    def claim_leases(self, task: Task, claim_label: str) -> List[Lease]:
        """The leases on an issue: its lease comments, else when the label went on.

        Only comments from the last lease window are read (`since`), and only
        those by a LEASE_AUTHORS account count.
        An issue with the claim label and no lease comment carries an unrecorded
        claim, which starts at the label's latest `labeled` timeline event; one
        whose event is not on the timeline holds nothing.
        """
        if task.external is None:
            raise ProviderError(f"github: cannot read leases for {task.id} — no issue reference")
        number = self._number(task.external)
        host = self._comment_host(task)
        since = (datetime.now(timezone.utc) - LEASE).strftime("%Y-%m-%dT%H:%M:%SZ")
        comments, complete = self._paged(
            f"issues/{number}/comments", LEASE_COMMENT_LIMIT, f"since={since}",
            hostname=host, reject_blank=True,
        )
        if not complete:
            raise ProviderError(
                f"github: issue #{number} has more than {LEASE_COMMENT_LIMIT} comments, "
                "so its claim leases cannot all be read"
            )
        leases = []
        for comment in comments:
            claimant = parse_marker(comment.get("body") if isinstance(comment.get("body"), str) else "")
            at = parse_time(comment.get("created_at"))
            if claimant and at and comment.get("author_association") in LEASE_AUTHORS:
                order = comment.get("id") if isinstance(comment.get("id"), int) else 0
                leases.append(Lease(claimant, at, order))
        if leases or not has_label(task.labels, claim_label):
            return leases
        events, complete = self._paged(f"issues/{number}/timeline", TIMELINE_LIMIT)
        if not complete:
            raise ProviderError(
                f"github: issue #{number}'s timeline is past {TIMELINE_LIMIT} events, "
                "so when its claim label went on cannot be read"
            )
        applied = [
            parse_time(event.get("created_at"))
            for event in events
            if event.get("event") == "labeled"
            and ((event.get("label") or {}).get("name") or "").casefold() == claim_label.casefold()
        ]
        applied = [at for at in applied if at]
        return [Lease(UNRECORDED, max(applied))] if applied else []

    def write_claim_lease(self, task: Task, claimant: str) -> None:
        if task.external is None:
            raise ProviderError(f"github: cannot claim {task.id} — it has no issue reference")
        number = self._number(task.external)
        self.gate.authorize(f"record a claim lease on issue #{number}", self.name)
        hours = int(LEASE.total_seconds() // 3600)
        self._write("POST", self._path("issues", number, "comments"), hostname=self._comment_host(task), payload={"body": (
            f"{lease_marker(claimant)}\n"
            f"Claimed by routine run `{claimant}`. Routines skip this issue for {hours} hours "
            "after this comment, and for as long as a pull request for it is open."
        )})

    @staticmethod
    def _comment_host(task: Task) -> Optional[str]:
        """github.com for an issue there, bound explicitly as run attribution binds it; else gh's own host."""
        url = task.external.url if task.external and isinstance(task.external.url, str) else ""
        try:
            netloc = urllib.parse.urlsplit(url).netloc.casefold()
        except ValueError:
            return None
        return "github.com" if netloc == "github.com" else None

    def claim_issue_is_closed(self, task: Task) -> bool:
        """Interpret the GitHub adapter's validated native issue state."""
        return task.extra.get("github_issue_state") == "closed"

    def sync_claim_status(self, task: Task) -> Tuple[str, bool]:
        """Return status outcome and whether the fresh issue read found it closed."""
        if task.external is None:
            raise ProviderError(f"github: cannot update status for {task.id} — no issue reference")
        number = self._number(task.external)
        version_header = f"X-GitHub-Api-Version: {GITHUB_API_VERSION}"
        current = self._json([
            "gh", "api", "--header", version_header, self._path("issues", number)
        ])
        if not isinstance(current, dict):
            raise ProviderError("github: malformed issue response during native status read")
        state = current.get("state")
        if not isinstance(state, str) or state.casefold() not in {"open", "closed"}:
            raise ProviderError("github: malformed issue state during native status read")
        state = state.casefold()
        if state != "open":
            return "native status skipped (issue is not open)", state == "closed"

        status = _native_status_name(
            current, "github: malformed native issue status response"
        )
        if status.casefold() == "in progress":
            result = "status already In progress"
        elif not status or status.casefold() in {"backlog", "todo"}:
            self.gate.authorize(f"set In progress status on issue #{number}", self.name)
            # GitHub documents conditional headers for safe reads, not PATCH. This
            # fresh state/status read narrows but cannot eliminate a concurrent
            # transition before the write.
            response = self._write(
                "PATCH", self._path("issues", number), {"status": "In progress"},
                headers=(version_header,),
            )
            if not isinstance(response, dict):
                raise ProviderError("github: malformed native status update response")
            confirmed = _native_status_name(
                response, "github: malformed native status update response"
            )
            if not confirmed:
                result = "status skipped (GitHub issue statuses unavailable for this repository)"
            elif confirmed.casefold() == "in progress":
                result = "status set to In progress"
            else:
                result = f"status left at {confirmed} after concurrent or unsupported update"
        else:
            result = f"status preserved ({status})"

        return result, False

    def add_claim_attribution(self, task: Task, run_url: str) -> str:
        """Add one authenticated, run-scoped Actions link without reading issue status."""
        if task.external is None:
            return "attribution skipped (issue reference unavailable)"
        try:
            number = self._number(task.external)
        except ProviderError as exc:
            return f"attribution skipped (issue reference could not be verified: {_unprefixed(exc)})"
        if not isinstance(task.external.url, str):
            return "attribution skipped (provider host or repository could not be verified)"
        try:
            target = urllib.parse.urlsplit(task.external.url)
            run = urllib.parse.urlsplit(run_url)
        except ValueError:
            return "attribution skipped (provider host or repository could not be verified)"
        expected_issue_path = f"/{self._repo()}/issues/{number}".casefold()
        expected_run_path = f"/{self._repo()}/actions/runs/".casefold()
        if (target.scheme != "https" or target.netloc.casefold() != "github.com"
                or target.path.rstrip("/").casefold() != expected_issue_path
                or run.scheme != "https" or run.netloc.casefold() != "github.com"
                or run.query or run.fragment
                or not re.fullmatch(re.escape(expected_run_path) + r"[0-9]+", run.path.casefold())):
            return "attribution skipped (provider host or repository could not be verified)"
        hostname = "github.com"
        try:
            comments, complete = self._paged(
                f"issues/{number}/comments", 300, hostname=hostname, reject_blank=True
            )
        except ProviderError as exc:
            return f"attribution skipped (comment history unavailable: {_unprefixed(exc)})"
        if not complete:
            return "attribution skipped (comment history exceeds safe lookup limit)"
        if not all(isinstance(entry.get("body"), str) for entry in comments):
            return "attribution skipped (comment body could not be verified)"
        run_id = run.path.rsplit("/", 1)[-1]
        marker = f"<!-- task-registry:claim run={run_id} -->"
        run_url_line = f"Claimed via GitHub Actions: {run_url}"
        expected_body = f"{marker}\n{run_url_line}"
        matching_comments = [
            entry for entry in comments
            if marker in entry["body"].splitlines()
            and run_url_line in entry["body"].splitlines()
        ]
        try:
            identity = self._json(["gh", "api", "--hostname", hostname, "user"])
        except ProviderError as exc:
            return f"attribution skipped (authenticated author unavailable: {_unprefixed(exc)})"
        login = identity.get("login") if isinstance(identity, dict) else None
        if not isinstance(login, str) or not login:
            return "attribution skipped (authenticated author unavailable)"
        for entry in matching_comments:
            author = entry.get("user")
            if not isinstance(author, dict):
                return "attribution skipped (comment authorship could not be verified)"
            author_login = author.get("login")
            if not isinstance(author_login, str) or not author_login:
                return "attribution skipped (comment authorship could not be verified)"
            if author_login.casefold() == login.casefold():
                return "run comment already present from authenticated user"
        try:
            self.gate.authorize(f"comment on issue #{number} for claim", self.name)
            self._write("POST", self._path("issues", number, "comments"), {
                "body": expected_body
            }, hostname=hostname)
        except ProviderError as exc:
            return f"attribution failed ({_unprefixed(exc)})"
        return "comment added"

    def close_task(self, task: Task, resolution: str = "done") -> Task:
        if task.external is None:
            raise ProviderError(f"github: cannot close {task.id} — it has no issue reference")
        self.gate.authorize(f"close issue #{task.external.id}", self.name)
        self._write("PATCH", self._path("issues", self._number(task.external)), {
            "state": "closed",
            "state_reason": "not_planned" if resolution == "cancelled" else "completed",
        })
        return task.with_(status="done" if resolution != "cancelled" else "cancelled")

    def comment(self, task: Task, body: str) -> None:
        if task.external is None:
            raise ProviderError(f"github: cannot comment on {task.id} — no issue reference")
        self.gate.authorize(f"comment on issue #{task.external.id}", self.name)
        self._write("POST", self._path("issues", self._number(task.external), "comments"), {"body": body})

    def link_parent(self, child: Task, parent: Task) -> LinkResult:
        """Make `child` a native sub-issue of `parent`.

        The sub-issues endpoint takes the child's REST `id`, not its number, so
        the child is read first; one already under `parent` is left alone. A
        GitHub with no sub-issues (the endpoint answers 404) gets a `parent:`
        line in the child's metadata instead, reported as not native. Any other
        refusal raises: a child that already has another parent is a conflict
        for a person, not something to overwrite.
        """
        if child.external is None or parent.external is None:
            raise ProviderError(
                f"github: cannot link {child.id} under {parent.id} — both need an issue reference"
            )
        child_number, parent_number = self._number(child.external), self._number(parent.external)
        record = self._json(["gh", "api", self._path("issues", child_number)])
        issue_id = record.get("id") if isinstance(record, dict) else None
        if not isinstance(issue_id, int):
            raise ProviderError(f"github: issue #{child_number} came back without its integer id")
        if self._issue_label(record.get("parent_issue_url")) == f"#{parent_number}":
            return LinkResult("parent", child.id, parent.id, native=True,
                              detail=f"#{child_number} is already a sub-issue of #{parent_number}")
        self.gate.authorize(f"make issue #{child_number} a sub-issue of #{parent_number}", self.name)
        code, output = self._run(
            ["gh", "api", "--method", "POST", self._path("issues", parent_number, "sub_issues"),
             "--input", "-"],
            check=False, input=json.dumps({"sub_issue_id": issue_id}),
        )
        if code == 0:
            return LinkResult("parent", child.id, parent.id, native=True,
                              detail=f"#{child_number} is a sub-issue of #{parent_number}")
        if not re.search(r"\bHTTP 404\b", output):
            raise ProviderError(
                f"github: making #{child_number} a sub-issue of #{parent_number} failed — "
                f"{self.redact(output.strip()) or 'no output'}"
            )
        self._update_task(child, parent=parent.id)
        detail = "this GitHub has no sub-issues; stored as `parent:` metadata"
        self._note(detail)
        return LinkResult("parent", child.id, parent.id, native=False, detail=detail)

    # ------------------------------------------------- normalization (read-only)
    def _to_task(self, issue: Dict) -> Task:
        labels = tuple(label["name"] for label in issue.get("labels", []))
        state = (issue.get("state") or "open").lower()
        status = self._status_for(state, labels, issue)
        number = str(issue.get("number", ""))
        ref = ExternalRef("github", number, issue.get("html_url", ""))
        self._note_block_state(number, issue.get("body") or "")
        extra: Dict[str, str] = {"github_issue_state": state}
        if issue.get("state_reason"):
            extra["state_reason"] = issue["state_reason"]
        task = task_from_metadata(
            title=issue.get("title", "") or f"issue #{number}",
            body=issue.get("body", "") or "",
            external=ref,
            status=status,
            labels=labels,
            fallback_id="",
            kind=self._kind_for(labels),
            priority=self._priority_for(labels),
            area=self._area_for(labels),
            created_at=issue.get("created_at"),
            updated_at=issue.get("updated_at"),
            extra=extra,
        )
        return self._with_native_links(task, issue, number)

    def _with_native_links(self, task: Task, issue: Dict, number: str) -> Task:
        """`task` with the issue's native parent and open native blockers.

        GitHub reports both on the REST record itself: `parent_issue_url` and
        `issue_dependencies_summary`. A record without them comes from a GitHub
        that has neither (an older Enterprise Server), so the metadata block is
        all there is, and the run says so. The native parent wins over a
        `parent:` line; open native blockers follow the `depends-on:` entries.
        The blocker list is read only for an issue the summary says has one.
        """
        summary = issue.get("issue_dependencies_summary")
        if "parent_issue_url" not in issue or not isinstance(summary, dict):
            self._note(
                "native sub-issue and blocked-by links are not on this GitHub's issue "
                "records; parent and blockers read from task metadata only"
            )
            return task
        parent = self._issue_label(issue.get("parent_issue_url"))
        blockers: Tuple[str, ...] = ()
        if summary.get("total_blocked_by") or summary.get("blocked_by"):
            blockers = self._open_blockers(number)
        if parent is None and not blockers:
            return task
        return task.with_(
            parent=parent or task.parent,
            depends_on=tuple(dict.fromkeys(tuple(task.depends_on) + blockers)),
        )

    def _open_blockers(self, number: str) -> Tuple[str, ...]:
        """Each open issue that natively blocks issue `number`; a closed one blocks nothing."""
        entries, complete = self._paged(f"issues/{number}/dependencies/blocked_by", BLOCKER_LIMIT)
        if not complete:
            raise ProviderError(
                f"github: issue #{number} has more than {BLOCKER_LIMIT} blockers, "
                "so they cannot all be read"
            )
        found = []
        for entry in entries:
            if (entry.get("state") or "open").lower() == "closed":
                continue
            label = self._issue_label(entry.get("url"))
            if label is None:
                raise ProviderError(f"github: issue #{number} has a blocker with no issue URL")
            found.append(label)
        return tuple(found)

    def _issue_label(self, api_url) -> Optional[str]:
        """`#N` for an issue API URL in this repository, its html URL for one elsewhere, None for none."""
        if not api_url:
            return None
        match = API_ISSUE_URL_RE.match(str(api_url))
        if match is None:
            raise ProviderError(f"github: {self.redact(str(api_url))!r} is not an issue API URL")
        repo, issue = match.groups()
        if repo.lower() == self._repo().lower():
            return f"#{issue}"
        return f"https://github.com/{repo}/issues/{issue}"

    def _note_block_state(self, number: str, body: str) -> None:
        note = BLOCK_STATE_NOTES.get(metadata_block_state(body))
        if note:
            self._note(f"issue #{number}: {note}")

    def _kind_for(self, labels: Sequence[str]) -> str:
        for label in labels:
            mapped = self.config.kind_labels.get(label)
            if mapped:
                return mapped
        return "task"

    def _priority_for(self, labels: Sequence[str]) -> Optional[str]:
        for label in labels:
            mapped = self.config.priority_labels.get(label)
            if mapped:
                return mapped
        return None  # no queue label means unset, not "low"

    @staticmethod
    def _area_for(labels: Sequence[str]) -> Optional[str]:
        for label in labels:
            if label.startswith("area/"):
                return label[len("area/") :]
        return None

    def _status_for(self, state: str, labels: Sequence[str], issue: Dict) -> str:
        """open/closed maps to open/done. Anything richer must be configured.

        `in_progress` and `blocked` have no representation in GitHub's issue state,
        so inferring them would be invention. They come only from a source the
        project named in `[status]`.
        """
        base = "done" if state == "closed" else "open"
        if base == "done":
            return base
        for status, source in self.config.status_sources.items():
            if self._status_source_matches(source, labels, issue):
                return status
        return base

    def _status_source_matches(self, source: str, labels: Sequence[str], issue: Dict) -> bool:
        source = (source or "").strip()
        if source.startswith("label:"):
            return source[len("label:") :].strip() in labels
        if source == "assignee":
            return bool(issue.get("assignees"))
        if source.startswith("field:"):
            self._note(
                f"status source {source!r} needs a GitHub Projects field, which this "
                "adapter cannot read through gh — status left at the issue state"
            )
            return False
        if source:
            self._note(f"unrecognized status source {source!r} — ignored, status left at issue state")
        return False

    # -------------------------------------------------------- write-side helpers
    def _body_for(self, task: Task, existing: str) -> str:
        """Only the metadata block is ours. Everything a human wrote survives."""
        base = existing if existing.strip() else _seed_body(task)
        try:
            return upsert_metadata_block(base, task)
        except TaskModelError as exc:
            raise ProviderError(f"github: issue body for {task.id}: {exc}") from exc

    def _writable_labels(self, task: Task) -> Sequence[str]:
        """Labels we may pass to gh: every existing one, plus mapped ones that exist.

        A mapped label that does not exist in the repository is *reported*, not
        created — creating it would mutate the project's vocabulary during an
        ordinary sync.
        """
        desired = preserve_labels(task.labels, self._mapped_labels(task))
        known = self.known_labels()
        if known is None:
            return tuple(task.labels)
        canonical = {label.casefold(): label for label in known}
        writable = []
        for label in desired:
            if has_label(known, label):
                writable.append(canonical[label.casefold()])
            elif self.config.allow_label_creation and self._create_label(label):
                writable.append(label)
            else:
                self._note(
                    f"label {label!r} does not exist in {self._repo()} and "
                    "allow_label_creation is off — issue written without it"
                )
        return tuple(add_unique_labels((), writable))

    def _create_label(self, label: str) -> bool:
        """Add one label to the repository vocabulary. Only ever reached via config.

        Creation is a mutation of the *project's* vocabulary, so it is gated twice:
        `allow_label_creation` must be on, and the write gate must be open like any
        other external write.
        """
        self.gate.authorize(f"create label {label!r}", self.name)
        try:
            self._write("POST", self._path("labels"), {"name": label})
        except ProviderError as exc:
            self._note(f"could not create label {label!r} — {_unprefixed(exc)}")
            return False
        self._known_labels = tuple(self._known_labels or ()) + (label,)
        self._note(f"created label {label!r} because allow_label_creation is on")
        return True

    def _mapped_labels(self, task: Task) -> Sequence[str]:
        """The provider-facing labels implied by the normalized record."""
        implied = []
        for label, kind in self.config.kind_labels.items():
            if kind == task.kind:
                implied.append(label)
                break
        for label, priority in self.config.priority_labels.items():
            if task.priority and priority == task.priority:
                implied.append(label)
                break
        if task.area:
            implied.append(f"area/{task.area}")
        return tuple(implied)

    def known_labels(self) -> Optional[Sequence[str]]:
        """GitHub can enumerate its vocabulary, so the selector check is real here.

        GitHub always has a label vocabulary, so this never returns None. A listing
        that FAILS raises instead: "gh could not answer" and "this tracker has no
        labels" are different facts, and collapsing them into None let an expired
        token report the same clean exit as a genuine pass.
        """
        if self._known_labels is not None:
            return self._known_labels
        try:
            payload, complete = self._paged("labels", LABEL_LIST_LIMIT)
        except ProviderError as exc:
            self._note(f"could not list labels ({exc}); existing labels preserved, none added")
            raise
        if not complete:
            # Reaching the cap exactly is indistinguishable from "there were more",
            # and a partial vocabulary makes the selector check report labels as
            # missing that exist -- a loud halt on a label the operator can see.
            raise ProviderError(
                f"github: label listing hit its {LABEL_LIST_LIMIT}-label cap, so the "
                "vocabulary is partial and the selector check would be wrong"
            )
        if any(not isinstance(entry.get("name"), str) for entry in payload):
            raise ProviderError("github: label listing contained a malformed label entry")
        self._known_labels = tuple(entry["name"] for entry in payload)
        return self._known_labels

    def linked_pr_exclusion_available(self) -> Optional[bool]:
        """True: GitHub has pull requests, and `linked_pr_state` reads each candidate's."""
        return True

    # ------------------------------------------------------------- gh plumbing
    def _number(self, ref: ExternalRef) -> str:
        """The issue or pull request number as a path segment, or a refusal.

        Every call site puts the number inside a REST path, so a value that is
        not a number has no business reaching `gh` at all: unchecked, a crafted
        reference would become a path segment.
        """
        number = str(ref.id).lstrip("#").strip()
        if not REF_RE.match(number):
            raise ProviderError(
                f"github: {ref.id!r} is not an issue or pull request number — "
                "refusing to pass it to gh"
            )
        return number

    def _is_this_repo(self, owner: str, name: str) -> bool:
        """GitHub owner and repository names are case-insensitive."""
        return f"{owner}/{name}".lower() == self._repo().lower()

    def _path(self, *parts: str) -> str:
        """A REST path under this repository: `repos/<owner>/<name>/<parts...>`."""
        return "/".join(["repos", self._repo(), *parts])

    def _paged(
        self, route: str, cap: int, *params: str, hostname: Optional[str] = None,
        reject_blank: bool = False,
    ) -> Tuple[List[Dict], bool]:
        """A REST list read `PAGE_SIZE` at a time, and whether it was complete.

        Paging stops at the first short page or at `cap` entries. Reaching the
        cap exactly is indistinguishable from "there were more", so the caller
        treats an incomplete read as truncation, never as the whole list.
        """
        entries: List[Dict] = []
        for page in range(1, cap // PAGE_SIZE + 1):
            query = "&".join([*params, f"per_page={PAGE_SIZE}", f"page={page}"])
            command = ["gh", "api"]
            if hostname:
                command.extend(("--hostname", hostname))
            command.append(self._path(f"{route}?{query}"))
            batch = self._json(command, reject_blank=True) if reject_blank else self._json(command)
            if not isinstance(batch, list):
                raise ProviderError(f"github: {route} page {page} did not return a JSON array")
            if any(not isinstance(entry, dict) for entry in batch):
                raise ProviderError(f"github: {route} page {page} contained a non-object entry")
            entries.extend(batch)
            if len(batch) < PAGE_SIZE:
                return entries, True
        return entries, False

    def _write(
        self, method: str, path: str, payload: Dict, headers: Sequence[str] = (),
        hostname: Optional[str] = None,
    ):
        """One REST write. The JSON payload travels on stdin through `--input -`,
        never as `-f` fields: argv is capped near 32K on Windows and issue
        bodies reach 64K, and `labels` is a list."""
        command = ["gh", "api", "--method", method, path, "--input", "-"]
        if hostname:
            command.extend(("--hostname", hostname))
        for header in headers:
            command.extend(("--header", header))
        return self._json(command, input=json.dumps(payload))

    def _add_issue_labels(self, number: str, labels: Sequence[str]) -> None:
        """`POST /issues/{n}/labels` -- additive, the issue's other labels untouched."""
        self._write("POST", self._path("issues", number, "labels"), {"labels": list(labels)})

    def _repo(self) -> str:
        """The `owner/name` every gh call targets, parsed from the remote on demand.

        Provider selection already chose GitHub because the checkout has a remote,
        so a missing `repository =` line is the ordinary case, not a fault. The
        lookup lives here rather than in `discover()` alone so that `select`,
        `claim` and `workflow` — which never run `discover()` — resolve the same
        repository `doctor` reports reachable (#124).
        """
        if self.repository:
            return self.repository
        remote = github_remote(self.config.root)
        if not remote:
            raise ProviderError(
                "github: no repository configured — set `repository = owner/name` in the "
                "task-tracking configuration, or run inside a repo with a GitHub remote"
            )
        self.repository = remote
        return self.repository

    def _run(self, command: Sequence[str], check: bool = True, input: Optional[str] = None):
        try:
            completed = subprocess.run(
                list(command),
                input=input,
                cwd=self.config.root,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=60,
            )
        except FileNotFoundError as exc:
            raise ProviderUnavailable(
                "github: the `gh` CLI is not installed — install it or set provider = local"
            ) from exc
        except subprocess.SubprocessError as exc:
            raise ProviderUnavailable(f"github: gh invocation failed — {self.redact(str(exc))}") from exc
        output = (completed.stdout or "") + (completed.stderr or "")
        if check and completed.returncode != 0:
            raise ProviderError(
                f"github: `{_describe(command)}` exited {completed.returncode} — "
                f"{self.redact(output.strip()) or 'no output'}"
            )
        return completed.returncode, output

    def _json(self, command: Sequence[str], input: Optional[str] = None, reject_blank: bool = False):
        _, output = self._run(command, input=input)
        payload = output[output.find("[") :] if output.lstrip().startswith("[") else output
        if reject_blank and not payload.strip():
            raise ProviderError("github: gh returned blank JSON output")
        try:
            return json.loads(payload.strip() or "[]")
        except json.JSONDecodeError as exc:
            raise ProviderError(
                f"github: could not parse gh JSON output — {exc}; got: "
                f"{self.redact(output.strip()[:200])}"
            ) from exc


def _native_status_name(issue: Dict, error: str) -> str:
    """Decode an optional native status, rejecting malformed present values."""
    status = issue.get("status")
    if status is None:
        return ""
    if not isinstance(status, dict):
        raise ProviderError(error)
    name = status.get("name")
    if not isinstance(name, str) or not name.strip():
        raise ProviderError(error)
    return name.strip()


_LINK_ELEMENT = r'<[^>]*>(?:\s*;\s*[\w*-]+(?:\s*=\s*(?:"[^"]*"|[^\s,;"]+))?)*'
_LINK_VALUE_RE = re.compile(rf"\s*{_LINK_ELEMENT}(?:\s*,\s*{_LINK_ELEMENT})*\s*")


def _link_relations(header: str, number: int) -> Dict[str, str]:
    """`{relation: url}` from one `Link` header value, quoted or bare `rel=` alike.

    A value that does not match the header grammar end to end, or an element with
    no `rel`, raises: dropping it would end the listing early.
    """
    if not _LINK_VALUE_RE.fullmatch(header):
        raise ProviderError(f"github: issue page {number} sent a Link header that could not be parsed")
    relations: Dict[str, str] = {}
    for url, params in re.findall(r"<([^>]*)>([^<,]*(?:\"[^\"]*\"[^<,]*)*)", header):
        rel = re.search(r'\brel\s*=\s*(?:"([^"]*)"|([^\s,;]+))', params)
        if rel is None:
            raise ProviderError(f"github: issue page {number} sent a Link element with no rel")
        for name in (rel.group(1) or rel.group(2)).split():
            relations[name] = url
    return relations


def closing_references_in(body: str) -> List[Tuple[str, str]]:
    """(`owner/repo` lower-cased or "", number) per issue the body's closing keywords name.

    REST exposes no closing-reference relation, so the body is read the way
    GitHub itself reads it (Decision 13). Shared by the stranded check and by
    `closes`, so a form the parser misses shows on the merger's own run (R6).
    """
    references = []
    for match in CLOSING_REFERENCE_RE.finditer(CODE_SPAN_RE.sub(" ", body)):
        repo = match.group("url_repo") or match.group("repo") or ""
        references.append((repo.lower(), match.group("url_number") or match.group("number")))
    return references


def _describe(command: Sequence[str]) -> str:
    """`gh api <METHOD> <path>` for a REST call; the first three words otherwise."""
    words = list(command)
    if words[:2] != ["gh", "api"]:
        return " ".join(words[:3])
    method, path = "GET", ""
    for index, word in enumerate(words[2:], start=2):
        if word in ("--method", "-X") and index + 1 < len(words):
            method = words[index + 1]
        elif not word.startswith("-") and not path and words[index - 1] not in ("--method", "-X", "--input"):
            path = word
    return f"gh api {method} {path}"


def _unprefixed(exc: Exception) -> str:
    """An error's text without its leading `github: `, for nesting in another."""
    text = str(exc)
    return text[len("github: "):] if text.startswith("github: ") else text


def _written_links(task: Task, body: str) -> Task:
    """`task` carrying the `parent:` and `depends-on:` the body already holds.

    A read fills both from GitHub's native links too, and an update must not
    copy those into the metadata block: nothing in the registry sets a link, so
    the body keeps the link lines it was written with.
    """
    meta = parse_metadata_block(body)
    return task.with_(parent=meta.get("parent"), depends_on=meta.get("depends-on", ()))


def _seed_body(task: Task) -> str:
    """The initial body for a brand-new issue.

    Sections in the order a reader works through them: what is wrong, how to
    see it, what to do, how to know it is done, and what the filer saw. Empty
    sections are omitted rather than rendered as bare headings.
    """
    parts: List[str] = []
    if task.summary:
        parts += [task.summary.strip(), ""]
    parts += section("## Reproduction", [f"{n}. {s}" for n, s in enumerate(task.reproduction, 1)])
    parts += section("## Proposed fix", [f"- {step}" for step in task.proposed_fix])
    parts += section("## Acceptance Criteria", [f"- [ ] {item}" for item in task.acceptance_criteria])
    parts += section("## Evidence", [f"- {item}" for item in task.evidence])
    if task.spec_path:
        parts += [f"Spec: `{task.spec_path}`", ""]
    return "\n".join(parts)
