#!/usr/bin/env bash
# master-check.sh — the check behind `bin/gate.sh master`. Sourced by gate.sh, never run on its own.
#
# Contract: templates/master-plan.md owns the Sessions and Cross-session contracts tables, the
# dependency rule and the ordering rule. This file implements them and states none of them again.
#
# It uses these from gate.sh and lib/arch-check.sh: US, violations, die, table_rows, table_header,
# col_index, arch_fm_value.

# master_refuse <plan> <problem> [row]
master_refuse() {
    printf 'REFUSED master %s: %s%s\n' "$1" "$2" "${3:+ [$3]}" >&2
    violations=$((violations + 1))
}

# master_src <file>: the file without carriage returns. Each helper call reads a fresh copy, since a
# process substitution can be read once.
master_src() { tr -d '\r' < "$1"; }

# master_cols <header> <name>...: the 1-based positions of the named columns, one per line, `0` for a
# column the header lacks.
master_cols() {
    local header=$1 name idx; shift
    for name in "$@"; do idx=$(col_index "$header" "$name"); printf '%s\n' "${idx:-0}"; done
}

# master_problems <mode> <master> <session id>: run the awk program over the Sessions and contracts
# rows of <master>. Prints `problem US row` lines. Mode `table` checks the tables; mode `order`
# checks that every producer of a contract the session consumes is `done`.
master_problems() {
    local mode=$1 file=$2 me=${3:-} sh ch sr cr idx
    sh=$(table_header <(master_src "$file") '## Sessions' || true)
    ch=$(table_header <(master_src "$file") '## Cross-session contracts' || true)
    sr=$(table_rows <(master_src "$file") '## Sessions' || true)
    cr=$(table_rows <(master_src "$file") '## Cross-session contracts' || true)
    local -a s c
    while IFS= read -r idx; do s+=("$idx"); done < <(master_cols "$sh" id status depends)
    while IFS= read -r idx; do c+=("$idx"); done < <(master_cols "$ch" id contract 'produced by' 'consumed by' shape)
    awk -F "$US" -v US="$US" -v mode="$mode" -v me="$me" \
        -v si="${s[0]}" -v st="${s[1]}" -v sd="${s[2]}" -v sw="$(awk -F "$US" '{print NF}' <<<"$sh")" \
        -v ci="${c[0]}" -v cn="${c[1]}" -v cp="${c[2]}" -v cu="${c[3]}" -v csh="${c[4]}" \
        -v cw="$(awk -F "$US" '{print NF}' <<<"$ch")" '
        function e(msg, key) { if (mode == "table") print msg US key }
        function words(s, arr,   n) { gsub(/[,;]/, " ", s); return split(s, arr, " ") }
        $0 == "S" US || $0 == "C" US { next }
        $1 == "S" {
            id = $(si + 1)
            if (NF - 1 != sw) e("a Sessions row has " NF - 1 " cells and the header has " sw, id != "" ? id : "row " FNR)
            if (id == "") next
            if (id ~ /^[-: ]+$/) { e("a second table or a stray row sits under ## Sessions", id); next }
            if (id in seen) { e("session id " id " appears twice", id); next }
            seen[id] = 1; order[++n] = id; status[id] = $(st + 1); dep[id] = $(sd + 1)
            next
        }
        {
            id = $(ci + 1)
            if (NF - 1 != cw) e("a contract row has " NF - 1 " cells and the header has " cw, id != "" ? id : "row " FNR)
            if (id == "") next
            if (id ~ /^[-: ]+$/) { e("a second table or a stray row sits under ## Cross-session contracts", id); next }
            if (id in cseen) e("contract id " id " appears twice", id)
            cseen[id] = 1
            np = words($(cp + 1), P); nu = words($(cu + 1), U)
            if ($(cn + 1) == "") e(id " has an empty contract cell", id)
            if ($(csh + 1) == "") e(id " has an empty shape cell", id)
            if (np == 0) e(id " has an empty produced by cell", id)
            if (nu == 0) e(id " has an empty consumed by cell", id)
            for (i = 1; i <= np; i++) {
                if (!(P[i] in seen)) e(id " names session " P[i] " in produced by, and the Sessions table has no " P[i], id)
                for (j = 1; j <= nu; j++) pair[P[i] SUBSEP U[j]] = 1
                if (mode == "order") for (j = 1; j <= nu; j++) if (U[j] == me && P[i] != me) need[++m] = id SUBSEP P[i]
            }
            for (j = 1; j <= nu; j++) if (!(U[j] in seen)) e(id " names session " U[j] " in consumed by, and the Sessions table has no " U[j], id)
        }
        END {
            if (mode == "table") {
                for (k = 1; k <= n; k++) {
                    s = order[k]; nd = words(dep[s], D)
                    for (i = 1; i <= nd; i++) {
                        if (D[i] == s) e(s " depends on itself; drop " s " from its own depends", s)
                        else if (!(D[i] in seen)) e(s " depends on " D[i] ", and the Sessions table has no " D[i] "; write ids separated by commas or spaces, empty when none", s)
                        else if (!((D[i] SUBSEP s) in pair))
                            e(s " depends on " D[i] " and no contract row is produced by " D[i] " and consumed by " s "; add a row naming what " D[i] " hands " s " and its shape, or drop " D[i] " from depends if " s " needs nothing from " D[i], s)
                    }
                }
                exit
            }
            if (!(me in seen)) { print "the master plan has no session " me US me; exit }
            for (k = 1; k <= m; k++) {
                split(need[k], t, SUBSEP)
                if (status[t[2]] != "done")
                    print me " consumes " t[1] ", and its producer " t[2] " has status " (status[t[2]] == "" ? "empty" : status[t[2]]) ", so " t[1] " is not produced yet; mark " t[2] " done in the master plan if it shipped" US t[1]
            }
        }' <({ printf '%s\n' "$sr" | sed "s/^/S${US}/"; printf '%s\n' "$cr" | sed "s/^/C${US}/"; })
}

# master_header_check <plan> <file>: refuse a missing column in the Sessions or contracts table of
# <file>. Returns 1 when it refused.
master_header_check() {
    local plan=$1 file=$2 sh ch name
    sh=$(table_header <(master_src "$file") '## Sessions' || true)
    ch=$(table_header <(master_src "$file") '## Cross-session contracts' || true)
    for name in id status depends; do
        [ -n "$(col_index "$sh" "$name")" ] || { master_refuse "$plan" "the ## Sessions table has no $name column; a master plan records its dependencies there" "$name"; return 1; }
    done
    [ -n "$ch" ] || { master_refuse "$plan" "a master plan needs a ## Cross-session contracts table; copy it from templates/master-plan.md"; return 1; }
    for name in id contract 'produced by' 'consumed by' shape; do
        [ -n "$(col_index "$ch" "$name")" ] || { master_refuse "$plan" "the ## Cross-session contracts table has no $name column" "$name"; return 1; }
    done
}

# master_table_check <plan>: the dependency check of a master plan.
master_table_check() {
    local plan=$1 msg key
    master_header_check "$plan" "$plan" || return 0
    while IFS="$US" read -r msg key; do
        [ -n "$msg" ] && master_refuse "$plan" "$msg" "$key"
    done < <(master_problems table "$plan")
    if [ "$(arch_fm_value <(master_src "$plan") goal_fit)" = required ]; then
        master_scope_check "$plan"
    fi
    return 0
}

# The deferral phrases and the split reasons of templates/master-plan.md, which owns both lists.
MASTER_DEFER=("append rows" "for the rest" "the rest of the" "remaining cases" "remaining rows"
              "basic version" "skip for now" "wired later" "placeholder for")
MASTER_SPLIT='split:[[:space:]]*(other repo|outside wait|over limit|risk apart|gap round)'

# master_changes <plan> <id>: the number of rows in the `## Left to do` table of the session's brief.
# Prints nothing when the session has no brief.
master_changes() {
    local brief
    brief=$(compgen -G "$(dirname "$1")/briefs/$2-*.md" | head -n 1) || true
    [ -n "$brief" ] && [ -r "$brief" ] || return 0
    [ -n "$(table_header <(master_src "$brief") '## Left to do' || true)" ] || return 0
    table_rows <(master_src "$brief") '## Left to do' | awk -F "$US" '$1 != "" { n++ } END { print n + 0 }'
}

# master_limit <repo>: session_max_changes from the repo's VAULT.md, default 15.
master_limit() {
    local repo=$1 v=""
    [ -n "$repo" ] && v=$(vault_key "$repo/VAULT.md" session_max_changes 2>/dev/null || true)
    v=${v%%[[:space:]]#*}
    [[ $v =~ ^[0-9]+$ ]] && [ "$v" -gt 0 ] && { printf '%s' "$v"; return 0; }
    printf '15'
}

# master_scope_check <plan>: the [goal_fit] rules on scope cells: deferred work and session size.
master_scope_check() {
    local plan=$1 sh i_id i_st i_sc i_rp row id st sc rp low p rest tok n=0 first="" key
    local -a ids
    local -A status scope repo
    sh=$(table_header <(master_src "$plan") '## Sessions' || true)
    i_id=$(col_index "$sh" id); i_st=$(col_index "$sh" status)
    i_sc=$(col_index "$sh" scope); i_rp=$(col_index "$sh" repo)
    [ -n "$i_sc" ] || return 0
    while IFS= read -r row; do
        id=$(cell "$row" "$i_id"); [ -n "$id" ] || continue
        [[ $id =~ ^[-:\ ]+$ ]] && continue
        ids+=("$id"); status[$id]=$(cell "$row" "$i_st"); scope[$id]=$(cell "$row" "$i_sc")
        repo[$id]=""; [ -n "$i_rp" ] && repo[$id]=$(cell "$row" "$i_rp")
        repo[$id]=$(master_repo_path "$plan" "${repo[$id]}")
    done < <(table_rows <(master_src "$plan") '## Sessions')

    for id in "${ids[@]}"; do
        case "${status[$id]}" in done|dropped) continue ;; esac
        low=${scope[$id],,}
        for p in "${MASTER_DEFER[@]}"; do
            [[ $low == *"$p"* ]] || continue
            rest=${low#*"$p"}
            if master_has_owner "$id" "$rest"; then continue; fi
            master_refuse "$plan" "$id defers work with \`$p\` and names no session that owns it; add a session that owns the work and write \`for <id>\` after the phrase, or put the work in this scope" "$id"
            break
        done
    done

    # Session size: consecutive todo sessions of one repo that fit in one session.
    local -A last
    local prev a b limit
    for id in "${ids[@]}"; do
        [ "${status[$id]}" = dropped ] && continue
        key="${repo[$id]}_"; prev=${last[$key]:-}; last[$key]=$id
        [ "${status[$id]}" = todo ] && [ -n "$prev" ] && [ "${status[$prev]}" = todo ] || continue
        [[ ${scope[$id]} =~ $MASTER_SPLIT || ${scope[$prev]} =~ $MASTER_SPLIT ]] && continue
        a=$(master_changes "$plan" "$prev"); b=$(master_changes "$plan" "$id")
        { [ -n "$a" ] && [ -n "$b" ]; } || continue
        limit=$(master_limit "${repo[$id]}")
        [ $((a + b)) -le "$limit" ] || continue
        master_refuse "$plan" "$prev and $id hold $a and $b changes, $((a + b)) in all, within session_max_changes $limit; merge them into one session, or add \`split: <reason>\` to the scope of $id" "$id"
    done

    # A small plan is one session unless each later open session states why it stands apart.
    [ "$(arch_fm_value <(master_src "$plan") tier)" = small ] || return 0
    for id in "${ids[@]}"; do
        [ "${status[$id]}" = dropped ] && continue
        n=$((n + 1)); [ "$n" -eq 1 ] && continue
        [ "${status[$id]}" = done ] && continue
        [[ ${scope[$id]} =~ $MASTER_SPLIT ]] && continue
        master_refuse "$plan" "a small plan is one session, and $id states no reason to stand apart; merge it, or add \`split: <reason>\` with other repo, outside wait, over limit, risk apart or gap round" "$id"
    done
    return 0
}

# master_has_owner <id> <text>: true when <text> holds `for <s>`, `owned by <s>` or `→ <s>` naming
# another session whose status is todo or doing. Ids compare without regard to case.
master_has_owner() {
    local me=$1 text=$2 s
    for s in "${ids[@]}"; do
        [ "$s" = "$me" ] && continue
        case "${status[$s]}" in todo|doing) ;; *) continue ;; esac
        [[ $text =~ (^|[^[:alnum:]])(for|owned\ by|→)[[:space:]]+${s,,}([^[:alnum:]_-]|$) ]] && return 0
    done
    return 1
}

# master_resolve <plan> <session_of value>: print the master plan file the value names. Returns 1
# when the value lacks the form <file>#<id>, 2 when the file does not exist. The one resolver of
# session_of: `gate.sh master` and `gate.sh goal` both call it.
master_resolve() {
    local plan=$1 so=$2 file id
    file=${so%#*}; id=${so##*#}
    { [ "$file" != "$so" ] && [ -n "$file" ] && [ -n "$id" ]; } || return 1
    [[ $file == /* ]] || file="$(dirname "$plan")/$file"
    [ -f "$file" ] || return 2
    printf '%s\n' "$file"
}

# master_order_check <plan> <session_of value>: every contract the session consumes has a producer
# whose Sessions row is `done` in the master plan the value names.
master_order_check() {
    local plan=$1 so=$2 id master msg key rc=0
    id=${so##*#}
    master=$(master_resolve "$plan" "$so") || rc=$?
    case "$rc" in
        1) master_refuse "$plan" "session_of needs the form <master plan file>#<session id>" "$so"; return 0 ;;
        2) master_refuse "$plan" "session_of names a master plan that does not exist" "${so%#*}"; return 0 ;;
    esac
    [ -r "$master" ] || die "cannot read: $master"
    if ! master_is_table "$(table_header <(master_src "$master") '## Sessions' || true)"; then
        master_refuse "$plan" "session_of names a plan with no ## Sessions table" "$file"; return 0
    fi
    master_header_check "$plan" "$master" || return 0
    while IFS="$US" read -r msg key; do
        [ -n "$msg" ] && master_refuse "$plan" "$msg" "$key"
    done < <(master_problems order "$master" "$id")
    return 0
}

# master_is_table <header>: true when the section holds a table, which a bullet list does not.
master_is_table() { [ -n "$1" ]; }

# master_is_vpm <file>: true for a /v-pm master — no arch_spec, the feature-plan tag in an inline list,
# a Sessions table with at least one row.
master_is_vpm() {
    local tags
    [ -z "$(arch_fm_value "$1" arch_spec)" ] || return 1
    tags=$(arch_fm_value "$1" tags); tags=${tags#\[}; tags=${tags%\]}; tags=${tags//[[:space:]\"\']/}
    case ",$tags," in *,feature-plan,*) ;; *) return 1 ;; esac
    master_is_table "$(table_header "$1" '## Sessions' || true)" && [ -n "$(table_rows "$1" '## Sessions' | head -n 1)" ]
}

# master_page_kind <plan> [<copy without CR>]: print the page the plan gets, `master`, `human` or
# `none`. The rule is commands/_shared/master-page.md `## Which plans get a master page`. The copy, when
# given, is read instead of the plan; the page is always looked for beside the plan.
master_page_kind() {
    local plan=$1 src=${2:-$1} hp
    if [ -n "$(arch_fm_value "$src" arch_spec)" ]; then printf 'human\n'; return 0; fi
    if ! master_is_vpm "$src"; then printf 'none\n'; return 0; fi
    hp=$(arch_fm_value "$src" human_plan)
    case "$hp" in
        http://*|https://*) if human_plan_ok "$hp" "" && [ ! -f "${plan%.md}.human.html" ]; then printf 'none\n'; return 0; fi ;;
    esac
    printf 'master\n'
}

# cmd_master <plan>
cmd_master() {
    local plan=${1:-} before=$violations ran=0 so
    [ -n "$plan" ] || die "no plan given"
    [ $# -le 1 ] || die "master takes one plan"
    { [ -f "$plan" ] && [ -r "$plan" ]; } || die "cannot read: $plan"
    if master_is_table "$(table_header <(master_src "$plan") '## Sessions' || true)"; then
        ran=1; master_table_check "$plan"
    fi
    so=$(arch_fm_value <(master_src "$plan") session_of)
    if [ -n "$so" ]; then ran=1; master_order_check "$plan" "$so"; fi
    [ "$ran" -eq 1 ] || return 0
    if [ "$violations" -eq "$before" ]; then printf 'master: ok %s\n' "$plan"; fi
    return 0
}

# evidence_field <cell> <key>: the value after `<key>:` in a `; `-joined evidence cell; 1 when absent.
evidence_field() {
    local part
    while IFS= read -r part; do
        part=$(sed -E 's/^[[:space:]]+|[[:space:]]+$//g' <<<"$part")
        case "$part" in "$2:"*) part=${part#"$2:"}; printf '%s' "${part# }"; return 0 ;; esac
    done < <(tr ';' '\n' <<<"$1")
    return 1
}

# master_row <master> <id> <column>: one cell of a Sessions row; 1 when the row or the column is missing.
master_row() {
    local h ci ki row
    h=$(table_header "$1" '## Sessions' || true); [ -n "$h" ] || return 1
    ki=$(col_index "$h" id); ci=$(col_index "$h" "$3"); [ -n "$ki" ] && [ -n "$ci" ] || return 1
    while IFS= read -r row; do
        [ "$(cell "$row" "$ki")" = "$2" ] || continue
        cell "$row" "$ci"; return 0
    done < <(table_rows "$1" '## Sessions')
    return 1
}

# master_repo_path <master> <repo cell>: the cell as a path; a relative one resolves against the
# master's folder, and an empty one stays empty.
master_repo_path() {
    local rp=${2%/}
    case "$rp" in "~"/*) rp="$HOME/${rp#\~/}" ;; ""|/*) ;; *) rp="$(dirname "$1")/$rp" ;; esac
    printf '%s' "$rp"
}
