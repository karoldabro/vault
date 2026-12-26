#!/usr/bin/env bash
# vault-sync.sh — keep an out-of-repo project vault in sync with its git remote.
#
# A project vault that lives outside the code repo (the global ~/vault/<slug>/ layout) is not
# covered by the code repo's commits. Without this, knowledge written by /v-capture is committed
# only when someone remembers and pushed only by hand. The lifecycle calls this script instead of
# hand-rolling git: see commands/_shared/vault-sync.md for when each subcommand fires.
#
# Usage:
#   vault-sync.sh pull <vault-dir> [--dry-run]
#   vault-sync.sh push <vault-dir> [--dry-run] [-m <subject>] [path...]
#
# `push` stages and commits only the paths given (default: the vault dir itself) — never `git add -A`
# and never `git add .` from a parent, so neither a dirty parent tree nor a file somebody else staged
# is swept into a vault commit. Paths are resolved against the vault dir and must live inside its git
# worktree.
#
# Exit codes — every one of them is non-fatal to the caller. A vault that cannot sync must never
# halt a lifecycle or block a capture:
#   0  synced (or nothing to do)
#   1  a git operation failed (conflict, rejected push, network). A conflicting rebase is aborted and
#      the autostash restored before returning. Two cases leave work for the user, and a warning
#      names the files: local edits that git could not put back after the pull stay in a stash, and
#      a file with an unresolved conflict stops every pull and push until the user resolves it.
#   2  usage error
#   3  the vault dir is not inside a git worktree — caller notes it once; `git init` is NEVER run
#      here, that is the user's call
#   4  the vault dir is a subfolder of a repo's worktree (an in-repo `vault_path: ./vault`), so
#      the code commit already covers it — caller skips silently. A vault that is the root of its
#      own repo always syncs, wherever the caller runs from.
#   5  a git repo with no upstream branch. `pull` has nothing to pull; `push` still commits locally
#      and reports that the commit did not leave the machine. Nothing is pushed to a remote this
#      script had to guess at, and no remote branch is created.
#
# Environment:
#   VAULT_SETUP_DRY_RUN=1  print every git command, change nothing   (same seam as setup.sh)

set -euo pipefail

VAULT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export VAULT_SETUP_DRY_RUN="${VAULT_SETUP_DRY_RUN:-0}"

# shellcheck source=../lib/installers.sh
. "${VAULT_ROOT}/lib/installers.sh"

readonly EXIT_OK=0
readonly EXIT_GIT_FAILED=1
readonly EXIT_USAGE=2
readonly EXIT_NOT_A_REPO=3
readonly EXIT_IN_REPO=4
readonly EXIT_NO_UPSTREAM=5

usage() {
    cat <<'EOF'
vault-sync.sh — keep an out-of-repo project vault in sync with its git remote.

  vault-sync.sh pull <vault-dir> [--dry-run]
  vault-sync.sh push <vault-dir> [--dry-run] [-m <subject>] [path...]

pull   rebase the vault onto its upstream, stashing local edits first
push   stage the given paths (default: the vault dir), commit, push to upstream

  -m <subject>  commit subject, prefixed with "docs(vault): "  (default: "sync session notes")
  --dry-run     print every git command, change nothing
  -h, --help    this text

Exit: 0 synced · 1 git failed · 2 usage · 3 not a git repo · 4 vault is in-repo · 5 no upstream.
No exit code is fatal to the caller — a vault that cannot sync never halts a lifecycle.
EOF
}

#------------------------------------------------------------------------------
# Preflight — shared by both subcommands
#------------------------------------------------------------------------------

# Echoes the vault's git toplevel. Returns EXIT_NOT_A_REPO / EXIT_IN_REPO instead of printing.
vault_toplevel() {
    local dir="$1" top

    [ -d "$dir" ] || return "$EXIT_NOT_A_REPO"
    top="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" || return "$EXIT_NOT_A_REPO"

    # The vault folder alone decides, never the caller's working directory: a vault that is the
    # root of its own repo syncs; a vault in a subfolder of a repo (`vault_path: ./vault`) rides
    # that repo's commit.
    if [ "$(cd "$dir" && pwd -P)" != "$(cd "$top" && pwd -P)" ]; then
        return "$EXIT_IN_REPO"
    fi

    printf '%s\n' "$top"
}

# A vault caught mid-rebase or mid-merge is not ours to finish.
assert_no_operation_in_progress() {
    local top="$1" git_dir
    # --absolute-git-dir so this also holds for a linked worktree, whose git dir is not $top/.git.
    git_dir="$(git -C "$top" rev-parse --absolute-git-dir)"
    if [ -d "${git_dir}/rebase-merge" ] || [ -d "${git_dir}/rebase-apply" ] \
        || [ -f "${git_dir}/MERGE_HEAD" ]; then
        warn "vault at ${top} has a rebase or merge in progress — resolve it by hand, skipping sync"
        return 1
    fi
    return 0
}

# "a<newline>b" → "a, b"
one_line() { printf '%s' "${1//$'\n'/, }"; }

# A file with conflict markers must not reach a commit. Git ends the conflict only at `git add`, so
# the warning prints that step: every session that shares the vault is refused until someone runs it.
assert_no_unresolved_conflict() {
    local top="$1" conflicted
    conflicted="$(git -C "$top" -c core.quotePath=false diff --name-only --diff-filter=U)"
    [ -n "$conflicted" ] || return 0
    warn "vault at ${top} has unresolved conflicts in: $(one_line "$conflicted")"
    warn "to end this, edit each file, run \`git -C $(printf '%q' "$top") add <file>\`, then sync again"
    return 1
}

has_upstream() {
    git -C "$1" rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1
}

# Restore the worktree after a failed rebase so the vault is never left mid-operation.
abort_rebase() {
    local top="$1"
    git -C "$top" rebase --abort >/dev/null 2>&1 || true
}

#------------------------------------------------------------------------------
# pull
#------------------------------------------------------------------------------

# Git exits 0 when it cannot put the autostash back, and it translates the message that says so. The
# sign is a new stash entry named `autostash`, a name git never translates, made from the HEAD before
# the pull. Worktrees share one stash list, so any other new entry belongs to somebody else.
report_unapplied_edits() {
    local top="$1" head_before="$2" stashes_before="$3" id parent subject short files rc=0

    while IFS=$'\t' read -r id parent subject; do
        parent="${parent%% *}"
        [ "$parent" = "$head_before" ] && [ "$subject" = autostash ] || continue
        if grep -qxF -- "$id" <<<"$stashes_before"; then continue; fi
        rc=1
        short="$(git -C "$top" rev-parse --short "$id")"
        files="$(git -C "$top" -c core.quotePath=false diff --name-only "$parent" "$id")"
        warn "local edits in the vault at ${top} were not put back after the pull; stash ${short} holds them: $(one_line "$files")"
        if assert_no_unresolved_conflict "$top"; then
            warn "none of them is in the folder now; to put them back, run \`git -C $(printf '%q' "$top") stash apply ${short}\`"
        fi
    done < <(git -C "$top" stash list --format='%H%x09%P%x09%gs')

    return "$rc"
}

cmd_pull() {
    local dir="$1" top head_before stashes_before rc=0

    top="$(vault_toplevel "$dir")" || return $?
    assert_no_operation_in_progress "$top" || return "$EXIT_GIT_FAILED"
    assert_no_unresolved_conflict "$top" || return "$EXIT_GIT_FAILED"

    if ! has_upstream "$top"; then
        info "vault at ${top} has no upstream branch — nothing to pull"
        return "$EXIT_NO_UPSTREAM"
    fi

    head_before="$(git -C "$top" rev-parse -q --verify HEAD || true)"
    stashes_before="$(git -C "$top" stash list --format=%H)"

    run git -C "$top" pull --rebase --autostash || rc=$?
    if [ "$rc" -ne 0 ]; then
        abort_rebase "$top"
        warn "could not rebase the vault at ${top} onto its upstream — continuing without it"
    fi
    report_unapplied_edits "$top" "$head_before" "$stashes_before" || rc=1
    [ "$rc" -eq 0 ] || return "$EXIT_GIT_FAILED"

    ok "vault at ${top} is up to date with its upstream"
    return "$EXIT_OK"
}

#------------------------------------------------------------------------------
# push
#------------------------------------------------------------------------------

# `git mv` and `git rm` stage a deletion, and `git add` then refuses the old path as unknown.
is_staged_deletion() {
    local top="$1" path="$2"
    [ -z "$(git -C "$top" ls-files --cached --others -- "$path")" ] \
        && ! git -C "$top" diff --cached --quiet -- "$path"
}

cmd_push() {
    local dir="$1" subject="$2"; shift 2
    local top path rc=0 staged=1
    local -a paths=("$@") to_add=() staged_files=()

    top="$(vault_toplevel "$dir")" || return $?
    assert_no_operation_in_progress "$top" || return "$EXIT_GIT_FAILED"
    assert_no_unresolved_conflict "$top" || return "$EXIT_GIT_FAILED"

    # Default to the vault dir as an explicit absolute path. Never `.` and never `-A`: an explicit
    # pathspec keeps a dirty parent (or an unrelated sibling vault) out of this commit, and gitignore
    # still excludes the local-only mounts (memory/, serena/).
    if [ "${#paths[@]}" -eq 0 ]; then
        paths=("$(cd "$dir" && pwd -P)")
    fi

    for path in "${paths[@]}"; do
        is_staged_deletion "$top" "$path" || to_add+=("$path")
    done
    if [ "${#to_add[@]}" -gt 0 ]; then
        run git -C "$top" add -- "${to_add[@]}" || {
            warn "could not stage ${#to_add[@]} path(s) in the vault at ${top}"
            return "$EXIT_GIT_FAILED"
        }
    fi

    # The commit names the staged files under the given paths: that keeps out whatever another session
    # has staged in the same vault, and git refuses a given path that holds no file. --no-renames lists
    # both names of a rename. Under dry-run nothing was staged, so the given paths stand in.
    if _dry; then
        staged_files=("${paths[@]}")
    else
        while IFS= read -r -d '' path; do
            staged_files+=("$path")
        done < <(git -C "$top" diff --cached --no-renames --name-only -z -- "${paths[@]}")
        [ "${#staged_files[@]}" -gt 0 ] || staged=0
    fi

    if [ "$staged" -eq 1 ]; then
        run git -C "$top" --literal-pathspecs commit -m "docs(vault): ${subject}" -- "${staged_files[@]}" || {
            warn "could not commit the vault at ${top}"
            return "$EXIT_GIT_FAILED"
        }
    fi

    if ! has_upstream "$top"; then
        if [ "$staged" -eq 1 ]; then
            info "committed locally — vault at ${top} has no upstream, nothing was pushed"
        fi
        return "$EXIT_NO_UPSTREAM"
    fi

    # Nothing new and nothing ahead of upstream: no push to make.
    if [ "$staged" -eq 0 ] && ! _dry \
        && [ -z "$(git -C "$top" rev-list '@{u}..HEAD' 2>/dev/null)" ]; then
        return "$EXIT_OK"
    fi

    run git -C "$top" push || rc=$?
    if [ "$rc" -ne 0 ]; then
        warn "could not push the vault at ${top} — the commit is safe locally, push it by hand"
        return "$EXIT_GIT_FAILED"
    fi

    ok "vault at ${top} pushed to its upstream"
    return "$EXIT_OK"
}

#------------------------------------------------------------------------------
# Argument parsing
#------------------------------------------------------------------------------

main() {
    local subcmd="" dir="" subject="sync session notes"
    local -a paths=()

    while [ $# -gt 0 ]; do
        case "$1" in
            pull|push)   subcmd="$1"; shift ;;
            -m)          subject="$2"; shift 2 ;;
            --dry-run)   VAULT_SETUP_DRY_RUN=1; shift ;;
            -h|--help)   usage; return "$EXIT_OK" ;;
            -*)          warn "unknown flag: $1"; usage >&2; return "$EXIT_USAGE" ;;
            *)
                if [ -z "$dir" ]; then dir="$1"; else paths+=("$1"); fi
                shift ;;
        esac
    done

    if [ -z "$subcmd" ] || [ -z "$dir" ]; then
        usage >&2
        return "$EXIT_USAGE"
    fi

    case "$subcmd" in
        pull) cmd_pull "$dir" ;;
        push) cmd_push "$dir" "$subject" "${paths[@]+"${paths[@]}"}" ;;
    esac
}

main "$@"
