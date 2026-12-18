#!/bin/bash
# tests/docker.sh — run tests/run.sh in a Linux container, on exactly this working tree.
#
#   bash tests/docker.sh [--jobs N] [file ...]   # the arguments tests/run.sh takes
#
# tests/run.sh hands itself here on Windows when a Docker daemon answers, and
# anywhere under TEST_IN_DOCKER=1. The container gets the repository's history
# as a bundle plus the uncommitted changes as a binary patch, so it tests what
# is on disk, committed or not, and the host checkout is never mounted
# writable. The suite runs as an unprivileged user: as root, every
# permission-denial check passes vacuously. TEST_JOBS, TEST_FILE_TIMEOUT,
# REQUIRE_ALL and REQUIRE_BROWSER pass through; TEST_DOCKER_IMAGE picks the
# image (default python:3.12-bookworm, CI's Python, with git).
#
# Exit status is the suite's; 2 means the container could not be set up.

set -uo pipefail

die() { printf 'tests/docker.sh: %s\n' "$1" >&2; exit 2; }

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT" || die "cannot enter $REPO_ROOT"
command -v docker >/dev/null 2>&1 || die "docker is not on PATH"
IMAGE="${TEST_DOCKER_IMAGE:-python:3.12-bookworm}"

STAGE="$(mktemp -d)"
[ -n "$STAGE" ] && [ -d "$STAGE" ] || die "mktemp -d failed"
trap 'rm -rf "$STAGE"' EXIT
chmod 755 "$STAGE" || die "cannot open $STAGE to the container user"

# The working tree as a tree object, through a copy of the index so the real
# one is never touched; the patch from HEAD to it carries every change.
index="$(git rev-parse --path-format=absolute --git-path index)" || die "not a git repository"
[ -f "$index" ] && cp -p "$index" "$STAGE/index"
GIT_INDEX_FILE="$STAGE/index" git -c core.safecrlf=false add -A 2>"$STAGE/err" \
  || die "could not stage the working tree: $(cat "$STAGE/err")"
tree="$(GIT_INDEX_FILE="$STAGE/index" git write-tree)" || die "could not write the working tree"
rm -f "$STAGE/index"
git diff --binary HEAD "$tree" > "$STAGE/worktree.patch" || die "could not diff the working tree"
git bundle create "$STAGE/repo.bundle" HEAD --branches --remotes 2>"$STAGE/err" \
  || die "could not bundle the history: $(cat "$STAGE/err")"
branch="$(git symbolic-ref --quiet --short HEAD || true)"
origin="$(git remote get-url origin 2>/dev/null || true)"

for arg in "$@"; do printf '%q ' "$arg"; done > "$STAGE/args"
cat > "$STAGE/inside.sh" <<'INSIDE'
set -uo pipefail
cd "$HOME"
git clone -q /stage/repo.bundle repo || exit 2
cd repo
git fetch -q /stage/repo.bundle 'refs/remotes/*:refs/remotes/*' 2>/dev/null || true
if [ -n "$BRANCH" ]; then git checkout -q -B "$BRANCH" || exit 2; fi
if [ -n "$ORIGIN" ]; then git remote set-url origin "$ORIGIN"; fi
if [ -s /stage/worktree.patch ]; then git apply --binary /stage/worktree.patch || exit 2; fi
eval "set -- $(cat /stage/args)"
TEST_IN_DOCKER=0 exec bash tests/run.sh "$@"
INSIDE

# Docker Desktop on Windows wants a Windows path for the mount, and Git Bash
# must not rewrite the container-side one.
mount="$STAGE"
if (cd "$STAGE" && pwd -W) >/dev/null 2>&1; then mount="$(cd "$STAGE" && pwd -W)"; fi
MSYS_NO_PATHCONV=1 docker run --rm \
  -v "$mount:/stage:ro" \
  -e BRANCH="$branch" -e ORIGIN="$origin" \
  -e TEST_JOBS -e TEST_FILE_TIMEOUT -e REQUIRE_ALL -e REQUIRE_BROWSER \
  "$IMAGE" bash -c 'useradd -m tester && exec su tester -c "bash /stage/inside.sh" -w BRANCH,ORIGIN,TEST_JOBS,TEST_FILE_TIMEOUT,REQUIRE_ALL,REQUIRE_BROWSER' \
  </dev/null
