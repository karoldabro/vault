#!/usr/bin/env bash
# SC-3 — the real hook refuses `git worktree remove` of a worktree with an uncommitted vault note,
# and lets it through once the note is committed and merged into the remote's main.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
hook="$root/scripts/staging-hook.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
git init -q --bare -b main "$tmp/origin.git"
git clone -q "$tmp/origin.git" "$tmp/repo" 2>/dev/null
cd "$tmp/repo" || exit 1
git config user.email t@t; git config user.name t
mkdir vault && echo base > vault/_moc.md && git add vault/_moc.md && git commit -qm base && git push -q origin main
git worktree add -q -b work "$tmp/wt"
echo note > "$tmp/wt/vault/note.md"
fire() { printf '{"tool_name":"Bash","cwd":"%s","tool_input":{"command":%s}}' "$tmp/repo" "$(printf '%s' "$1" | jq -Rs .)" | GATE= "$hook"; }
fire "git worktree remove $tmp/wt" 2>"$tmp/err"; s=$?
[ "$s" -eq 2 ] || { echo "  FAIL  uncommitted note: hook exited $s, expected 2"; exit 1; }
grep -q 'vault/note.md' "$tmp/err" || { echo "  FAIL  refusal does not name vault/note.md"; cat "$tmp/err"; exit 1; }
echo "  OK    refused with the uncommitted note: $(head -1 "$tmp/err")"
git -C "$tmp/wt" add vault/note.md && git -C "$tmp/wt" commit -qm note
fire "git worktree remove $tmp/wt" 2>"$tmp/err"; s=$?
[ "$s" -eq 2 ] || { echo "  FAIL  committed but unmerged: hook exited $s, expected 2"; exit 1; }
echo "  OK    refused while committed but unmerged"
git -C "$tmp/wt" push -q origin work:main && git fetch -q origin
fire "git worktree remove $tmp/wt" 2>"$tmp/err"; s=$?
[ "$s" -eq 0 ] || { echo "  FAIL  merged note: hook exited $s, expected 0"; cat "$tmp/err"; exit 1; }
git worktree remove "$tmp/wt" || exit 1
echo "  OK    passed after merge, and the worktree was removed"
