#!/usr/bin/env bats
# Behaviour tests for bin/render-master.sh and `bin/gate.sh human` on a /v-pm master — the page the
# operator opens through human_plan. Contracts: commands/_shared/master-page.md and
# commands/_shared/human-plan.md (## Gate order, ## Escaping).
#
# Every case copies tests/fixtures/master-page/ into a temp directory and derives one defect from it, so
# the assertion sits beside the edit. The golden page was rendered on the host and is compared here,
# inside a container whose awk is a different implementation.

load "../helpers/setup.bash"

setup() {
    export VAULT_ROOT="${VAULT_ROOT:-/code}"
    RENDER="${VAULT_ROOT}/bin/render-master.sh"
    GATE_SH="${VAULT_ROOT}/bin/gate.sh"
    PM="${VAULT_ROOT}/bin/pm-plan.sh"
    FX="${VAULT_ROOT}/tests/fixtures/master-page"
    TMP="$(mktemp -d)"
}

teardown() {
    rm -rf "${TMP}"
}

# stage [dir] — copy the fixture plan and its briefs into a temp folder, so a case may edit them.
stage() {
    local d=${1:-${TMP}/plans}
    mkdir -p "${d}"
    cp "${FX}/plan.md" "${d}/plan.md"
    cp -r "${FX}/briefs" "${d}/briefs"
    PLAN="${d}/plan.md"; PAGE="${d}/plan.human.html"
}

# absent <literal> <file> — fails the test when the file holds the text. A bare `! grep` in the middle of
# a bats test never fails it, so every negative assertion here goes through this function.
absent() { if grep -qF -- "$1" "$2"; then echo "unexpected text in $2: $1"; return 1; fi; }

render() { "${RENDER}" "${PLAN}" "$@"; }
human()  { "${GATE_SH}" human "${PLAN}" "$@"; }
kind()   { "${RENDER}" "${PLAN}" --kind; }

# variant <from> <to> <file> — one literal replacement in a file, so the defect is visible in the test.
variant() {
    local c; c=$(<"$3")
    case "${c}" in *"$1"*) ;; *) echo "variant: pattern absent from $3: $1"; return 1 ;; esac
    printf '%s\n' "${c/"$1"/"$2"}" > "$3"
}

# card <id> <page> — the lines of one session card, from its <details> to the next card or heading.
card() {
    awk -v s="<details class=\"card\" id=\"$1\">" '$0 == s { o = 1; print; next } o && (/^<details class="card"/ || /^<h2>/) { exit } o { print }' "$2"
}

# first_diff <a> <b> — the line `cmp` names as the first difference of two files.
first_diff() { cmp "$1" "$2" | sed -n 's/.*, line \([0-9][0-9]*\)$/\1/p'; }

S1_TODO='| S1 | /tmp/demo/api | export endpoint | /v-team | todo | | REQ-01 | | | |'
S1_DONE='| S1 | /tmp/demo/api | export endpoint | /v-team | done | | REQ-01 | 2026-11-14 | commit abc1234, 12 tests pass | |'
S2_TODO='| S2 | /tmp/demo/admin | export button | /v-work | todo | S1 | REQ-02 | | | |'
S2_DONE='| S2 | /tmp/demo/admin | export button | /v-work | done | S1 | REQ-02 | 2026-11-15 | commit bbb2222 | |'
S3_TODO='| S3 | /tmp/demo/docs | column list a \| b | /v-do | todo | | REQ-03 | | | |'
S3_DONE='| S3 | /tmp/demo/docs | column list a \| b | /v-do | done | | REQ-03 | 2026-11-15 | commit ccc3333 | |'

@test "MCD-T1: render writes plan.human.html beside the plan, and --stdout prints the same bytes and writes nothing" {
    stage
    run render
    [ "$status" -eq 0 ]
    [ -f "${PAGE}" ]
    render --stdout > "${TMP}/out.html"
    cmp "${TMP}/out.html" "${PAGE}"
    rm -f "${PAGE}"
    before=$(ls -A "${TMP}/plans")
    render --stdout > "${TMP}/out2.html"
    [ ! -e "${PAGE}" ]
    [ "$(ls -A "${TMP}/plans")" = "${before}" ]
    cmp "${TMP}/out.html" "${TMP}/out2.html"
}

@test "MCD-T2: waves and cards follow pm-plan.sh order, the done row shows its result and Next command but no brief, and frontmatter never shows" {
    stage; render
    want=$("${PM}" order "${PLAN}" | cut -f2 | tr '\n' ' ')
    [ "${want}" = "S1 S3 S2 " ]
    got=$(sed -n 's/^<details class="card" id="\([^"]*\)">$/\1/p' "${PAGE}" | tr '\n' ' ')
    [ "${got}" = "${want}" ]
    [ "$(grep -c '^<details class="card"' "${PAGE}")" -eq 3 ]
    waves=$(awk '/^<div class="wave">/{ w = $0; sub(/.*Wave /, "", w); sub(/<.*/, "", w) } /^<a class="pill/{ id = $0; sub(/.*href="#/, "", id); sub(/".*/, "", id); printf "%s:%s ", w, id }' "${PAGE}")
    [ "${waves}" = "1:S1 1:S3 2:S2 " ]
    grep -qxF '<a class="pill done" href="#S1">S1 <span class="r">done</span></a>' "${PAGE}"
    grep -qxF '<a class="pill" href="#S3">S3 <span class="r">runnable</span></a>' "${PAGE}"
    card S1 "${PAGE}" > "${TMP}/s1"
    grep -qxF '<dt>result</dt><dd>commit abc1234, 12 tests pass</dd>' "${TMP}/s1"
    grep -qF '/v-team /tmp/demo/plans/plan.md#S1' "${TMP}/s1"
    absent 'details class="brief"' "${TMP}/s1"
    absent 's1-body-marker' "${PAGE}"
    card S2 "${PAGE}" > "${TMP}/s2"
    awk '/^<details class="brief">/{ o = 1 } o && /s2-body-marker/{ f = 1 } /^<\/details>$/{ o = 0 } END { exit !f }' "${TMP}/s2"
    grep -qF '/v-work /tmp/demo/plans/plan.md#S2' "${TMP}/s2"
    absent '<dt>result</dt>' "${TMP}/s2"
    for t in 'process_record' 'plan.trail.md' 'tier: medium' 'slug: csv-export' 'goal_fit' 'Definition of done' 'Risks'; do absent "$t" "${PAGE}"; done
}

@test "MCD-T2b: a doing row gets a running pill, and a row whose dependency was dropped gets a blocked pill" {
    stage
    variant '| /v-work | todo | S1 |' '| /v-work | doing | S1 |' "${PLAN}"
    render
    grep -qxF '<a class="pill running" href="#S2">S2 <span class="r">running</span></a>' "${PAGE}"
    card S2 "${PAGE}" | grep -qF '<span class="pill running"><span class="r">running</span></span></summary>'

    cp "${FX}/plan.md" "${PLAN}"
    variant '| /v-team | done |' '| /v-team | dropped |' "${PLAN}"
    render
    grep -qxF '<a class="pill" href="#S1">S1 <span class="r">dropped</span></a>' "${PAGE}"
    grep -qxF '<a class="pill blocked" href="#S2">S2 <span class="r">blocked:S1</span></a>' "${PAGE}"
    card S2 "${PAGE}" | grep -qF '<span class="pill blocked"><span class="r">blocked:S1</span></span></summary>'
}

@test "MCD-T2c: a session with no brief file renders with no brief fact, no brief block and no briefs/- path" {
    stage
    rm "${TMP}/plans/briefs/S3-docs.md"
    run render < /dev/null
    [ "$status" -eq 0 ]
    absent 'briefs/-' "${PAGE}"
    card S3 "${PAGE}" > "${TMP}/s3"
    grep -qF '<span class="id">S3</span>' "${TMP}/s3"
    absent '<dt>brief</dt>' "${TMP}/s3"
    absent 'details class="brief"' "${TMP}/s3"
    card S2 "${PAGE}" | grep -qxF '<dt>brief</dt><dd><code>briefs/S2-screen.md</code></dd>'
}

@test "MCD-T2d: a plan whose ## Need is named ## Task shows that text under a Task heading" {
    stage
    variant '## Need
Admins' '## Task
Admins' "${PLAN}"
    render
    absent '<h2>Need</h2>' "${PAGE}"
    [ "$(awk '/^<h2>Task<\/h2>$/{ getline; print; exit }' "${PAGE}")" = '<p>Admins need the filtered order list outside the app.</p>' ]
}

@test "MCD-T3: same bytes across two runs, another TZ, another working directory and a relative path, and equal to expected.html" {
    stage
    render --stdout > "${TMP}/one.html"
    render --stdout > "${TMP}/two.html"
    cmp "${TMP}/one.html" "${TMP}/two.html"
    TZ=Pacific/Kiritimati render --stdout > "${TMP}/tz.html"
    cmp "${TMP}/one.html" "${TMP}/tz.html"
    (cd / && "${RENDER}" "${PLAN}" --stdout) > "${TMP}/root.html"
    cmp "${TMP}/one.html" "${TMP}/root.html"
    (cd "${TMP}/plans" && "${RENDER}" plan.md --stdout) > "${TMP}/rel.html"
    cmp "${TMP}/one.html" "${TMP}/rel.html"
    (cd "${TMP}" && "${RENDER}" plans/plan.md --stdout) > "${TMP}/rel2.html"
    cmp "${TMP}/one.html" "${TMP}/rel2.html"
    cmp "${TMP}/one.html" "${FX}/expected.html"
    "${RENDER}" "${FX}/plan.md" --stdout > "${TMP}/fx.html"
    cmp "${TMP}/fx.html" "${FX}/expected.html"
    grep -qxF '<p class="source">Full plan: <code>plan.md</code> · briefs: <code>briefs/</code></p>' "${TMP}/one.html"
    absent "${TMP}" "${TMP}/one.html"
}

@test "MCD-T4: a brief's script tag is escaped, its click line and title dropped, a ## outside a fence becomes a heading, an escaped pipe shows one pipe, and a quoted id reaches no attribute" {
    stage; render
    absent '<script' "${PAGE}"
    grep -qF '&lt;script&gt;alert(1)&lt;/script&gt;' "${PAGE}"
    absent 'click A' "${PAGE}"
    absent 'javascript:' "${PAGE}"
    grep -qF '    A["button"] --> B["download"]' "${PAGE}"
    for t in 'id: S1' 'id: S2' 'id: S3' 'type: handoff' 'slug: csv-export-S' 'plan: /tmp/demo' 'tags: [handoff]' '---' 'csv-export-S1 — handoff' 'csv-export-S2 — handoff' 'csv-export-S3 — handoff'; do absent "$t" "${PAGE}"; done
    # The one `## ` on the page is the fenced line of the S3 brief, kept verbatim inside its code block.
    [ "$(grep -c -- '## ' "${PAGE}")" -eq 1 ]
    grep -qxF '<h3>Left to do</h3>' "${PAGE}"
    grep -qF '<span class="scope">column list a | b</span>' "${PAGE}"
    absent '\|' "${PAGE}"
    absent 'a || b' "${PAGE}"

    card S3 "${PAGE}" > "${TMP}/s3"
    # pre <line>: the exact line sits inside a <pre> block of the S3 card.
    pre() { awk -v t="$1" '/^<pre/{ p = 1 } p && $0 == t { f = 1 } /<\/pre>$/{ p = 0 } END { exit !f }' "${TMP}/s3"; }
    pre '## not-a-heading'
    pre '# fenced-hash'
    pre 'fence-first-line'
    # brief_has <text>: the text sits inside the card's <details class="brief"> block.
    brief_has() { awk -v t="$1" '/^<details class="brief">/{ o = 1 } o && index($0, t) { f = 1 } o && /^<\/details>$/{ o = 0 } END { exit !f }' "${TMP}/s3"; }
    brief_has 'second-title-marker'
    brief_has '<h3>After</h3>'
    brief_has 's3-after-marker'
    nx=$(grep -nF '/v-do /tmp/demo/plans/plan.md#S3' "${TMP}/s3" | cut -d: -f1)
    bd=$(grep -nxF '<details class="brief"><summary>Brief</summary>' "${TMP}/s3" | cut -d: -f1)
    af=$(grep -nxF '<h3>After</h3>' "${TMP}/s3" | cut -d: -f1)
    [ -n "${nx}" ]
    [ -n "${bd}" ]
    [ -n "${af}" ]
    [ "${nx}" -lt "${bd}" ]
    [ "${bd}" -lt "${af}" ]

    # A session id holding a quote shows as text and never reaches an href or id attribute.
    mv "${TMP}/plans/briefs/S3-docs.md" "${TMP}/plans/briefs/S3\"x-docs.md"
    variant '| S3 | /tmp/demo/docs |' '| S3"x | /tmp/demo/docs |' "${PLAN}"
    render
    absent 'href="#S3"x' "${PAGE}"
    absent 'id="S3"x' "${PAGE}"
    grep -qxF '<a class="pill">S3"x <span class="r">runnable</span></a>' "${PAGE}"
    grep -qF '<summary><span class="id">S3"x</span>' "${PAGE}"
    grep -qxF '<dt>brief</dt><dd><code>briefs/S3"x-docs.md</code></dd>' "${PAGE}"
    [ "$(grep -cxF '<details class="card">' "${PAGE}")" -eq 1 ]
    [ "$(grep -c '^<details class="card"' "${PAGE}")" -eq 3 ]
}

@test "MCD-T5: a goal_fit master shows its goal criterion id and text and never baseline or last run, and a plan without goal_fit shows no goal line" {
    stage; render
    grep -qxF '<p class="goal"><strong>Goal</strong> <code>SC-1</code> WHEN an admin clicks Export THE SYSTEM SHALL download a CSV that <code>bin/export-check.sh orders</code> accepts</p>' "${PAGE}"
    [ "$(grep -c 'class="goal"' "${PAGE}")" -eq 1 ]
    for t in '2026-11-01' 'baseline-marker-log' '2026-11-10' 'lastrun-marker-log' 'last run' '<td>baseline</td>' 'runtime limit'; do absent "$t" "${PAGE}"; done
    variant 'goal_fit: required
' '' "${PLAN}"
    render
    absent 'class="goal"' "${PAGE}"
    absent 'SC-1</code> WHEN' "${PAGE}"
}

# not_master — the renderer refuses the plan as no /v-pm master and writes no page.
not_master() {
    run render
    [ "$status" -eq 2 ] || return 1
    [ "$output" = "gate: ${PLAN} is no /v-pm master; commands/_shared/master-page.md lists which plans are" ] || return 1
    [ ! -e "${PAGE}" ] || return 1
}

@test "MCD-T6: --kind prints each kind of the dossier, and render refuses every plan that is no /v-pm master" {
    stage
    run kind; [ "$status" -eq 0 ]; [ "$output" = master ]

    variant 'tags: [plan, feature-plan]' 'tags: [plan, "feature-plan"]' "${PLAN}"
    run kind; [ "$output" = master ]
    cp "${FX}/plan.md" "${PLAN}"

    variant 'tier: medium' 'tier: medium
arch_spec: ../arch/x.arch.md' "${PLAN}"
    run kind; [ "$output" = human ]
    not_master
    cp "${FX}/plan.md" "${PLAN}"

    variant 'tags: [plan, feature-plan]' 'tags: [plan]' "${PLAN}"
    run kind; [ "$output" = none ]
    not_master
    cp "${FX}/plan.md" "${PLAN}"

    variant 'tags: [plan, feature-plan]' 'tags: [plan, feature-planner]' "${PLAN}"
    run kind; [ "$output" = none ]
    not_master
    cp "${FX}/plan.md" "${PLAN}"

    awk '/^\| S[0-9] \|/ { next } { print }' "${FX}/plan.md" > "${PLAN}"
    run kind; [ "$output" = none ]
    not_master
    cp "${FX}/plan.md" "${PLAN}"

    variant 'tier: medium' 'tier: medium
human_plan: https://claude.ai/artifact/AbC123' "${PLAN}"
    [ ! -e "${PAGE}" ]
    run kind; [ "$output" = none ]
    render
    run kind; [ "$output" = master ]
}

@test "MCD-T6d: --record refuses a bad value and writes one human_plan key and one merge=union line" {
    stage
    for v in 'https://example.com/artifact/x' 'https://claude.ai/artifact/' 'https://claude.ai/artifact/abc/x' 'https://claude.ai/artifact/abc?x' 'file:other.html' 'plan.human.html'; do
        run "${RENDER}" "${PLAN}" --record "${v}"
        [ "$status" -eq 2 ]
        [ ! -e "${TMP}/plans/.gitattributes" ]
    done
    cmp "${PLAN}" "${FX}/plan.md"
    run "${RENDER}" "${PLAN}" --record file:plan.human.html
    [ "$status" -eq 0 ]
    grep -qxF 'human_plan: file:plan.human.html' "${PLAN}"
    "${RENDER}" "${PLAN}" --record file:plan.human.html
    "${RENDER}" "${PLAN}" --record https://claude.ai/artifact/AbC123
    grep -qxF 'human_plan: https://claude.ai/artifact/AbC123' "${PLAN}"
    [ "$(grep -c '^human_plan:' "${PLAN}")" -eq 1 ]
    [ "$(grep -cxF '*.human.html merge=union' "${TMP}/plans/.gitattributes")" -eq 1 ]
    [ "$(wc -l < "${TMP}/plans/.gitattributes")" -eq 1 ]
}

@test "MCD-T6e: Needs you lists only open operator rows, whatever the case or emphasis of owner and status" {
    stage; render
    grep -qF '<h2>Needs you</h2>' "${PAGE}"
    grep -qxF '<li>approve the export column list <span class="r">unblocks S2</span></li>' "${PAGE}"
    absent 'grant the api token' "${PAGE}"
    absent 'pick a CSV library' "${PAGE}"
    [ "$(awk '/<h2>Needs you<\/h2>/{ o = 1 } o && /^<li>/{ n++ } o && /^<\/ul>/{ exit } END { print n + 0 }' "${PAGE}")" -eq 1 ]

    variant '| O-1 | approve the export column list | operator | open | S2 |' '| O-1 | approve the export column list | Operator | open | S2 |
| O-4 | closed-marker item | operator | closed | S2 |
| O-5 | dropped-marker item | operator | dropped | S2 |
| O-6 | resolved-marker item | operator | resolved | S2 |
| O-7 | blocked-marker item | operator | blocked | |
| O-8 | bold-done-marker item | operator | **Done** | S2 |' "${PLAN}"
    render
    grep -qF 'approve the export column list <span class="r">unblocks S2</span>' "${PAGE}"
    grep -qxF '<li>blocked-marker item</li>' "${PAGE}"
    for t in closed-marker dropped-marker resolved-marker bold-done-marker 'grant the api token'; do absent "$t" "${PAGE}"; done
    [ "$(awk '/<h2>Needs you<\/h2>/{ o = 1 } o && /^<li>/{ n++ } o && /^<\/ul>/{ exit } END { print n + 0 }' "${PAGE}")" -eq 2 ]
    variant '| Operator | open | S2 |' '| Operator | done | S2 |' "${PLAN}"
    variant '| O-7 | blocked-marker item | operator | blocked | |' '| O-7 | blocked-marker item | operator | closed | |' "${PLAN}"
    render
    absent '<h2>Needs you</h2>' "${PAGE}"
}

# race_setup — a bare origin holding the fixture with every row open, its page rendered and recorded,
# and two clones A and B of it.
g() { git -c user.name=t -c user.email=t@t "$@"; }
race_setup() {
    export GIT_CONFIG_NOSYSTEM=1
    mkdir -p "${TMP}/seed"
    stage "${TMP}/seed/plan"
    variant "${S1_DONE}" "${S1_TODO}" "${PLAN}"
    "${RENDER}" "${PLAN}" --record file:plan.human.html > /dev/null
    render
    g -C "${TMP}/seed" init -q -b main
    g -C "${TMP}/seed" add -A
    g -C "${TMP}/seed" commit -q -m seed
    g clone -q --bare "${TMP}/seed" "${TMP}/origin.git"
    g clone -q "${TMP}/origin.git" "${TMP}/a"
    g clone -q "${TMP}/origin.git" "${TMP}/b"
    grep -qxF '*.human.html merge=union' "${TMP}/b/plan/.gitattributes"
}

# close_row <clone> <open row> <done row> — one session close: the row turns done, the page is rendered and
# both are committed.
close_row() {
    variant "$2" "$3" "${TMP}/$1/plan/plan.md"
    "${RENDER}" "${TMP}/$1/plan/plan.md"
    g -C "${TMP}/$1" commit -q -am "close in $1"
}

@test "MCD-T6b: two clones closing rows S1 and S3 rebase cleanly through merge=union, the merged page is refused as stale, and a re-render equals a fresh render" {
    command -v git
    race_setup
    close_row a "${S1_TODO}" "${S1_DONE}"
    g -C "${TMP}/a" push -q origin main
    close_row b "${S3_TODO}" "${S3_DONE}"
    run g -C "${TMP}/b" pull -q --rebase --autostash
    [ "$status" -eq 0 ]
    PLAN="${TMP}/b/plan/plan.md"; PAGE="${TMP}/b/plan/plan.human.html"
    grep -qxF "${S1_DONE}" "${PLAN}"
    grep -qxF "${S3_DONE}" "${PLAN}"
    absent '<<<<<<<' "${PAGE}"
    run human
    [ "$status" -eq 1 ]
    [[ "$output" == *"REFUSED human ${PLAN}: human page is stale: first difference at line "* ]]
    render
    run human
    [ "$status" -eq 0 ]
    [ "$output" = "human: ok ${PAGE}" ]
    mkdir -p "${TMP}/fresh"
    cp "${PLAN}" "${TMP}/fresh/plan.md"; cp -r "${TMP}/b/plan/briefs" "${TMP}/fresh/briefs"
    "${RENDER}" "${TMP}/fresh/plan.md" --stdout > "${TMP}/fresh.html"
    cmp "${TMP}/fresh.html" "${PAGE}"
}

@test "MCD-T6c: two clones closing adjacent rows S1 and S2 stop the rebase on a plan.md conflict, and the page holds no conflict marker" {
    command -v git
    race_setup
    close_row a "${S1_TODO}" "${S1_DONE}"
    g -C "${TMP}/a" push -q origin main
    close_row b "${S2_TODO}" "${S2_DONE}"
    run g -C "${TMP}/b" pull -q --rebase --autostash
    [ "$status" -eq 1 ]
    [[ "$output" == *"CONFLICT (content): Merge conflict in plan/plan.md"* ]]
    # The rebase stops on the close commit: plan.md is the one unmerged path, the page merged by union.
    [ -d "${TMP}/b/.git/rebase-merge" ]
    [ "$(g -C "${TMP}/b" diff --name-only --diff-filter=U)" = plan/plan.md ]
    [ "$(g -C "${TMP}/b" diff --cached --name-only --diff-filter=M)" = plan/plan.human.html ]
    grep -qF '<<<<<<<' "${TMP}/b/plan/plan.md"
    for m in '<<<<<<<' '=======' '>>>>>>>'; do absent "$m" "${TMP}/b/plan/plan.human.html"; done
}

@test "MCD-T7: gate human on a master — no key is a note, an empty key is refused, a /v-team master stays silent, a fresh file: page passes" {
    stage
    run human
    [ "$status" -eq 0 ]
    [[ "$output" == *"${PLAN} names no human_plan, so its master page is not checked"* ]]

    variant 'tier: medium' 'tier: medium
human_plan:' "${PLAN}"
    run human
    [ "$status" -eq 1 ]
    [[ "$output" == *"REFUSED human ${PLAN}: plan names no human_plan"* ]]

    variant 'tags: [plan, feature-plan]' 'tags: [plan]' "${PLAN}"
    run human
    [ "$status" -eq 0 ]
    [ -z "$output" ]

    cp "${FX}/plan.md" "${PLAN}"
    variant 'tier: medium' 'tier: medium
human_plan: file:plan.human.html' "${PLAN}"
    render
    run human
    [ "$status" -eq 0 ]
    [ "$output" = "human: ok ${PAGE}" ]
}

@test "MCD-T8: a master page goes stale naming its first differing line after an edit to plan.md, after an edit to a brief, and after one appended line" {
    stage
    variant 'tier: medium' 'tier: medium
human_plan: file:plan.human.html' "${PLAN}"
    render
    run human; [ "$status" -eq 0 ]

    variant 'Admins need the filtered order list outside the app.' 'Admins need the filtered order list as a file.' "${PLAN}"
    render --stdout > "${TMP}/fresh.html"
    n=$(first_diff "${TMP}/fresh.html" "${PAGE}")
    [ -n "${n}" ]
    run human
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "REFUSED human ${PLAN}: human page is stale: first difference at line ${n}" ]

    render
    run human; [ "$status" -eq 0 ]
    variant 'Session S2 of csv-export: the export button.' 'Session S2 of csv-export: the export link.' "${TMP}/plans/briefs/S2-screen.md"
    render --stdout > "${TMP}/fresh.html"
    m=$(first_diff "${TMP}/fresh.html" "${PAGE}")
    [ -n "${m}" ]
    [ "${m}" -ne "${n}" ]
    run human
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "REFUSED human ${PLAN}: human page is stale: first difference at line ${m}" ]

    # A page that is a fresh render plus one line is stale at the line after the fresh render's last.
    render
    run human; [ "$status" -eq 0 ]
    render --stdout > "${TMP}/fresh.html"
    k=$(wc -l < "${TMP}/fresh.html")
    printf 'appended-marker\n' >> "${PAGE}"
    run human
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "REFUSED human ${PLAN}: human page is stale: first difference at line $((k + 1))" ]
}

@test "MCD-T6f: --record takes an http URL on a host human_plan_hosts lists, refuses it naming the host otherwise, and --kind reads none without a page" {
    stage
    export VAULT_HOME="${TMP}/vh"
    run "${RENDER}" "${PLAN}" --record http://affine.local/w/d
    [ "$status" -eq 2 ]
    [[ "$output" == *"host affine.local is not listed in human_plan_hosts"* ]]
    cmp "${PLAN}" "${FX}/plan.md"
    mkdir -p "${VAULT_HOME}/_global"
    printf 'human_plan_hosts: affine.local\n' > "${VAULT_HOME}/_global/config.md"
    run "${RENDER}" "${PLAN}" --record http://affine.local/w/d
    [ "$status" -eq 0 ]
    grep -qxF 'human_plan: http://affine.local/w/d' "${PLAN}"
    [ ! -e "${PAGE}" ]
    run kind; [ "$output" = none ]
    render
    run kind; [ "$output" = master ]
}
