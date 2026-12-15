#!/usr/bin/env bash
# vault-unmerged.sh — list the in-repo vault notes that would be lost if a worktree or branch went away.
#
# A vault note inside a code repo is a git file. Removing a worktree deletes its uncommitted notes, and
# deleting an unmerged branch orphans its committed ones. This prints every such file so a caller can
# refuse the removal (scripts/staging-hook.sh), finish a capture (commands/v-capture.md Step 5), or
# push the notes somewhere safe first (agent-control vault_rescue.py).
#
# Usage:  bin/vault-unmerged.sh [--pushed] <worktree>
#         bin/vault-unmerged.sh --ref <branch> <repo>
#
#   <worktree>   checks uncommitted files under vault/ and vault/ commits on HEAD.
#   --ref        checks only the commits of <branch>, for a branch that is about to be deleted.
#   --pushed     also accepts committed notes when a remote branch holds HEAD and that branch has an
#                open pull request (`gh pr list`). Uncommitted notes still fail.
#
# A committed file counts as merged when its content at the tip equals that path on a base branch, so
# a squash-merged note passes. Base branches: $VAULT_UNMERGED_BASES, default origin/development
# origin/main origin/master; with none of them present, any remote-tracking branch counts.
#
# Output: one line per file on stdout, `uncommitted <path>` or `unmerged <path>`, then with --pushed a
# `not-pushed: <reason>` line when the PR check fails.
# Exit: 0 nothing at risk · 1 files listed · 2 usage or not a git worktree

set -uo pipefail
export LC_ALL=C

usage() { echo "usage: vault-unmerged.sh [--pushed] <worktree> | --ref <branch> <repo>" >&2; exit 2; }

pushed=0 ref=""
while [ $# -gt 0 ]; do
    case "$1" in
        --pushed) pushed=1; shift ;;
        --ref) ref=${2:-}; [ -n "$ref" ] || usage; shift 2 ;;
        -h|--help) sed -n '2,25p' "$0"; exit 0 ;;
        -*) usage ;;
        *) break ;;
    esac
done
[ $# -eq 1 ] || usage
dir=$1
top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || { echo "vault-unmerged: $dir is not a git worktree" >&2; exit 2; }
g() { git -C "$top" "$@"; }

tip=HEAD
if [ -n "$ref" ]; then
    tip=$(g rev-parse -q --verify "refs/heads/$ref^{commit}" || g rev-parse -q --verify "$ref^{commit}") \
        || { echo "vault-unmerged: no branch $ref in $top" >&2; exit 2; }
fi

bases=()
for b in ${VAULT_UNMERGED_BASES:-origin/development origin/main origin/master}; do
    g rev-parse -q --verify "refs/remotes/$b^{commit}" >/dev/null && bases+=("refs/remotes/$b")
done
not=("${bases[@]/#/^}")
[ ${#bases[@]} -gt 0 ] || not=(--not --remotes)

# on_base <path> <blob> — true when some base branch holds exactly this content at this path.
on_base() {
    local b
    [ ${#bases[@]} -gt 0 ] || return 1
    for b in "${bases[@]}"; do
        [ "$(g rev-parse -q --verify "$b:$1" 2>/dev/null)" = "$2" ] && return 0
    done
    return 1
}

found=0 unc=0
if [ -z "$ref" ]; then
    while IFS= read -r -d '' entry; do
        code=${entry:0:2} path=${entry:3}
        case "$code" in *D*) continue ;; esac
        [ -f "$top/$path" ] || continue
        on_base "$path" "$(g hash-object -- "$path")" && continue
        echo "uncommitted $path"; found=1; unc=1
    done < <(g status --porcelain=v1 -z -uall --no-renames -- vault/)
fi

unmerged=0
while IFS= read -r path; do
    [ -n "$path" ] || continue
    blob=$(g rev-parse -q --verify "$tip:$path" 2>/dev/null) || continue
    on_base "$path" "$blob" && continue
    echo "unmerged $path"; found=1; unmerged=1
done < <(g log --format= --name-only "$tip" "${not[@]}" -- vault/ | sort -u)

if [ "$pushed" -eq 1 ] && [ "$unmerged" -eq 1 ]; then
    if [ "$unc" -eq 0 ]; then
        branch=$(g symbolic-ref --quiet --short HEAD || true)
        remote=$(g for-each-ref --contains "$tip" --format='%(refname:short)' refs/remotes | grep -v '/HEAD$' | head -1)
        if [ -z "$remote" ]; then echo "not-pushed: no remote branch holds $(g rev-parse --short "$tip")"
        elif ! command -v gh >/dev/null 2>&1; then echo "not-pushed: gh is missing, so the open pull request cannot be checked"
        else
            prs=$(cd "$top" && gh pr list --head "${branch:-${remote#*/}}" --state open --json number --jq 'length' 2>/dev/null)
            if [ "${prs:-0}" -gt 0 ] 2>/dev/null; then exit 0; fi
            echo "not-pushed: ${branch:-${remote#*/}} has no open pull request"
        fi
    fi
fi
exit "$found"
