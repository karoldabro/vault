#!/usr/bin/env bash
# pr-config.sh — the one reader of a repo's delivery keys, and the one classifier of a failed merge.
# Sourced by bin/gate.sh, which bin/deliver.sh and bin/session-branch.sh source; never run on its own.
# It uses vault_key (lib/arch-check.sh).
#
# Contract: vault/plans/2026-11-15-1253-master-close-delivery.md `## Decisions`, the pr-config row.
# Returns: 0 read, 1 refused or unparsable, 7 origin unreadable. Never 2: deliver.sh keeps 2 for the token.

pr_say() { printf 'pr-config: %s\n' "$*" >&2; }

# pr_value <file> <key>: the key's value with a trailing ` # comment` removed; 1 when the key is absent.
pr_value() {
    local v
    v=$(vault_key "$1" "$2") || return 1
    v=$(sed -E 's/[[:space:]]+#.*$//' <<<"$v")
    printf '%s' "$v"
}

# pr_list <value>: one trimmed item per line from a comma-separated list.
pr_list() { tr ',' '\n' <<<"$1" | sed -E 's/^[[:space:]]+|[[:space:]]+$//g' | grep -v '^$' || true; }

pr_refname_ok() { git check-ref-format --branch "$1" >/dev/null 2>&1; }

# pr_targets_parse <value> [<branch>]: `<target> <name>` lines, in the order given. With no branch the
# name keeps `{branch}`. Refuses a pair without `=`, a repeated target, a pattern without `{branch}`, a
# pattern starting with `+` or holding `:`, and a target or name git would not accept as a branch.
pr_targets_parse() {
    local value=$1 branch=${2:-} item target pattern name probe seen=" "
    [ -n "$(pr_list "$value")" ] || { pr_say "pr_targets is empty"; return 1; }
    while IFS= read -r item; do
        case "$item" in *=*) ;; *) pr_say "pr_targets entry '$item' is not <target>=<pattern>"; return 1 ;; esac
        target=$(sed -E 's/[[:space:]]+$//' <<<"${item%%=*}")
        pattern=$(sed -E 's/^[[:space:]]+//' <<<"${item#*=}")
        case "$seen" in *" $target "*) pr_say "pr_targets names $target twice"; return 1 ;; esac
        seen+="$target "
        case "$pattern" in
            +*|*:*) pr_say "pr_targets pattern '$pattern' starts with + or holds :"; return 1 ;;
            *'{branch}'*) ;;
            *) pr_say "pr_targets pattern '$pattern' has no {branch}"; return 1 ;;
        esac
        pr_refname_ok "$target" || { pr_say "pr_targets target '$target' is not a branch name"; return 1; }
        probe=${pattern//\{branch\}/"${branch:-x}"}
        pr_refname_ok "$probe" || { pr_say "pr_targets resolves to '$probe', which is not a branch name"; return 1; }
        if [ -n "$branch" ]; then name=$probe; else name=$pattern; fi
        printf '%s %s\n' "$target" "$name"
    done < <(pr_list "$value")
}

# pr_origin_head <repo>: origin's default branch, from refs/remotes/origin/HEAD or else from the remote.
pr_origin_head() {
    local repo=$1 ref
    if ref=$(git -C "$repo" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null); then
        printf '%s' "${ref#origin/}"; return 0
    fi
    ref=$(git -C "$repo" ls-remote --symref origin HEAD 2>/dev/null | awk '$1 == "ref:" { sub("^refs/heads/", "", $2); print $2; exit }')
    [ -n "$ref" ] || return 1
    printf '%s' "$ref"
}

# pr_config_read <repo>: fetch origin and set PR_HEAD, PR_HAS (1 when origin's VAULT.md sets
# pr_targets), PR_BASE, PR_TARGETS, PR_PROTECTED, PR_SETUP and PR_DRIFT from origin/<PR_HEAD>:VAULT.md.
pr_config_read() {
    local repo=$1 tmp rc=0
    PR_HAS=0 PR_BASE="" PR_TARGETS="" PR_PROTECTED="" PR_SETUP="" PR_DRIFT=20
    git -C "$repo" fetch --quiet origin 2>/dev/null || { pr_say "cannot fetch origin in $repo"; return 7; }
    PR_HEAD=$(pr_origin_head "$repo") || { pr_say "cannot read origin's default branch in $repo"; return 7; }
    git -C "$repo" cat-file -e "origin/$PR_HEAD:VAULT.md" 2>/dev/null || return 0
    tmp=$(mktemp)
    git -C "$repo" show "origin/$PR_HEAD:VAULT.md" >"$tmp" 2>/dev/null || { rm -f "$tmp"; pr_say "cannot read origin/$PR_HEAD:VAULT.md"; return 7; }
    if PR_TARGETS=$(pr_value "$tmp" pr_targets); then
        PR_HAS=1
        PR_BASE=$(pr_value "$tmp" pr_base || printf '%s' "$PR_HEAD")
        PR_PROTECTED=$(pr_value "$tmp" pr_protected || true)
        PR_SETUP=$(pr_value "$tmp" pr_setup_command || true)
        PR_DRIFT=$(pr_value "$tmp" pr_drift_warn || printf 20)
    fi
    rm -f "$tmp"
    [ "$PR_HAS" = 1 ] || return 0
    [ "$PR_BASE" = "$PR_HEAD" ] || { pr_say "pr_base $PR_BASE differs from origin's default branch $PR_HEAD"; return 1; }
    [[ $PR_DRIFT =~ ^[0-9]+$ ]] || { pr_say "pr_drift_warn '$PR_DRIFT' is not a whole number"; return 1; }
    pr_targets_parse "$PR_TARGETS" >/dev/null || rc=1
    return "$rc"
}

# pr_protected_check <name>: 1 when <name> is the base, a target or a pr_protected name.
pr_protected_check() {
    local name=$1 t
    [ "$name" != "$PR_BASE" ] || return 1
    while IFS=' ' read -r t _; do [ "$name" != "$t" ] || return 1; done < <(pr_targets_parse "$PR_TARGETS")
    while IFS= read -r t; do [ "$name" != "$t" ] || return 1; done < <(pr_list "$PR_PROTECTED")
    return 0
}

# pr_pin_line: the three pinned keys in one comparable form, parsed and sorted.
pr_pin_line() {
    printf 'base=%s targets=%s protected=%s' "$1" \
        "$(pr_targets_parse "$2" | sort | tr '\n' ',')" "$(pr_list "$3" | sort | tr '\n' ',')"
}

# pr_merge <dir> <rev>: merge <rev> into <dir>'s branch. Returns 0 merged, 3 conflict with the unmerged
# files on stdout, 6 refused: a hook refused the merge (aborted) or git would not start it (reason on stdout).
pr_merge() {
    local out files
    out=$(git -C "$1" merge --no-ff --no-edit "$2" 2>&1) && return 0
    files=$(git -C "$1" diff --name-only --diff-filter=U)
    [ -z "$files" ] || { printf '%s\n' "$files"; return 3; }
    if git -C "$1" rev-parse -q --verify MERGE_HEAD >/dev/null; then
        git -C "$1" merge --abort; echo "a merge hook refused the merge"; return 6
    fi
    printf 'git refused to start the merge: %s\n' "$(tr '\n' ' ' <<<"$out")"; return 6
}
