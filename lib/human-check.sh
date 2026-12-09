#!/usr/bin/env bash
# human-check.sh — the check behind `bin/gate.sh human`. Sourced by gate.sh, never run on its own.
#
# Contract: commands/_shared/human-plan.md owns the gate order and the message text. This file
# implements it and states none of it again.
#
# It uses these from gate.sh, lib/arch-check.sh and lib/master-check.sh: GATE_VAULT_ROOT, violations,
# die, note, arch_fm_value, arch_fm_has, arch_cleanup, master_page_kind, vault_key.

HUMAN_TMP=""
HUMAN_PROBLEM=""

# human_config: the global config file that lists human_plan_hosts. VAULT_HOME redirects it in a test.
human_config() { printf '%s/_global/config.md' "${VAULT_HOME:-$HOME/vault}"; }

# human_host_listed <host>: true when human_plan_hosts names the host, ignoring case. The value is a
# list split on commas and spaces, with optional brackets and quotes.
human_host_listed() {
    local want v h hosts
    want=${1,,}
    v=$(vault_key "$(human_config)" human_plan_hosts) || return 1
    v=${v#[}; v=${v%]}
    read -ra hosts <<<"${v//[,\"\']/ }"
    for h in "${hosts[@]}"; do [ "${h,,}" = "$want" ] && return 0; done
    return 1
}

# human_plan_ok <value> <page name>: true when human_plan takes the value. Otherwise HUMAN_PROBLEM holds
# the refusal text. Rule: commands/_shared/human-plan.md `## Gate order` step 4.
human_plan_ok() {
    local hp=$1 name=$2 id rest host
    HUMAN_PROBLEM="human_plan must be an https://claude.ai/artifact/<id> URL, an http(s) URL on a host in human_plan_hosts, or file:<page name>"
    case "$hp" in
        https://claude.ai/artifact/*) id=${hp#https://claude.ai/artifact/}; [[ $id =~ ^[A-Za-z0-9]+$ ]] && return 0 ;;
        file:*)                       [ "${hp#file:}" = "$name" ] && return 0 ;;
        http://*|https://*)
            rest=${hp#*://}; host=${rest%%[/?#]*}
            [[ $host =~ ^[A-Za-z0-9.-]+(:[0-9]+)?$ && ! $hp =~ [[:space:]] ]] || return 1
            host=${host%%:*}
            human_host_listed "$host" && return 0
            HUMAN_PROBLEM="human_plan host $host is not listed in human_plan_hosts of $(human_config)" ;;
    esac
    return 1
}

human_cleanup() { [ -z "$HUMAN_TMP" ] || rm -rf "$HUMAN_TMP"; }

# human_refuse <plan> <problem>
human_refuse() {
    printf 'REFUSED human %s: %s\n' "$1" "$2" >&2
    violations=$((violations + 1))
}

# human_first_diff <fresh> <page>: the 1-based line where the two files first differ.
human_first_diff() {
    awk -v a="$1" -v b="$2" 'BEGIN {
        while ((getline x < a) > 0) { n++; if ((getline y < b) <= 0 || x != y) { print n; exit } }
        if ((getline y < b) > 0) print n + 1; else print n
    }'
}

# cmd_human <plan> [--repo <root>]
cmd_human() {
    local plan="" repo="" raw kind hp page name fresh n render
    while [ $# -gt 0 ]; do
        case "$1" in
            --repo) [ -z "$repo" ] || die "--repo given twice"
                    repo=${2:-}; [ -n "$repo" ] || die "--repo needs a directory"; shift 2 ;;
            -*)     die "unknown option: $1" ;;
            *)      [ -z "$plan" ] || die "human takes one plan"; plan=$1; shift ;;
        esac
    done
    [ -n "$plan" ] || die "no plan given"
    repo=${repo:-$PWD}
    [ -d "$repo" ] || die "not a directory: $repo"
    { [ -f "$plan" ] && [ -r "$plan" ]; } || die "cannot read: $plan"

    human_cleanup
    HUMAN_TMP=$(mktemp -d)
    trap 'human_cleanup; arch_cleanup' EXIT
    raw="$HUMAN_TMP/plan.raw"
    tr -d '\r' < "$plan" > "$raw"

    kind=$(master_page_kind "$plan" "$raw")
    [ "$kind" != none ] || return 0
    if [ "$kind" = master ] && ! arch_fm_has "$raw" human_plan; then
        note "$plan names no human_plan, so its master page is not checked"; return 0
    fi
    hp=$(arch_fm_value "$raw" human_plan)
    page="${plan%.md}.human.html"
    name=$(basename "$page")

    if [ -z "$hp" ]; then human_refuse "$plan" "plan names no human_plan"; return 0; fi
    if ! human_plan_ok "$hp" "$name"; then human_refuse "$plan" "$HUMAN_PROBLEM"; return 0; fi
    if [ ! -f "$page" ]; then human_refuse "$plan" "human page is missing: $page"; return 0; fi

    fresh="$HUMAN_TMP/fresh.html"
    if [ "$kind" = master ]; then render=("$GATE_VAULT_ROOT/bin/render-master.sh" "$plan" --stdout)
    else render=("$GATE_VAULT_ROOT/bin/render-human.sh" "$plan" --repo "$repo" --stdout); fi
    if ! "${render[@]}" > "$fresh" 2> "$HUMAN_TMP/err"; then
        n=$(cat "$HUMAN_TMP/err")
        die "render failed: ${n#gate: }"
    fi
    if ! cmp -s "$fresh" "$page"; then
        n=$(human_first_diff "$fresh" "$page")
        human_refuse "$plan" "human page is stale: first difference at line ${n:-1}"; return 0
    fi
    printf 'human: ok %s\n' "$page"
    return 0
}
