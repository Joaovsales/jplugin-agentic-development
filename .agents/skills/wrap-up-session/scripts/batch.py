#!/usr/bin/env python3
"""Select a worker's test mode or close a coordinator's integration batch."""

from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

sys.dont_write_bytecode = True
from gh_pr import GITHUB_URL_RE, GhError, ask, git, path, pull_query, read_pull, repo_slug, set_draft

SKILLS = Path(__file__).resolve().parents[2]
CACHED_SUITE = SKILLS / "build" / "scripts" / "cached-suite.sh"
sys.path.insert(0, str(SKILLS / "task-registry" / "scripts"))
from registry.globs import SpecPathError, match_path, validate_pattern  # noqa: E402

END_MARKER = "<!-- jplugin-agentic-development:end -->"
DOCS_ONLY_LINE = re.compile(r"^Docs only:[ \t]*(.*?)[ \t]*$", re.MULTILINE)


class BatchError(Exception):
    """A batch could not be verified or published."""


@dataclass(frozen=True)
class Pull:
    number: str
    head: str
    draft: bool


def pull_snapshot(slug: str, number: str, base: str) -> Pull:
    pull = read_pull(slug, number)
    source = pull.get("head") or {}
    head = source.get("sha", "")
    draft = pull.get("draft")
    if pull.get("state") != "open" or (pull.get("base") or {}).get("ref") != base:
        raise BatchError(f"PR #{number} must be open and target {base}")
    if str((source.get("repo") or {}).get("full_name", "")).casefold() != slug.casefold():
        raise BatchError(f"PR #{number} must come from a branch in {slug}")
    if not isinstance(head, str) or not re.fullmatch(r"[a-f0-9]{40}|[a-f0-9]{64}", head):
        raise BatchError(f"PR #{number} has no usable head commit")
    if not isinstance(draft, bool):
        raise BatchError(f"PR #{number} did not report its draft state")
    return Pull(number, head, draft)


def current_pull(slug: str, pinned: Pull, base: str) -> Pull:
    current = pull_snapshot(slug, pinned.number, base)
    if current.head != pinned.head:
        raise BatchError(f"PR #{pinned.number} moved from {pinned.head} to {current.head}")
    return current


def run_git(*args: str) -> None:
    subprocess.run(["git", *args], check=True)


def fetch_commit(ref: str) -> str:
    run_git("fetch", "--no-tags", "origin", ref)
    return git("rev-parse", "FETCH_HEAD^{commit}")


def verify_origin(slug: str) -> None:
    fetch_url = git("remote", "get-url", "origin")
    push_urls = git("remote", "get-url", "--push", "--all", "origin").splitlines()
    if len(push_urls) != 1:
        raise BatchError("origin must fetch and push to the same repository")
    for url in (fetch_url, push_urls[0]):
        match = GITHUB_URL_RE.fullmatch(url)
        if not match or f"{match['owner']}/{match['repo']}".casefold() != slug.casefold():
            raise BatchError("origin must fetch and push to the same repository")


def worker_push() -> None:
    if not os.environ.get("JPLUGIN_BATCH_ID"):
        raise BatchError("worker-push requires JPLUGIN_BATCH_ID")
    branch = git("branch", "--show-current")
    if not branch:
        raise BatchError("worker-push requires a branch")
    slug = repo_slug()
    verify_origin(slug)
    query = pull_query(slug, branch, "open")
    page = 1
    while True:
        pulls = ask("GET", path(slug, f"{query}&per_page=100&page={page}"))
        if not isinstance(pulls, list):
            raise BatchError("could not list the open worker PRs")
        for pull in pulls:
            if pull.get("draft") is False:
                set_draft(slug, str(pull["number"]), True)
            elif pull.get("draft") is not True:
                raise BatchError("a worker PR did not report its draft state")
        if len(pulls) < 100:
            break
        page += 1
    run_git("push", "-u", "origin", branch)


def verify_base(base_ref: str, expected: str) -> None:
    if git("ls-remote", "--refs", "origin", base_ref).split()[:1] != [expected]:
        raise BatchError(f"{base_ref} moved during batch close")


def publish(slug: str, pulls: list[Pull], base: str, base_commit: str, integration: str, tested: str) -> None:
    base_ref = f"refs/heads/{base}"
    integration_ref = f"refs/heads/{integration}"
    for pull in pulls:
        current_pull(slug, pull, base)
    verify_base(base_ref, base_commit)
    run_git("push", "--no-follow-tags", f"--force-with-lease={integration_ref}:", "origin", f"{tested}:{integration_ref}")
    promoted: list[str] = []
    try:
        verify_base(base_ref, base_commit)
        for pull in pulls:
            if current_pull(slug, pull, base).draft:
                # Track the attempt in case GitHub applies it before the client sees an error.
                promoted.append(pull.number)
                set_draft(slug, pull.number, False)
        for pull in pulls:
            if current_pull(slug, pull, base).draft:
                raise BatchError(f"PR #{pull.number} remained draft")
        verify_base(base_ref, base_commit)
    except (BatchError, GhError) as exc:
        rollback_errors = []
        for number in promoted:
            try:
                set_draft(slug, number, True)
            except GhError as error:
                rollback_errors.append(f"restore draft on PR #{number}: {error}")
        try:
            run_git("push", "--no-follow-tags", f"--force-with-lease={integration_ref}:{tested}", "origin", f":{integration_ref}")
        except (OSError, subprocess.CalledProcessError) as error:
            rollback_errors.append(f"withdraw {integration_ref}: {error}")
        if rollback_errors:
            raise BatchError(f"{exc}; rollback failed: {'; '.join(rollback_errors)}") from exc
        raise


def close_batch(base: str, integration: str, numbers: list[str], command: list[str], check_only: bool) -> int:
    for branch in (base, integration):
        if git("check-ref-format", "--branch", branch) != branch:
            raise BatchError(f"use an explicit branch name for {branch!r}")
    if integration == base:
        raise BatchError("the integration branch must differ from the base branch")
    if git("status", "--porcelain"):
        raise BatchError("start in a clean coordinator worktree")

    slug = repo_slug()
    verify_origin(slug)
    pulls = [pull_snapshot(slug, number, base) for number in numbers]
    base_ref = f"refs/heads/{base}"
    integration_ref = f"refs/heads/{integration}"
    if git("ls-remote", "origin", integration_ref):
        raise BatchError(f"origin already has an integration branch named {integration}")
    base_commit = fetch_commit(base_ref)
    run_git("switch", "-c", integration, base_commit)
    print(f"batch: integration {integration} from {base} at {base_commit}", flush=True)
    for pull in pulls:
        fetched = fetch_commit(f"refs/pull/{pull.number}/head")
        if fetched != pull.head:
            raise BatchError(f"PR #{pull.number} moved while it was fetched")
        print(f"batch: merging PR #{pull.number} at {pull.head}", flush=True)
        run_git("merge", "--no-ff", "--no-edit", pull.head)

    tested = git("rev-parse", "HEAD")
    result = subprocess.run([shutil.which("bash") or "bash", str(CACHED_SUITE), "--", *command]).returncode
    if result:
        return result if result > 0 else 128 - result
    if git("rev-parse", "HEAD") != tested or git("status", "--porcelain"):
        raise BatchError("the integration changed during the suite")
    if check_only:
        print(f"batch: verified {tested} locally")
        return 0

    publish(slug, pulls, base, base_commit, integration, tested)
    print(f"batch: published {integration} at {tested}")
    return 0


def docs_only_patterns(agents_md: str) -> list[str] | None:
    """The `Docs only:` globs below the AGENTS.md end marker, or None when undeclared.

    A glob this program cannot interpret raises SpecPathError: it would match
    nothing, and the skip would stay off without a word.
    """
    _, marker, project = agents_md.partition(END_MARKER)
    found = DOCS_ONLY_LINE.findall(project if marker else agents_md)
    if not found:
        return None
    globs = found[-1].split()
    for glob in globs:
        validate_pattern(glob.removeprefix("!"), "AGENTS.md `Docs only:`")
    return globs


def docs_only_match(declared: list[str], changed: str) -> bool:
    """Whether one changed path matches a `Docs only:` glob and no `!` exception."""
    include = [p for p in declared if not p.startswith("!")]
    exclude = [p[1:] for p in declared if p.startswith("!")]
    return any(match_path(p, changed) for p in include) and not any(match_path(p, changed) for p in exclude)


def base_docs_only(merge_base: str) -> list[str] | None:
    """The `Docs only:` globs declared in the merge base's own AGENTS.md, or None.

    Read from the base, so a branch cannot widen the declaration for itself.
    A malformed glob raises SpecPathError.
    """
    try:
        return docs_only_patterns(git("show", f"{merge_base}:AGENTS.md"))
    except GhError:
        return None


def docs_only_skip(base: str) -> str | None:
    """Why the suite can be skipped, or None when it must run (#525).

    Every path changed since the merge base, committed or not, must match a
    `Docs only:` glob declared in the merge base's own AGENTS.md, and no
    `!`-prefixed exception. A branch that changes the declaration runs the suite.
    """
    merge_base = git("merge-base", base, "HEAD")
    declared = base_docs_only(merge_base)
    if not declared:
        return None
    current = Path(git("rev-parse", "--show-toplevel")) / "AGENTS.md"
    if not current.is_file() or docs_only_patterns(current.read_text(encoding="utf-8")) != declared:
        return None
    changed = sorted(set(
        # --no-renames: a moved file counts at both paths, so code moved under docs/ is not docs.
        git("-c", "core.quotePath=false", "diff", "--no-renames", "--name-only", merge_base).splitlines()
        + git("-c", "core.quotePath=false", "ls-files", "--others", "--exclude-standard").splitlines()
    ) - {""})
    if not changed or not all(docs_only_match(declared, f) for f in changed):
        return None
    head = git("rev-parse", "--short", "HEAD")
    dirty = " plus uncommitted changes" if git("status", "--porcelain") else ""
    return (f"suite skipped: all {len(changed)} changed path(s) in {merge_base[:7]}..{head}{dirty} "
            f"match `Docs only: {' '.join(declared)}` in {merge_base[:7]}:AGENTS.md")


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest="action", required=True)
    mode = modes.add_parser("mode", help="print the suite policy for a worker or solo session")
    mode.add_argument("phase", choices=("baseline", "wrap-up"))
    mode.add_argument("--base", help="wrap-up only: print docs-only when every change since this ref is declared docs")
    worker = modes.add_parser("worker-push", help="ensure any open worker PR is draft, then push")
    close = modes.add_parser("close", help="check the combined worker branches before publication")
    close.add_argument("--check-only", action="store_true")
    close.add_argument("base")
    close.add_argument("integration")
    close.add_argument("pulls", nargs="+")
    separator = argv.index("--") if "--" in argv else len(argv)
    args = parser.parse_args(argv[:separator])
    command = argv[separator + 1:]

    if args.action == "mode":
        if separator != len(argv):
            mode.error("takes only a phase")
        if args.base and args.phase != "wrap-up":
            mode.error("--base applies to wrap-up only")
        if args.base:
            # Scope that cannot be verified is not docs-only: say why, then use the usual policy.
            try:
                reason = docs_only_skip(args.base)
            except (GhError, OSError, SpecPathError) as exc:
                print(f"batch: docs-only not checked: {exc}", file=sys.stderr)
                reason = None
            if reason:
                print(f"batch: {reason}", file=sys.stderr)
                print("docs-only")
                return 0
        selected = {"baseline": "skip", "wrap-up": "affected"}
        print(selected[args.phase] if os.environ.get("JPLUGIN_BATCH_ID") else "full")
        return 0
    try:
        if args.action == "worker-push":
            if separator != len(argv):
                worker.error("takes no arguments")
            worker_push()
            return 0
        if not command:
            close.error("pass the full-suite command after --")
        if not all(re.fullmatch(r"[1-9][0-9]*", number) for number in args.pulls):
            close.error("use positive decimal PR numbers")
        if len(set(args.pulls)) != len(args.pulls):
            close.error("each PR must appear once")
        return close_batch(args.base, args.integration, args.pulls, command, args.check_only)
    except (BatchError, GhError, OSError, subprocess.CalledProcessError) as exc:
        print(f"batch: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
