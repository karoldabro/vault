#!/usr/bin/env bash
# vault-remote.sh — every project vault has git history and a remote, or it is listed here.
#
# A vault that is not a git repository has no history; one with no remote has no copy off this
# machine. `check` lists both kinds under the vault home. `attach` gives one vault a repository and a
# remote and pushes it. bin/vault-init.sh calls `attach` for every new global vault.
#
# Usage:
#   vault-remote.sh check [--vault-home <dir>]
#   vault-remote.sh attach <vault-dir> (--url <url> | --create <owner/name>) [--dry-run]
#
# check   one line per vault that lacks either: `<slug>\tno git` or `<slug>\tno remote\t<repo>`.
#         `_global` is skipped: the machine layer is local-only by design. A symlinked vault, or one
#         inside a code repo, is judged by the repo that holds its files.
# attach  git init (branch main) when the vault is not a repository yet, adds .gitignore from
#         templates/vault.gitignore when it has none, commits the vault dir, adds `origin` (from
#         --url, or a private GitHub repo that `gh repo create` makes from --create) and pushes with
#         upstream. Stages only the vault dir, never `-A` from a parent.
#
# Exit: check  — 0 every vault has both, 1 at least one is listed, 2 usage or no vault home.
#       attach — 0 pushed, 1 a git or gh step failed (the local commit is kept), 2 usage,
#                4 the vault is a subfolder of another repo, whose own remote is its backup.
#
# Environment:
#   VAULT_HOME             default: $HOME/vault
#   VAULT_SETUP_DRY_RUN=1  print every git and gh command, change nothing

set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
export VAULT_SETUP_DRY_RUN="${VAULT_SETUP_DRY_RUN:-0}"
# shellcheck source=../lib/installers.sh
. "${ROOT}/lib/installers.sh"

usage() { sed -n '2,/^set -euo/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

#------------------------------------------------------------------------------
# check
#------------------------------------------------------------------------------

# Prints the reason a vault is not backed up, or nothing when it is.
vault_gap() {
    local entry="$1" real top
    real="$(cd "$entry" && pwd -P)"
    if ! top="$(git -C "$real" rev-parse --show-toplevel 2>/dev/null)"; then
        printf 'no git'; return
    fi
    # A plain folder under the vault home only counts as its own repo. Without this, a vault home
    # that sits inside some other repo would make every vault look tracked by it.
    if [ ! -L "$entry" ] && [ "$(cd "$top" && pwd -P)" != "$real" ]; then
        printf 'no git'; return
    fi
    if [ -z "$(git -C "$top" remote)" ]; then
        printf 'no remote\t%s' "$top"
    fi
}

cmd_check() {
    local home="$1" entry slug gap listed=0
    [ -d "$home" ] || { warn "no vault home at ${home}"; return 2; }
    for entry in "$home"/*/; do
        entry="${entry%/}"
        [ -d "$entry" ] || continue
        slug="$(basename "$entry")"
        [ "$slug" = "_global" ] && continue
        gap="$(vault_gap "$entry")"
        if [ -n "$gap" ]; then
            printf '%s\t%s\n' "$slug" "$gap"
            listed=1
        fi
    done
    return "$listed"
}

#------------------------------------------------------------------------------
# attach
#------------------------------------------------------------------------------

cmd_attach() {
    local dir="$1" url="$2" create="$3" real top slug
    [ -d "$dir" ] || { warn "not a directory: ${dir}"; return 2; }
    real="$(cd "$dir" && pwd -P)"
    slug="$(basename "$real")"

    if top="$(git -C "$real" rev-parse --show-toplevel 2>/dev/null)"; then
        if [ "$(cd "$top" && pwd -P)" != "$real" ]; then
            info "${real} sits inside ${top}; that repo's remote is the vault's backup"
            return 4
        fi
    else
        run git -C "$real" init --quiet --initial-branch=main || { warn "git init failed in ${real}"; return 1; }
    fi

    if [ ! -e "${real}/.gitignore" ]; then
        run cp "${ROOT}/templates/vault.gitignore" "${real}/.gitignore"
    fi

    run git -C "$real" add -- "$real" || { warn "could not stage ${real}"; return 1; }
    if _dry || ! git -C "$real" diff --cached --quiet; then
        run git -C "$real" commit --quiet -m "chore(vault): put the ${slug} vault under git" \
            || { warn "could not commit ${real}"; return 1; }
    fi
    if ! _dry && ! git -C "$real" rev-parse -q --verify HEAD >/dev/null; then
        warn "${real} holds nothing to commit, so there is nothing to push"
        return 1
    fi

    local origin_url
    origin_url="$(git -C "$real" remote get-url origin 2>/dev/null || true)"
    if [ -n "$origin_url" ]; then
        if [ -n "$create" ] || [ "$origin_url" != "$url" ]; then
            warn "${real} already has origin ${origin_url}; remove it by hand to attach another"
            return 1
        fi
    elif [ -n "$url" ]; then
        run git -C "$real" remote add origin "$url" || { warn "could not add origin ${url}"; return 1; }
    else
        _dry || have gh || { warn "gh is not installed; create the repo by hand and pass --url"; return 1; }
        run gh repo create "$create" --private --source "$real" --remote origin \
            || { warn "gh could not create ${create}; the vault is committed locally"; return 1; }
    fi

    run git -C "$real" push --quiet -u origin HEAD \
        || { warn "could not push ${real}; the commit is safe locally, rerun attach"; return 1; }
    if _dry; then info "dry run: nothing changed in ${real}"; return 0; fi
    ok "${real} pushed to $(git -C "$real" remote get-url origin)"
}

#------------------------------------------------------------------------------
# Arguments
#------------------------------------------------------------------------------

main() {
    local sub="${1:-}" home="${VAULT_HOME:-${HOME}/vault}" dir="" url="" create=""
    shift || true
    case "$sub" in
        check)
            while [ $# -gt 0 ]; do
                case "$1" in
                    --vault-home) [ $# -ge 2 ] || { usage >&2; return 2; }; home="$2"; shift 2 ;;
                    *) usage >&2; return 2 ;;
                esac
            done
            cmd_check "$home" ;;
        attach)
            while [ $# -gt 0 ]; do
                case "$1" in
                    --url)     [ $# -ge 2 ] || { usage >&2; return 2; }; url="$2"; shift 2 ;;
                    --create)  [ $# -ge 2 ] || { usage >&2; return 2; }; create="$2"; shift 2 ;;
                    --dry-run) VAULT_SETUP_DRY_RUN=1; shift ;;
                    -*)        usage >&2; return 2 ;;
                    *)         [ -z "$dir" ] || { usage >&2; return 2; }; dir="$1"; shift ;;
                esac
            done
            if [ -z "$dir" ] || { [ -z "$url" ] && [ -z "$create" ]; } || { [ -n "$url" ] && [ -n "$create" ]; }; then
                warn "attach needs a vault dir and exactly one of --url or --create"
                return 2
            fi
            cmd_attach "$dir" "$url" "$create" ;;
        -h|--help) usage ;;
        *) usage >&2; return 2 ;;
    esac
}

main "$@"
