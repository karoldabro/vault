#!/usr/bin/env bash
# PreToolUse hook: refuse a git staging command that sweeps files the session did not name.
#
# `git add -A`, `git add .` and `git add --all` stage whatever is in the tree — a credential someone
# dropped, a generated file, or another session's work in progress. This session committed another
# session's file twice in one afternoon that way, four hours after writing the rule against it. The
# rule was prose, and prose is what failed.
#
# `git commit -a`, `git commit -am` and a pathspec-less `git commit` reach the same outcome through a
# different verb: every tracked edit in the tree, whoever made it, lands in a commit this session did
# not write. `git commit --amend` and `git reset --hard` go further and destroy work already
# committed. An unattended campaign agent runs all of these.
#
# A PreToolUse hook denies before the permission check and holds even when permission prompting is
# off, which is the only layer that blocks rather than reminds.
#
# What passes: `git add <path> [<path>...]` and `git commit <path> [<path>...]`, naming each file,
# plus `git reset` in any mode that keeps the working tree.
#
# Removal: `git worktree remove`, `git branch -D` (or `-d`, `--delete`) and `rm -r` of a worktree are
# refused while `bin/vault-unmerged.sh` lists vault notes there that no base branch holds. An in-repo
# vault note is a git file, so removing its worktree deletes it and deleting its branch orphans it.
#
# Off: GATE=off

set -uo pipefail

SELF="$(readlink -f "${BASH_SOURCE[0]}")"
COMMON="$(dirname "$SELF")/../lib/hook-common.sh"
[ -r "$COMMON" ] || exit 0
# shellcheck source=../lib/hook-common.sh
. "$COMMON"

hook_off GATE && exit 0

payload="$(cat)"
tool="$(hook_json_field "$payload" '.tool_name // empty')"
[ "$tool" = "Bash" ] || exit 0

cmd="$(hook_json_field "$payload" '.tool_input.command // empty')"
[ -n "$cmd" ] || exit 0
cwd="$(hook_json_field "$payload" '.cwd // empty')"
[ -d "$cwd" ] || cwd="$PWD"
UNMERGED="$(dirname "$SELF")/../bin/vault-unmerged.sh"

# Match a git add carrying -A, --all, or a bare dot. `git add -- ./file` names a file and passes.
if printf '%s' "$cmd" | grep -qE '(^|[;&|]|\s)git\s+add\s+([^;&|]*\s)?(-A|--all|-[A-Za-z]*A[A-Za-z]*)(\s|$)' \
   || printf '%s' "$cmd" | grep -qE '(^|[;&|]|\s)git\s+add\s+\.(\s|$)'; then
    {
        printf 'Refused: this stages files you did not name.\n\n'
        printf '  %s\n\n' "$cmd"
        printf 'A directory-wide add sweeps in whatever is in the tree — a credential, a generated\n'
        printf 'file, or another session working in the same repo right now. Name each file:\n\n'
        printf '  git add path/one path/two\n\n'
        printf 'Run `git status --short` first if you need the list.\n'
    } >&2
    exit 2
fi

# --- git commit / git reset ---------------------------------------------------------------------
# Walk each simple command separately so a compound line is judged on the segment that matters.
refuse() {
    {
        printf 'Refused: this commits files you did not name.\n\n'
        printf '  %s\n\n' "$cmd"
        printf '%s\n\n' "$1"
        printf 'Name each file:\n\n'
        printf '  git commit path/one path/two -m "message"\n\n'
        printf 'Run `git status --short` first if you need the list.\n'
    } >&2
    exit 2
}

# has_pathspec <tokens after `commit`> — true when a non-flag argument survives.
has_pathspec() {
    local want_value=0 after_sep=0 t
    for t in "$@"; do
        if [ "$after_sep" -eq 1 ]; then return 0; fi
        if [ "$want_value" -eq 1 ]; then want_value=0; continue; fi
        case "$t" in
            --) after_sep=1 ;;
            -m|--message|-F|--file|-c|-C|--reuse-message|--reedit-message|--author|--date|-S|--gpg-sign)
                want_value=1 ;;
            -*) ;;
            *) return 0 ;;
        esac
    done
    return 1
}


# --- removal of a worktree or branch holding unmerged vault notes --------------------------------
# abspath <path> — the path resolved against the tracked cwd, `~` expanded.
abspath() {
    local p=$1
    case "$p" in "~") p=$HOME ;; "~/"*) p="$HOME/${p#\~/}" ;; esac
    case "$p" in /*) ;; *) p="$cwd/$p" ;; esac
    printf '%s' "${p%/}"
}

refuse_removal() {
    {
        printf 'Refused: this removes vault notes that are on no base branch.\n\n'
        printf '  %s\n\n' "$cmd"
        printf '%s holds:\n\n' "$1"
        printf '%s\n' "$2" | sed 's/^/  /'
        printf '\nAn in-repo vault note is a git file: removing its worktree deletes it, and deleting its\n'
        printf 'branch orphans it. Commit the notes, push the branch (`git push -u origin <branch>`), open a\n'
        printf 'pull request to the base branch, and remove it after the pull request merges.\n'
    } >&2
    exit 2
}

# check_tree <path> — refuse when the worktree at <path>, or one directly inside it, holds unmerged notes.
check_tree() {
    local d out sub
    d=$(abspath "$1")
    [ -x "$UNMERGED" ] && [ -d "$d" ] || return 0
    for sub in "$d" "$d"/*/; do
        sub=${sub%/}
        [ -e "$sub/.git" ] || continue
        out=$("$UNMERGED" "$sub" 2>/dev/null)
        [ $? -eq 1 ] && refuse_removal "$sub" "$out"
    done
    return 0
}

# check_branch <repo dir> <branch> — refuse when the branch, or the worktree that has it out, holds unmerged notes.
check_branch() {
    local repo=$1 name=$2 wt out
    [ -x "$UNMERGED" ] || return 0
    git -C "$repo" rev-parse -q --verify "refs/heads/$name" >/dev/null 2>&1 || return 0
    wt=$(git -C "$repo" worktree list --porcelain 2>/dev/null | awk -v b="branch refs/heads/$name" '/^worktree /{w=substr($0,10)} $0==b{print w; exit}')
    if [ -n "$wt" ]; then out=$("$UNMERGED" "$wt" 2>/dev/null)
    else out=$("$UNMERGED" --ref "$name" "$repo" 2>/dev/null)
    fi
    [ $? -eq 1 ] && refuse_removal "${wt:-branch $name}" "$out"
    return 0
}

judge_removal() {
    local repo="$cwd" t sub="" force=0 del=0 recursive=0
    case "$1" in
        cd)
            [ -n "${2:-}" ] && [ -d "$(abspath "$2")" ] && cwd=$(abspath "$2")
            return 0 ;;
        rm)
            shift
            for t in "$@"; do case "$t" in --) ;; --recursive) recursive=1 ;; --*) ;; -*[rR]*) recursive=1 ;; esac; done
            [ "$recursive" -eq 1 ] || return 0
            for t in "$@"; do case "$t" in -*) ;; *) check_tree "$t" ;; esac; done
            return 0 ;;
        git) shift ;;
        *) return 0 ;;
    esac
    while [ $# -gt 0 ]; do
        case "$1" in
            -C) repo=$(abspath "${2:-.}"); shift 2 ;;
            -c) shift 2 ;;
            -*) shift ;;
            *) sub=$1; shift; break ;;
        esac
    done
    if [ "$sub" = worktree ] && [ "${1:-}" = remove ]; then
        shift
        for t in "$@"; do case "$t" in -*) ;; *) cwd_save=$cwd; cwd=$repo; check_tree "$t"; cwd=$cwd_save ;; esac; done
    elif [ "$sub" = branch ]; then
        for t in "$@"; do case "$t" in -D) del=1 ;; -d|--delete) del=1 ;; -f|--force) force=1 ;; -*) ;; esac; done
        [ "$del" -eq 1 ] || return 0
        for t in "$@"; do case "$t" in -*) ;; *) check_branch "$repo" "$t" ;; esac; done
    fi
    return 0
}

while IFS= read -r seg || [ -n "$seg" ]; do
    # A segment that does not start with `git` is not ours, and `set --` on a leading dash would
    # read it as options rather than arguments.
    # shellcheck disable=SC2086
    case "$seg" in cd\ *|rm\ *|git\ *) set -f; set -- $seg; set +f; judge_removal "$@" ;; esac
    case "$seg" in git\ *) ;; *) continue ;; esac
    # shellcheck disable=SC2086
    set -- $seg

    if [ "${2:-}" = "commit" ]; then
        shift 2
        for t in "$@"; do
            # A short bundle is `-am`; `--author` is a long option and carries no staging effect,
            # so long options are matched by name and never by the letters inside them.
            case "$t" in
                --amend)
                    refuse 'Amending rewrites a commit someone else may already hold. Make a new commit instead.' ;;
                --all)
                    refuse 'The --all flag stages every tracked change in the tree, including edits another session is making right now.' ;;
                --*) ;;
                -*a*)
                    refuse 'The -a flag stages every tracked change in the tree, including edits another session is making right now.' ;;
            esac
        done
        has_pathspec "$@" ||             refuse 'A commit with no pathspec takes whatever is already staged, which may be another session'"'"'s work.'
    fi

    if [ "${2:-}" = "reset" ]; then
        for t in "$@"; do
            [ "$t" = "--hard" ] || continue
            {
                printf 'Refused: this destroys uncommitted work.\n\n'
                printf '  %s\n\n' "$cmd"
                printf 'A hard reset discards every uncommitted change in the tree, including work\n'
                printf 'another session has not saved. Use `git reset --soft` or `git restore <path>`.\n'
            } >&2
            exit 2
        done
    fi
done < <(printf '%s\n' "$cmd" | tr ';&|' '\n\n\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')

exit 0
