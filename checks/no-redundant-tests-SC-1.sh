#!/usr/bin/env bash
# SC-1 of vault/plans/2026-12-29-1312-no-redundant-tests.md — the committed branch passes `make release-check` and every
# test of `make test`.
# The tests run in a plain clone: in a git worktree the container cannot see the git folder.
# One container per file, a third of the cores at a time.
# Exit 0 met, 1 not met, 2 cannot run.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root" || exit 2
command -v docker >/dev/null 2>&1 || { echo "docker is missing, so the suite cannot run"; exit 2; }
make --no-print-directory release-check || exit 1

tmp=$(mktemp -d) || exit 2
trap 'rm -rf "$tmp"' EXIT
head=$(git rev-parse HEAD) || exit 2
{ git clone -q --no-hardlinks "$root" "$tmp/clone" && cd "$tmp/clone" && git checkout -q "$head"; } 2>/dev/null \
    || { echo "the branch cannot be cloned"; exit 2; }
jobs=$(( $(nproc) / 3 )); [ "$jobs" -ge 1 ] || jobs=1
# make test runs these two folders
find tests/unit tests/integration -name '*.bats' | sort | xargs -P "$jobs" -I{} \
    sh -c 'o="$2/$(echo "$1" | tr / _).tap"; ./tests/run.sh "$1" > "$o" 2>&1 || echo "$1" >> "$2/failed"' _ {} "$tmp"
if [ -s "$tmp/failed" ]; then
    echo "these files fail:"; sort "$tmp/failed"; grep -hE '^not ok ' "$tmp"/*.tap
    exit 1
fi
echo "$(cat "$tmp"/*.tap | grep -cE '^ok ') tests in $(ls "$tmp"/*.tap | wc -l) files pass"
