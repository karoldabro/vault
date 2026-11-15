#!/usr/bin/env bash
# master-render.sh — the functions behind bin/render-master.sh. Sourced, never run on its own.
#
# Contract: commands/_shared/master-page.md owns the page structure; commands/_shared/human-plan.md
# owns escaping and the session graph. This file implements them and states none of them again.
#
# It uses these from gate.sh, lib/arch-check.sh, lib/master-check.sh, lib/goal-check.sh and
# lib/human-render.sh: GATE_VAULT_ROOT, US, die, table_header, table_rows, arch_fm_value,
# master_is_vpm, goal_field, HUMAN_AWK_LIB, HUMAN_AWK_SECTIONS, human_title_h1, human_assemble.
# The awk below is POSIX, like HUMAN_AWK_LIB.

# The page body. Input: the plan without CR. Tables arrive as files of `table_header` then `table_rows`
# lines, cells joined by US: SESSIONS, OPEN, CRITERIA. ORDER names the `pm-plan.sh order` output; GOAL
# is the goal criterion id, empty when the plan has no goal_fit: required.
MASTER_AWK='
'"$HUMAN_AWK_SECTIONS"'
cur != "" { cnt[k]++; bodyl[k, cnt[k]] = $0 }
# tfile: one table file into TV[row, col] and TC[lower column name] = col; returns the row count.
function tfile(path,   ln, n, j, c) {
    TN = 0; split("", TV); split("", TC); n = 0
    while ((getline ln < path) > 0) {
        c = split(ln, CC, US)
        if (n++ == 0) { for (j = 1; j <= c; j++) TC[tolower(CC[j])] = j; continue }
        TN++; for (j = 1; j <= c; j++) TV[TN, j] = CC[j]
    }
    close(path)
    return TN
}
function tv(r, col) { return (col in TC) ? TV[r, TC[col]] : "" }
function show(n) { NL = n; mode = "all"; colsel = "*"; secname = "brief"; skipdiag = 0; OUT = ""; shown = 0; block(); printf "%s", OUT }
function section_all(name) {
    if (!(name in secidx)) return 0
    load_sec(secidx[name]); colsel = "*"; secname = tolower(name); skipdiag = 0
    section(name, "all")
    return shown
}
# brief_load: the brief without frontmatter and its first `# ` line; `## X` becomes `### X`. NBL holds
# the body less `## Next command`, NXL that section alone.
function brief_load(path,   ln, n, fm, bf, innx, titled) {
    NB = 0; NX = 0; n = 0; fm = 0; bf = 0; innx = 0; titled = 0
    while ((getline ln < path) > 0) {
        sub(/\r$/, "", ln); n++
        if (n == 1 && ln == "---") { fm = 1; continue }
        if (fm) { if (ln == "---") fm = 0; continue }
        if (!bf && !titled && ln ~ /^# /) { titled = 1; continue }
        if (!bf && ln ~ /^## /) { innx = (tolower(trim(substr(ln, 4))) == "next command"); if (innx) continue; ln = "#" ln }
        if (ln ~ /^```/) bf = !bf
        if (innx) NXL[++NX] = ln; else NBL[++NB] = ln
    }
    close(path)
}
function cls(r) { if (r == "done") return " done"; if (r == "running") return " running"; if (index(r, "blocked") == 1) return " blocked"; return "" }
function okid(id) { return id ~ /^[A-Za-z0-9_-]+$/ }
function fact(name, v) { if (v != "") print "<dt>" esc(name) "</dt><dd>" inline(v) "</dd>" }
END {
    if (tfile(SESSIONS) == 0) exit 5
    for (r = 1; r <= TN; r++) {
        id = tv(r, "id"); if (id == "" || (id in SC)) continue
        SC[id] = tv(r, "scope"); CM[id] = tv(r, "command"); DP[id] = tv(r, "depends"); DT[id] = tv(r, "date")
        EV[id] = tv(r, "evidence"); DV[id] = tv(r, "deviation"); RP[id] = tv(r, "repo")
        gn++; gid[gn] = id; gdep[gn] = DP[id]; gscope[gn] = SC[id]
    }
    if (!section_all("Need")) section_all("Task")
    if (GOAL != "" && tfile(CRITERIA) > 0)
        for (r = 1; r <= TN; r++) if (tv(r, "id") == GOAL) print "<p class=\"goal\"><strong>Goal</strong> <code>" esc(GOAL) "</code> " inline(tv(r, "criterion")) "</p>"
    if (tfile(OPEN) > 0) {
        n = 0
        for (r = 1; r <= TN; r++) {
            s = norm(tv(r, "status"))
            if (tolower(trim(tv(r, "owner"))) != "operator" || s == "done" || s == "closed" || s == "dropped" || s == "resolved") continue
            if (!n++) { print "<h2>Needs you</h2>"; print "<ul>" }
            u = tv(r, "unblocks")
            print "<li>" inline(tv(r, "item")) ((u != "") ? " <span class=\"r\">unblocks " inline(u) "</span>" : "") "</li>"
        }
        if (n) print "</ul>"
    }
    while ((getline ln < ORDER) > 0) {
        on++; split(ln, f, "\t"); ow[on] = f[1]; oid[on] = f[2]; ost[on] = f[3]; ord[on] = f[4]; obr[on] = f[6]
    }
    close(ORDER)
    if (on > 0) {
        print "<h2>Run order</h2>"
        for (i = 1; i <= on; i++) {
            if (i == 1 || ow[i] != ow[i - 1]) { if (i > 1) print "</div>"; print "<div class=\"wave\"><span class=\"n\">Wave " esc(ow[i]) "</span>" }
            print "<a class=\"pill" cls(ord[i]) "\"" (okid(oid[i]) ? " href=\"#" oid[i] "\"" : "") ">" esc(oid[i]) " <span class=\"r\">" esc(ord[i]) "</span></a>"
        }
        print "</div>"
        OUT = ""; emit_graph(); printf "%s", OUT
        print "<h2>Sessions</h2>"
    }
    for (i = 1; i <= on; i++) {
        id = oid[i]
        print "<details class=\"card\"" (okid(id) ? " id=\"" id "\"" : "") ">"
        print "<summary><span class=\"id\">" esc(id) "</span><span class=\"scope\">" inline(SC[id]) "</span><span class=\"cmd\">" esc(CM[id]) "</span><span class=\"pill" cls(ord[i]) "\"><span class=\"r\">" esc(ord[i]) "</span></span></summary>"
        print "<div class=\"body\">"
        print "<dl class=\"facts\">"
        fact("repo", RP[id]); fact("depends", DP[id]); fact("date", DT[id]); fact("result", EV[id]); fact("deviation", DV[id])
        b = obr[i]; if (b == "-") b = ""
        if (b != "") { bn = b; sub(/.*\//, "", bn); print "<dt>brief</dt><dd><code>briefs/" esc(bn) "</code></dd>" }
        print "</dl>"
        if (b != "") {
            brief_load(b)
            if (NX > 0) { for (j = 1; j <= NX; j++) L[j] = NXL[j]; show(NX) }
            if (ost[i] != "done" && NB > 0) {
                print "<details class=\"brief\"><summary>Brief</summary>"
                for (j = 1; j <= NB; j++) L[j] = NBL[j]; show(NB)
                print "</details>"
            }
        }
        print "</div>"
        print "</details>"
    }
    section_all("Success criteria")
}
'

# master_record <plan> <value>: write the value into human_plan, then make sure the plan's folder holds
# a .gitattributes line `*.human.html merge=union`. Rule: commands/_shared/human-plan.md `## Publish`.
master_record() {
    local plan=$1 val=$2 ga page
    page=$(basename "${plan%.md}.human.html")
    [[ $val =~ ^https://claude\.ai/artifact/[A-Za-z0-9]+$ ]] || [ "$val" = "file:$page" ] ||
        die "--record takes https://claude.ai/artifact/<id> or file:$page, got '$val'"
    frontmatter_put "$plan" human_plan "$val" || die "$plan has no frontmatter"
    ga="$(dirname "$plan")/.gitattributes"
    grep -qxF '*.human.html merge=union' "$ga" 2>/dev/null || printf '*.human.html merge=union\n' >> "$ga"
    printf 'page: recorded %s in %s\n' "$val" "$plan"
}

# master_render <plan> <stdout 0|1>
master_render() {
    local plan=$1 to_stdout=$2 tmp raw dir goal="" rc=0 t
    { [ -f "$plan" ] && [ -r "$plan" ]; } || die "cannot read: $plan"
    [ -r "$GATE_VAULT_ROOT/templates/master-page.html" ] || die "missing: templates/master-page.html"
    MASTER_RENDER_TMP=$(mktemp -d)
    tmp=$MASTER_RENDER_TMP
    trap 'rm -rf "$MASTER_RENDER_TMP"' EXIT
    raw="$tmp/plan.md"
    tr -d '\r' < "$plan" > "$raw"
    master_is_vpm "$raw" || die "$plan is no /v-pm master; commands/_shared/master-page.md lists which plans are"
    # pm-plan.sh reads a CR-free copy; the briefs link keeps brief_of finding them beside it.
    dir=$(cd "$(dirname "$plan")" && pwd)
    [ ! -d "$dir/briefs" ] || ln -s "$dir/briefs" "$tmp/briefs"
    "$GATE_VAULT_ROOT/bin/pm-plan.sh" order "$raw" > "$tmp/order.tsv" 2> "$tmp/err" ||
        die "pm-plan.sh order refused $plan: $(head -n 1 "$tmp/err")"
    for t in Sessions:sessions 'Open & deferred:open' 'Success criteria:criteria'; do
        { table_header "$raw" "## ${t%%:*}"; table_rows "$raw" "## ${t%%:*}"; } > "$tmp/${t##*:}.tsv" || true
    done
    [ "$(arch_fm_value "$raw" goal_fit)" != required ] || goal=$(goal_field "$raw" goal value)

    human_title_h1 "$raw" "$plan" "$tmp"
    printf '%s\n%s\n' "$HUMAN_AWK_LIB" "$MASTER_AWK" > "$tmp/master.awk"
    awk -v US="$US" -v ORDER="$tmp/order.tsv" -v SESSIONS="$tmp/sessions.tsv" -v OPEN="$tmp/open.tsv" \
        -v CRITERIA="$tmp/criteria.tsv" -v GOAL="$goal" -f "$tmp/master.awk" "$raw" >> "$tmp/body.html" || rc=$?
    [ "$rc" -ne 5 ] || die "$plan has an empty ## Sessions table"
    [ "$rc" -eq 0 ] || die "the renderer failed on $plan"
    printf '%s\n' "$(basename "$plan")" > "$tmp/footer.txt"
    printf '%s\n%s\n' "$HUMAN_AWK_LIB" '{ print "<p class=\"source\">Full plan: <code>" esc($0) "</code> · briefs: <code>briefs/</code></p>" }' > "$tmp/footer.awk"
    awk -f "$tmp/footer.awk" "$tmp/footer.txt" >> "$tmp/body.html"
    human_assemble "$tmp" "$GATE_VAULT_ROOT/templates/master-page.html" "$plan" "$to_stdout"
}
