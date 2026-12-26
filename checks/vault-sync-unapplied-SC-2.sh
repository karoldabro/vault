#!/usr/bin/env bash
# SC-2 of vault/plans/2026-12-26-1748-vault-sync-unapplied-edits.md — the real script on two real clones:
# the pull reports the edits it could not put back, and the next push publishes no conflict markers.
# Exit 0 met, 1 not met, 2 cannot read the question.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
sync="$root/bin/vault-sync.sh"
[ -x "$sync" ] || { echo "bin/vault-sync.sh is missing"; exit 2; }
fail() { printf '%s\n' "$*"; exit 1; }

tmp=$(mktemp -d) || exit 2
trap 'rm -rf "${tmp:?}"' EXIT
export GIT_AUTHOR_NAME=check GIT_AUTHOR_EMAIL=check@local GIT_COMMITTER_NAME=check GIT_COMMITTER_EMAIL=check@local
{
    git init --quiet --bare --initial-branch=main "$tmp/remote.git" &&
    git clone --quiet "$tmp/remote.git" "$tmp/a" &&
    git -C "$tmp/a" checkout --quiet -B main &&
    echo one > "$tmp/a/note.md" &&
    git -C "$tmp/a" add note.md && git -C "$tmp/a" commit --quiet -m init &&
    git -C "$tmp/a" push --quiet -u origin main &&
    git clone --quiet "$tmp/remote.git" "$tmp/b" &&
    echo THEIRS > "$tmp/b/note.md" &&
    git -C "$tmp/b" add note.md && git -C "$tmp/b" commit --quiet -m theirs &&
    git -C "$tmp/b" push --quiet
} 2>/dev/null || { echo "could not build the scratch clones"; exit 2; }
echo OURS > "$tmp/a/note.md"

out=$("$sync" pull "$tmp/a" 2>&1); rc=$?
[ "$rc" -eq 1 ] || fail "pull exited $rc, wanted 1"
id=$(git -C "$tmp/a" stash list --format=%h)
[ -n "$id" ] || fail "the stash is gone"
# Git itself prints the file and the stash id, so only the script's own warning lines count.
warned=$(grep -F -- "[warn]" <<<"$out")
grep -qF -- "note.md" <<<"$warned" || fail "the warning does not name the file"
grep -qF -- "$id" <<<"$warned" || fail "the warning does not name the stash $id"

"$sync" push "$tmp/a" -m after >/dev/null 2>&1; rc=$?
[ "$rc" -eq 1 ] || fail "push exited $rc, wanted 1"
[ "$(git -C "$tmp/remote.git" show main:note.md)" = THEIRS ] || fail "the push published the conflicted file"
echo "pull exited 1 naming note.md and stash $id; push exited 1 and the remote is unchanged"
