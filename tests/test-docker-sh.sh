#!/bin/bash
# tests/test-docker-sh.sh — tests/docker.sh runs the suite in a Linux container
# on exactly the host's working tree (committed, staged, unstaged and
# untracked), as a user that is not root, and passes the exit status through.
# Needs a Docker daemon and the image; with none it is a SKIP.
. "$(dirname "$0")/lib.sh"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE="${TEST_DOCKER_IMAGE:-python:3.12-bookworm}"

if ! docker info >/dev/null 2>&1; then
  skip "docker: no Docker daemon answers on this host"
  finish
fi

# A miniature repository: the real runner, library and container script, and
# one test file that reports what it sees from inside the container.
BOX="$(fixture_repo)"
mkdir -p "$BOX/tests"
cp "$REPO/tests/run.sh" "$REPO/tests/lib.sh" "$REPO/tests/docker.sh" "$BOX/tests/"
cat > "$BOX/tests/test-inside.sh" <<'EOF'
. "$(dirname "$0")/lib.sh"
assert_eq "Linux" "$(uname -s)" "inside: runs on Linux"
assert_true "inside: not root" -- test "$(id -u)" != 0
assert_eq "committed" "$(cat committed.txt)" "inside: the committed file is there"
assert_eq "edited" "$(cat edited.txt)" "inside: the unstaged edit is there"
assert_eq "untracked" "$(cat untracked.txt 2>/dev/null)" "inside: the untracked file is there"
assert_eq "feature" "$(git rev-parse --abbrev-ref HEAD)" "inside: the host's branch is checked out"
finish
EOF
printf 'committed\n' > "$BOX/committed.txt"
printf 'before\n' > "$BOX/edited.txt"
git -C "$BOX" checkout -q -b feature
git -C "$BOX" add -A
git -C "$BOX" commit -q -m init
printf 'edited\n' > "$BOX/edited.txt"
printf 'untracked\n' > "$BOX/untracked.txt"

docker image inspect "$IMAGE" >/dev/null 2>&1 || docker pull -q "$IMAGE" >/dev/null 2>&1 \
  || { skip "docker: the image $IMAGE cannot be pulled"; finish; }

OUT="$(cd "$BOX" && env -u TEST_IN_DOCKER bash tests/docker.sh tests/test-inside.sh </dev/null 2>&1)"; STATUS=$?
assert_eq "0" "$STATUS" "docker: a green file exits 0 [$(printf '%s' "$OUT" | grep -E 'FAIL|docker.sh:' | head -3)]"
assert_contains "$OUT" "RESULT: all 1 test files passed" "docker: the container ran the named file"
assert_eq "?? untracked.txt" "$(git -C "$BOX" status --porcelain -- untracked.txt)" \
  "docker: the host's index is untouched"

printf '%s\n' '. "$(dirname "$0")/lib.sh"' 'assert_eq a b "breaks inside"' 'finish' > "$BOX/tests/test-red.sh"
(cd "$BOX" && env -u TEST_IN_DOCKER bash tests/docker.sh tests/test-red.sh </dev/null >/dev/null 2>&1); STATUS=$?
assert_eq "1" "$STATUS" "docker: a red file's exit status passes through"

finish
