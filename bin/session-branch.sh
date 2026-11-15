#!/usr/bin/env bash
# session-branch.sh — settle the session branch before the first edit, when origin's VAULT.md sets
# pr_targets. Keeps an unprotected branch that shares history with the base, otherwise cuts one from
# origin/<pr_base>, then merges the branch of each `done` same-repo dependency. A rerun after a
# dependency conflict concludes the merge once every file is resolved and staged.
#
# Usage:  bin/session-branch.sh <repo> <master>#<id>
#         bin/session-branch.sh <repo> --name <name>
#
# Contract: vault/plans/2026-11-15-1253-master-close-delivery.md `## Decisions`, the session-branch row;
# commands/v-work/steps/04-execute.md §4.1 acts on the exits.
# Exit: 0 settled · 1 refused · 2 unreadable · 3 dependency conflict · 7 origin unreadable

set -euo pipefail
export LC_ALL=C

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=gate.sh
. "$ROOT/bin/gate.sh"

fail() { local code=$1; shift; printf 'session-branch: %s\n' "$*" >&2; exit "$code"; }
conflict() { printf 'session-branch: conflict merging %s\n' "$1"; sed 's/^/session-branch: conflict file /' <<<"$2"; exit 3; }

repo=${1:-}; [ -n "$repo" ] && [ -d "$repo" ] || fail 2 "usage: session-branch.sh <repo> <master>#<id> | --name <name>"
repo=$(cd "$repo" && pwd)
master="" id="" name=""
case "${2:-}" in
    --name) name=${3:-}; [ -n "$name" ] || fail 2 "--name needs a branch name" ;;
    *#*)    master=${2%%#*}; id=${2##*#}; [ -r "$master" ] || fail 2 "cannot read the master $master" ;;
    *)      fail 2 "usage: session-branch.sh <repo> <master>#<id> | --name <name>" ;;
esac

rc=0; pr_config_read "$repo" || rc=$?
[ "$rc" -eq 0 ] || fail "$rc" "origin's VAULT.md cannot be used"
cur=$(git -C "$repo" symbolic-ref --quiet --short HEAD 2>/dev/null || true)
if [ "$PR_HAS" = 0 ]; then echo "session-branch: origin sets no pr_targets; kept ${cur:-the detached HEAD}"; exit 0; fi

if git -C "$repo" rev-parse -q --verify MERGE_HEAD >/dev/null; then
    [ -n "$cur" ] && pr_protected_check "$cur" || fail 1 "a merge is in progress on ${cur:-the detached HEAD}; finish or abort it first"
    files=$(git -C "$repo" diff --name-only --diff-filter=U)
    [ -z "$files" ] || conflict "a dependency" "$files"
    git -C "$repo" commit --quiet --no-edit || fail 1 "the commit hook refused the dependency merge"
fi
[ -z "$(git -C "$repo" status --porcelain --untracked-files=no)" ] || fail 1 "the worktree has uncommitted changes; commit or stash them first"

if [ -z "$name" ]; then
    brief=$(compgen -G "$(dirname "$master")/briefs/$id-*.md" | head -1 || true)
    if [ -n "$brief" ]; then name=$(basename "$brief" .md)
    else
        slug=$(frontmatter_get "$master" slug); [ -n "$slug" ] || slug=$(basename "$(dirname "$master")")
        name="$id-$slug"
    fi
fi
pr_refname_ok "$name" || fail 1 "'$name' is not a branch name"

if [ -n "$cur" ] && pr_protected_check "$cur" && git -C "$repo" merge-base "$cur" "origin/$PR_BASE" >/dev/null 2>&1; then
    act=kept; name=$cur
else
    pr_protected_check "$name" || fail 1 "the session branch name $name is protected"
    if git -C "$repo" rev-parse -q --verify "refs/heads/$name" >/dev/null; then
        git -C "$repo" switch --quiet "$name" || fail 1 "cannot switch to $name"; act=kept
    else
        git -C "$repo" switch --quiet --no-track -c "$name" "origin/$PR_BASE" || fail 1 "cannot cut $name from origin/$PR_BASE"; act=cut
    fi
fi

if [ -n "$master" ]; then
    common=$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir)
    for d in $(master_row "$master" "$id" depends | tr ',;' '  '); do
        [ "$(master_row "$master" "$d" status || true)" = done ] || continue
        r=$(master_row "$master" "$d" repo || echo -)
        case "$r" in
            -|"") ;;
            *) r=$(master_repo_path "$master" "$r")
               [ -e "$r" ] || fail 2 "dependency $d names repo $r, which does not exist"
               rc=$(git -C "$r" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || fail 2 "dependency $d names repo $r, which is no git repo"
               [ "$rc" = "$common" ] || continue ;;
        esac
        br=$(evidence_field "$(master_row "$master" "$d" evidence || true)" branch) || fail 1 "dependency $d has no branch: entry in its evidence"
        pr_refname_ok "$br" || fail 1 "dependency $d names '$br', which is not a branch name"
        lr=0; git -C "$repo" ls-remote --exit-code origin "refs/heads/$br" >/dev/null 2>&1 || lr=$?
        [ "$lr" -ne 2 ] || fail 1 "dependency $d names branch $br, which origin does not hold"
        [ "$lr" -eq 0 ] || fail 7 "cannot read origin while checking $br"
        git -C "$repo" fetch --quiet origin "refs/heads/$br" 2>/dev/null || fail 7 "cannot fetch $br"
        git -C "$repo" merge-base --is-ancestor FETCH_HEAD HEAD && continue
        mr=0; out=$(pr_merge "$repo" FETCH_HEAD) || mr=$?
        [ "$mr" -ne 3 ] || conflict "dependency $d ($br)" "$out"
        [ "$mr" -eq 0 ] || fail 1 "dependency $d ($br): $out"
        echo "session-branch: merged $d ($br)"
    done
fi
echo "session-branch: $act $name"
