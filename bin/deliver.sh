#!/usr/bin/env bash
# deliver.sh — push a session branch and open one pull request per target the repo declares.
#
# Usage:  bin/deliver.sh <repo> [<branch>] --session <session plan> [--continue <target> [--draft]]
#         bin/deliver.sh <repo> [<branch>] --plan [--record <session plan>]
#         bin/deliver.sh <repo> --where <master>#<id>
#
# Targets come from origin's VAULT.md (lib/pr-config.sh); the last line of a delivery is
# `evidence: <sha>; branch: <name>; <target> <url>; ...`, which the close writes into the master row.
# Contract: vault/plans/2026-11-15-1253-master-close-delivery.md `## Decisions`, the deliver rows.
#
# Exit: 0 delivered · 1 config, pin, protected name or collision · 2 token · 3 conflict · 4 push or
#       forge refused · 5 gated push without qg · 6 merge hook or merge refused · 7 origin unreadable

set -euo pipefail
export LC_ALL=C

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=gate.sh
. "$ROOT/bin/gate.sh"
# shellcheck source=../lib/forge-pr.sh
. "$ROOT/lib/forge-pr.sh"

fail() { local code=$1; shift; printf 'deliver: %s\n' "$*" >&2; exit "$code"; }
say() { printf 'deliver: %s\n' "$*"; }

repo=${1:-}; [ -n "$repo" ] && [ -d "$repo" ] || fail 1 "usage: deliver.sh <repo> [<branch>] --session <session plan> | --plan | --where <master>#<id>"
repo=$(cd "$repo" && pwd); shift
branch="" session="" cont="" draft=0 mode=deliver record="" where=""
while [ $# -gt 0 ]; do
    case "$1" in
        --session)  session=${2:-}; shift 2 || fail 1 "--session needs a plan" ;;
        --continue) cont=${2:-}; shift 2 || fail 1 "--continue needs a target" ;;
        --draft)    draft=1; shift ;;
        --plan)     mode=plan; shift ;;
        --record)   record=${2:-}; shift 2 || fail 1 "--record needs a plan" ;;
        --where)    mode=where; where=${2:-}; shift 2 || fail 1 "--where needs <master>#<id>" ;;
        -*)         fail 1 "unknown option: $1" ;;
        *)          branch=$1; shift ;;
    esac
done

rc=0; pr_config_read "$repo" || rc=$?
[ "$rc" -eq 0 ] || fail "$rc" "origin's VAULT.md cannot be used"
[ -n "$branch" ] || branch=$(git -C "$repo" symbolic-ref --quiet --short HEAD 2>/dev/null || true)

# ------------------------------------------------------------------------------- --plan
if [ "$mode" = plan ]; then
    # At approval the base is usually checked out; the session branch is cut later, by §4.1.
    [ -z "$branch" ] || [ "$PR_HAS" = 0 ] || pr_protected_check "$branch" || branch=""
    if [ "$PR_HAS" = 0 ]; then
        printf 'Impact: the close pushes nothing; origin/%s sets no pr_targets\n' "$PR_HEAD"; exit 0
    fi
    pairs=$(pr_targets_parse "$PR_TARGETS" "$branch") || fail 1 "pr_targets is malformed"
    printf '%s\n' "$pairs"
    if [ -n "$record" ]; then
        [ -f "$record" ] || fail 1 "cannot read the session plan $record"
        frontmatter_put "$record" pr_base "$PR_BASE" && frontmatter_put "$record" pr_targets "$PR_TARGETS" &&
            frontmatter_put "$record" pr_protected "$PR_PROTECTED" &&
            frontmatter_put "$record" pr_setup_command "$PR_SETUP" || fail 1 "the session plan $record has no frontmatter"
    else
        say unpinned
    fi
    printf 'Impact: the close pushes %s and opens pull requests into %s\n' "${branch:-the session branch}" \
        "$(cut -d' ' -f1 <<<"$pairs" | paste -sd, - | sed 's/,/, /g')"
    exit 0
fi

# ------------------------------------------------------------------------------- --where
if [ "$mode" = where ]; then
    master=${where%%#*}; id=${where##*#}
    ev=$(master_row "$master" "$id" evidence) || fail 1 "$master has no Sessions row $id"
    tip=$(evidence_field "$ev" evidence || true); [ -n "$tip" ] || { tip=${ev%%;*}; tip=${tip%% *}; }
    tip=$(git -C "$repo" rev-parse -q --verify "${tip}^{commit}" 2>/dev/null || true)
    landed() { [ -n "$tip" ] || { echo unknown; return; }; git -C "$repo" merge-base --is-ancestor "$tip" "origin/$1" 2>/dev/null && echo yes || echo no; }
    if [ "$PR_HAS" = 0 ]; then printf 'deployed: %s %s\n' "$PR_HEAD" "$(landed "$PR_HEAD")"; exit 0; fi
    br=$(evidence_field "$ev" branch || true); pr_refname_ok "${br:--}" || br=""
    forge=0; { forge_pr_origin "$repo" && forge_pr_token_check; } 2>/dev/null && forge=1
    while read -r t n; do
        r=$(landed "$t")
        if [ "$r" != yes ]; then
            if [ -n "$br" ] && [ "$forge" = 1 ] && s=$(forge_pr_state "${n//\{branch\}/"$br"}" "$t" 2>/dev/null); then
                [ "$s" != merged ] || r=yes
            else r=unknown; fi
        fi
        printf 'deployed: %s %s\n' "$t" "$r"
    done < <(pr_targets_parse "$PR_TARGETS")
    exit 0
fi

# ------------------------------------------------------------------------------- deliver
[ -n "$session" ] && [ -r "$session" ] || fail 1 "cannot read the session plan '${session}'"
sha=$(git -C "$repo" rev-parse --short=12 "${branch:-HEAD}" 2>/dev/null) || fail 1 "no branch to deliver"
if [ "$PR_HAS" = 0 ]; then printf 'evidence: %s\n' "$sha"; exit 0; fi
[ -n "$branch" ] || fail 1 "HEAD is detached; name the session branch"

fm() { frontmatter_get "$session" "$1"; }
if [ -z "$(fm pr_base)$(fm pr_targets)" ]; then fail 1 "config (unpinned): the session plan holds no pr_base or pr_targets"; fi
[ "$(pr_pin_line "$(fm pr_base)" "$(fm pr_targets)" "$(fm pr_protected)")$(fm pr_setup_command)" = \
  "$(pr_pin_line "$PR_BASE" "$PR_TARGETS" "$PR_PROTECTED")$PR_SETUP" ] || fail 1 "config: the session plan's pinned keys differ from origin/$PR_HEAD:VAULT.md"
pr_protected_check "$branch" || fail 1 "the session branch $branch is protected"
pairs=$(pr_targets_parse "$PR_TARGETS" "$branch") || fail 1 "pr_targets is malformed"
while read -r t n; do
    [ "$n" = "$branch" ] || pr_protected_check "$n" || fail 1 "target $t resolves to the protected name $n"
    git -C "$repo" rev-parse -q --verify "refs/remotes/origin/$t" >/dev/null || fail 1 "target $t is not on origin"
done <<<"$pairs"
[ -z "$cont" ] || awk -v c="$cont" '$1 == c { f = 1 } END { exit !f }' <<<"$pairs" || fail 1 "--continue names $cont, which is no target"

so=$(fm session_of); sid=${so##*#}; [ -n "$so" ] || sid=$(fm slug); [ -n "$sid" ] || fail 1 "the session plan has neither session_of nor slug"
master=${so%%#*}; scope=""; hp=""
if [ -n "$so" ] && [ -f "$master" ]; then scope=$(master_row "$master" "$sid" scope || true); hp=$(frontmatter_get "$master" human_plan); fi
vroot=$(git -C "$(dirname "$session")" rev-parse --show-toplevel 2>/dev/null || dirname "$session")
rel=$(realpath --relative-to="$vroot" "$session")

forge_pr_origin "$repo" || fail 1 "origin's forge is not supported"
trc=0; forge_pr_token_check || trc=$?; [ "$trc" -eq 0 ] || fail 2 "the forge token was refused"

gated=0; hook=$(git -C "$repo" rev-parse --path-format=absolute --git-path hooks/pre-push)
if [ -f "$hook" ] && grep -q 'vault-guard-start' "$hook"; then gated=1; fi
push() { # push <dir> <name>
    if [ "$gated" = 1 ]; then
        command -v qg >/dev/null 2>&1 || fail 5 "gated push: run 'qg run push --ref refs/heads/$2' in $repo, then 'git push origin $2' within 60 minutes"
        (cd "$1" && qg run push --ref "refs/heads/$2") >&2 || fail 4 "qg run push refused $2"
    fi
    git -C "$1" push --quiet origin "refs/heads/$2:refs/heads/$2" >&2 || fail 4 "push refused: $2"
}

case "${HOME:-}" in ""|/) fail 1 "HOME is empty or /" ;; /*) ;; *) fail 1 "HOME is not absolute" ;; esac
xdg=${XDG_STATE_HOME:-}; case "$xdg" in /) fail 1 "XDG_STATE_HOME is /" ;; /*) ;; *) xdg="" ;; esac
state="${xdg:-$HOME/.local/state}/vault/deliver"
common=$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir)
premerge=$(git -C "$repo" rev-parse --path-format=absolute --git-path hooks/pre-merge-commit)

mb=$(git -C "$repo" merge-base "$branch" "origin/$PR_BASE") || fail 1 "$branch shares no history with $PR_BASE"
declare -A found=()
while read -r t n; do
    found[$t]=$(forge_pr_find "$n" "$t") || fail 4 "the forge could not be read for $t"
    [ -z "${found[$t]}" ] || case "$(cut -f2 <<<"${found[$t]}")" in "$sid:"*) ;; *) fail 1 "collision: an open pull request from $n into $t belongs to another session" ;; esac
done <<<"$pairs"

push "$repo" "$branch"; say "branch $branch"
evidence="evidence: $sha; branch: $branch"
while read -r t n; do
    carry=$(git -C "$repo" rev-list --count "$mb" "^origin/$t")
    say "$t carries $carry commits from $PR_BASE"
    if [ "$n" != "$branch" ]; then
        wt="$state/$(basename "$(dirname "$common")")/$t/${n//\//__}"
        if [ -d "$wt" ]; then
            [ "$(git -C "$wt" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" = "$common" ] &&
                [ "$(git -C "$wt" symbolic-ref --quiet --short HEAD 2>/dev/null)" = "$n" ] || fail 1 "$wt holds another repo or branch"
        else
            mkdir -p "$(dirname "$wt")"
            from="origin/$t"; ! git -C "$repo" rev-parse -q --verify "refs/remotes/origin/$n" >/dev/null || from="origin/$n"
            git -C "$repo" worktree add --quiet -B "$n" "$wt" "$from" >&2 || fail 1 "cannot create the worktree $wt"
        fi
        unmerged() { git -C "$wt" diff --name-only --diff-filter=U; }
        conflict() { say "conflict $t $wt"; sed 's/^/deliver: conflict file /' <<<"$1"; exit 3; }
        if git -C "$wt" rev-parse -q --verify MERGE_HEAD >/dev/null; then
            [ "$cont" = "$t" ] && [ -z "$(unmerged)" ] || conflict "$(unmerged)"
            git -C "$wt" commit --quiet --no-edit >&2 || fail 6 "the commit hook refused the resolution in $wt; the merge is kept"
            git -C "$wt" merge-base --is-ancestor "$branch" HEAD || fail 3 "the resolution in $wt lost the session branch"
        elif ! git -C "$wt" merge-base --is-ancestor "$branch" HEAD; then
            if [ -f "$premerge" ] && [ -n "$PR_SETUP" ]; then (cd "$wt" && bash -c "$PR_SETUP") >&2 || say "pr_setup_command failed in $wt"; fi
            mr=0; out=$(pr_merge "$wt" "$branch") || mr=$?
            [ "$mr" -ne 3 ] || conflict "$out"
            [ "$mr" -eq 0 ] || fail 6 "merge into $n: $out"
        fi
        push "$wt" "$n"
    fi
    if [ -n "${found[$t]}" ]; then url=$(cut -f1 <<<"${found[$t]}")
    else
        desc=$(mktemp)
        { printf '%s\n\nSession plan: %s\nCommit: %s\n' "${scope:-$sid}" "$rel" "$sha"
          [ -z "$hp" ] || printf 'Plan page: %s\n' "$hp"
          [ "$carry" -le "$PR_DRIFT" ] || printf '\nThis pull request carries %s commits from %s.\n' "$carry" "$PR_BASE"; } >"$desc"
        d=0; [ "$cont" != "$t" ] || d=$draft
        url=$(forge_pr_open "$n" "$t" "$sid: $(git -C "$repo" log -1 --format=%s "$branch") ($t)" "$desc" "$d") || { rm -f "$desc"; fail 4 "the forge refused the pull request into $t"; }
        rm -f "$desc"
    fi
    [ "$n" = "$branch" ] || git -C "$repo" worktree remove "$wt" 2>/dev/null || true
    say "$t $url"; evidence+="; $t $url"
done <<<"$pairs"
printf '%s\n' "$evidence"
