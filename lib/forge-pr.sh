#!/usr/bin/env bash
# forge-pr.sh — find, open and read pull requests on GitHub (gh) and Bitbucket Cloud (REST).
# Sourced by bin/deliver.sh, never run on its own. Uses vault_key (lib/arch-check.sh).
#
# Contract: vault/plans/2026-11-15-1253-master-close-delivery.md `## Decisions`, the forge and token
# rows. Call forge_pr_origin first; it sets FP_PLATFORM, FP_HOST and FP_PATH from origin's URL.
# Returns: 0 done, 1 forge error or unsupported forge, 2 token refused.

# shellcheck source=forge-detect.sh
. "$(dirname "${BASH_SOURCE[0]}")/forge-detect.sh"

fp_say() { printf 'forge: %s\n' "$*" >&2; }
FP_API=https://api.bitbucket.org/2.0

forge_pr_origin() {
    local url detected
    url=$(git -C "$1" config --get remote.origin.url 2>/dev/null) || { fp_say "the repo has no origin"; return 1; }
    detected=$(forge_detect "$url") || { fp_say "origin is not a forge URL"; return 1; }
    IFS=$'\t' read -r FP_PLATFORM FP_HOST FP_PATH <<<"$detected"
    forge_validate_host "$FP_HOST" || { fp_say "origin host '$FP_HOST' is refused"; return 1; }
    case "$FP_PLATFORM" in
        github) ;;
        bitbucket-cloud) [[ $FP_PATH =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] || { fp_say "origin path '$FP_PATH' is refused"; return 1; } ;;
        *) fp_say "$FP_PLATFORM is not supported"; return 1 ;;
    esac
}

# forge_pr_token_check: GitHub needs gh; Bitbucket needs a token file that passes every rule.
forge_pr_token_check() {
    local cfg key val keys f owner mode
    if [ "$FP_PLATFORM" = github ]; then
        command -v gh >/dev/null 2>&1 || { fp_say "gh is not installed"; return 2; }
        gh auth status --hostname "$FP_HOST" >/dev/null 2>&1 || { fp_say "gh is not logged in to $FP_HOST"; return 2; }
        return 0
    fi
    [ "$FP_HOST" = bitbucket.org ] || { fp_say "token refused: host is not bitbucket.org"; return 2; }
    case "${HOME:-}" in ""|/) fp_say "token refused: HOME is empty or /"; return 2 ;; esac
    cfg="$HOME/vault/_global/config.md"; key="pr_token.$FP_HOST/${FP_PATH%%/*}"
    val=$(vault_key "$cfg" "$key") || { fp_say "token refused: $cfg has no $key"; return 2; }
    case "$val" in "~/"*) val="$HOME/${val#\~/}" ;; esac
    [ ! -L "$HOME/.keys" ] || { fp_say "token refused: $HOME/.keys is a symlink"; return 2; }
    keys=$(realpath -e "$HOME/.keys" 2>/dev/null) || { fp_say "token refused: $HOME/.keys does not exist"; return 2; }
    f=$(realpath -e "$val" 2>/dev/null) || { fp_say "token refused: the file $key names does not exist"; return 2; }
    case "$f" in "$keys"/*) ;; *) fp_say "token refused: the file is not under $HOME/.keys/"; return 2 ;; esac
    [ -f "$f" ] || { fp_say "token refused: the file is not a regular file"; return 2; }
    read -r owner mode < <(stat -c '%u %a' "$f")
    [ "$owner" = "$(id -u)" ] || { fp_say "token refused: the file is not owned by you"; return 2; }
    case "$mode" in 400|600) ;; *) fp_say "token refused: the file mode is $mode, not 400 or 600"; return 2 ;; esac
    [ "$(awk 'END { print NR }' "$f")" = 1 ] || { fp_say "token refused: the file is not one line"; return 2; }
    grep -qE '^[A-Za-z0-9._~+/=-]+$' "$f" || { fp_say "token refused: the token holds a character outside A-Z a-z 0-9 . _ ~ + / = -"; return 2; }
    FP_TOKEN_FILE=$f
}

# fp_curl <curl args...>: one Bitbucket call. The token goes from its file into curl's config on stdin
# and never into a shell variable or an argument. Prints the body, then the HTTP status on its own line.
fp_curl() {
    ( set +x
      { printf 'header = "Authorization: Bearer '; tr -d '\n' <"$FP_TOKEN_FILE"; printf '"\n'; } |
          curl -q --config - --globoff --proto =https --silent --show-error --write-out '\n%{http_code}' "$@" 2>/dev/null ) || return 1
}

# fp_bb <what> <curl args...>: a Bitbucket call that must answer 2xx; prints the body.
fp_bb() {
    local what=$1 out code; shift
    out=$(fp_curl "$@") || { fp_say "Bitbucket did not answer while $what"; return 1; }
    code=${out##*$'\n'}
    case "$code" in 2??) printf '%s' "${out%$'\n'*}" ;; *) fp_say "HTTP $code from Bitbucket while $what"; return 1 ;; esac
}

fp_bbq() { local v=${1//\\/\\\\}; printf '%s' "${v//\"/\\\"}"; }

# fp_bb_query <source> <target> <extra BBQL>: the first matching pull request, as compact JSON.
fp_bb_query() {
    local q d body hit
    for d in false true; do
        q="source.branch.name=\"$(fp_bbq "$1")\" AND destination.branch.name=\"$(fp_bbq "$2")\" AND draft=$d${3:+ AND $3}"
        body=$(fp_bb "finding a pull request" --get "$FP_API/repositories/$FP_PATH/pullrequests" \
            --data-urlencode "q=$q" --data-urlencode "sort=-updated_on" --data-urlencode "state=OPEN" \
            --data-urlencode "state=MERGED" --data-urlencode "state=DECLINED") || return 1
        hit=$(jq -c '.values[0] // empty' <<<"$body") || return 1
        [ -z "$hit" ] || { printf '%s' "$hit"; return 0; }
    done
}

# forge_pr_find <source> <target>: `<url> TAB <title>` of the open pull request, or nothing.
forge_pr_find() {
    local hit
    if [ "$FP_PLATFORM" = github ]; then
        gh pr list --repo "$FP_HOST/$FP_PATH" --head "$1" --base "$2" --state open \
            --json url,title --jq '.[0] // empty | "\(.url)\t\(.title)"'
        return
    fi
    hit=$(fp_bb_query "$1" "$2" 'state="OPEN"') || return 1
    [ -z "$hit" ] || jq -r '"\(.links.html.href)\t\(.title)"' <<<"$hit"
}

# forge_pr_open <source> <target> <title> <description file> <draft 0|1>: prints the new url.
forge_pr_open() {
    local body tmp draft=()
    if [ "$FP_PLATFORM" = github ]; then
        [ "$5" != 1 ] || draft=(--draft)
        gh pr create --repo "$FP_HOST/$FP_PATH" --head "$1" --base "$2" --title "$3" --body-file "$4" ${draft[@]+"${draft[@]}"}
        return
    fi
    tmp=$(mktemp)
    jq -n --arg s "$1" --arg t "$2" --arg title "$3" --rawfile d "$4" --arg dr "$5" \
        '{title: $title, description: $d, source: {branch: {name: $s}}, destination: {branch: {name: $t}}, draft: ($dr == "1")}' >"$tmp"
    body=$(fp_bb "opening a pull request" --request POST --header 'Content-Type: application/json' \
        --data-binary "@$tmp" "$FP_API/repositories/$FP_PATH/pullrequests") || { rm -f "$tmp"; return 1; }
    rm -f "$tmp"
    jq -r '.links.html.href' <<<"$body"
}

# forge_pr_state <source> <target>: open, merged, declined or none.
forge_pr_state() {
    local s hit
    if [ "$FP_PLATFORM" = github ]; then
        s=$(gh pr list --repo "$FP_HOST/$FP_PATH" --head "$1" --base "$2" --state all --json state --jq '.[0].state // ""') || return 1
    else
        hit=$(fp_bb_query "$1" "$2" "") || return 1
        [ -n "$hit" ] || { echo none; return 0; }
        s=$(jq -r '.state // ""' <<<"$hit")
    fi
    case "$s" in OPEN) echo open ;; MERGED) echo merged ;; CLOSED|DECLINED|SUPERSEDED) echo declined ;; *) echo none ;; esac
}
