#!/usr/bin/env bats
# Tests for bin/pm-plan.sh — check, order and set on the fixture plan and on variants built from it.
# Contract: templates/feature-plan.md, templates/handoff.md, templates/master-plan.md.

load "../helpers/setup.bash"

setup() {
    export VAULT_ROOT="${VAULT_ROOT:-/code}"
    PP="${VAULT_ROOT}/bin/pm-plan.sh"
    T="$(mktemp -d)"
    cp -r "${VAULT_ROOT}/tests/fixtures/pm/valid" "${T}/p"
    sed -i "s#@DIR@#${T}/p#g" "${T}/p/plan.md" "${T}"/p/briefs/*.md
    PLAN="${T}/p/plan.md"
}

teardown() { rm -rf "${T}"; }

@test "check accepts the valid fixture" {
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 0 ]
    [[ "$output" == *"pm: ok"* ]]
}

@test "T-1 check refuses a row with no brief and names the id" {
    rm -f "${T}"/p/briefs/S2-*.md
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    [[ "$output" == *"S2 has no brief"* ]]
}

@test "check refuses two briefs for one id" {
    cp "${T}"/p/briefs/S2-*.md "${T}/p/briefs/S2-copy.md"
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    [[ "$output" == *"S2 has 2 briefs"* ]]
}

@test "check refuses a brief with no run line" {
    sed -i '/^cd /d' "${T}"/p/briefs/S2-*.md
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    [[ "$output" == *"no run line"* ]]
}

@test "T-2 check refuses a run line whose command or repo differs from its row" {
    sed -i 's#"/v-work#"/v-team#' "${T}"/p/briefs/S2-*.md
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    [[ "$output" == *"S2 run line runs /v-team, its row names /v-work"* ]]
    cp -r "${VAULT_ROOT}/tests/fixtures/pm/valid/briefs/." "${T}/p/briefs/"
    sed -i "s#@DIR@#${T}/p#g" "${T}"/p/briefs/*.md
    sed -i 's#^cd /tmp/demo/admin#cd /tmp/demo/other#' "${T}"/p/briefs/S2-*.md
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    [[ "$output" == *"S2 run line runs in /tmp/demo/other"* ]]
}

@test "T-4 check refuses empty success criteria and a criterion no session reaches" {
    cp "${PLAN}" "${T}/bak"
    sed -i '/^| SC-1 |/d' "${PLAN}"
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Success criteria is empty"* ]]
    cp "${T}/bak" "${PLAN}"
    sed -i 's/^\(| SC-1 |[^|]*|\)[^|]*|/\1  |/' "${PLAN}"
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    [[ "$output" == *"SC-1 names no session"* ]]
}

@test "T-5 check refuses a missing default done line and accepts blank states" {
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 0 ]
    sed -i '/^| DD-3 |/d' "${PLAN}"
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    [[ "$output" == *"lacks default line DD-3"* ]]
}

@test "T-6 check refuses a contract whose consumer does not depend on its producer" {
    sed -i 's/^\(| S2 |[^|]*|[^|]*|[^|]*|[^|]*|\) S1 |/\1  |/' "${PLAN}"
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    [[ "$output" == *"S2 does not list S1 in depends"* ]]
}

@test "T-7 check and order refuse a depends cycle" {
    sed -i 's/^\(| S1 |[^|]*|[^|]*|[^|]*|[^|]*|\)[^|]*|/\1 S2 |/' "${PLAN}"
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    [[ "$output" == *"depends cycle"* ]]
    run "${PP}" order "${PLAN}"
    [ "$status" -eq 1 ]
}

@test "T-3 order prints waves and readiness from depends" {
    run "${PP}" order "${PLAN}"
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == 1$'\t'S1$'\t'todo$'\t'runnable* ]]
    [[ "${lines[1]}" == 2$'\t'S2$'\t'todo$'\t'waits:S1* ]]
    "${PP}" set "${PLAN}" S1 status=dropped
    run "${PP}" order "${PLAN}"
    [[ "${lines[1]}" == *$'\t'blocked:S1$'\t'* ]]
    "${PP}" set "${PLAN}" S1 status=done
    run "${PP}" order "${PLAN}"
    [[ "${lines[1]}" == *$'\t'runnable$'\t'* ]]
}

@test "set rewrites one row, escapes a pipe, and refuses an unknown id or column" {
    run "${PP}" set "${PLAN}" S1 status=doing 'evidence=a | b'
    [ "$status" -eq 0 ]
    grep -qF '| S1 | /tmp/demo/api | export endpoint | /v-team | doing |' "${PLAN}"
    grep -qF 'a \| b' "${PLAN}"
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 0 ]
    run "${PP}" set "${PLAN}" S9 status=done
    [ "$status" -eq 1 ]
    run "${PP}" set "${PLAN}" S1 colour=red
    [ "$status" -eq 1 ]
}

@test "T-8 two concurrent set calls both land" {
    "${PP}" set "${PLAN}" S1 date=2026-01-01 & "${PP}" set "${PLAN}" S2 date=2026-01-02 & wait
    grep -q '^| S1 .*| 2026-01-01 |' "${PLAN}"
    grep -q '^| S2 .*| 2026-01-02 |' "${PLAN}"
}

@test "T-9 an appended row with its brief passes check" {
    sed -i '/^| S2 |/a | S3 | /tmp/demo/admin | export docs | /v-do | todo | S2 | | | | added by S2 |' "${PLAN}"
    sed -i 's/^| C-1 |.*/&\n| C-2 | export button | S2 | S3 | the button id export-csv |/' "${PLAN}"
    sed -e 's/^id: S2/id: S3/' -e 's#"/v-work \(.*\)\#S2"#"/v-do \1\#S3"#' "${T}"/p/briefs/S2-*.md > "${T}/p/briefs/S3-docs.md"
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 0 ]
}

@test "a ~ repo path is expanded before it is compared" {
    sed -i "s#| /tmp/demo/api |#| ~/demo-api |#" "${PLAN}"
    sed -i "s#^cd /tmp/demo/api#cd ${HOME}/demo-api#" "${T}"/p/briefs/S1-*.md
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 0 ]
}

@test "T12: check surfaces the goal and deferral refusals of an opted-in plan" {
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 0 ]
    sed -i 's/^tier: medium/tier: medium\ngoal_fit: required/; s/| S2 | \([^|]*\)| export button |/| S2 | \1| a basic version of the export button |/' "${PLAN}"
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    grep -q 'REFUSED pm .*gate.sh goal: .*no ## Goal fit table' <<<"$output"
    grep -q 'REFUSED pm .*gate.sh master: S2 defers work with `basic version`' <<<"$output"
}

@test "T12: check refuses a goal gate that exits nonzero without a refusal line" {
    sed -i 's/^tier: medium/tier: medium\ngoal_fit: required/' "${PLAN}"
    printf '\n## Goal fit\n\n| field | value | evidence |\n|-------|-------|----------|\n| runtime limit | 1 h | x |\n' >> "${PLAN}"
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    [ "$(grep -c 'pm: ok' <<<"$output")" -eq 0 ]
}

# deliver_line: run bin/deliver.sh against a local origin with a gh stub and print its last line. The
# repo declares two targets, develop through a cut branch and main as the session branch itself.
deliver_line() {
    # shellcheck source=../fixtures/delivery/git.bash
    . "${VAULT_ROOT}/tests/fixtures/delivery/git.bash"
    W="${T}/d"; mkdir -p "$W/bin" "$W/home"
    export HOME="$W/home" XDG_STATE_HOME="$W/state" PATH="$W/bin:$PATH"
    cat > "$W/bin/gh" <<'GH'
#!/usr/bin/env bash
case "$1 $2" in
    "auth status"|"pr list") exit 0 ;;
    "pr create") h="" b=""
        while [ $# -gt 0 ]; do case $1 in --head) h=$2 ;; --base) b=$2 ;; esac; shift; done
        echo "https://github.com/o/r/pull/$h-into-$b" ;;
    *) exit 1 ;;
esac
GH
    chmod +x "$W/bin/gh"
    mk_origin $'pr_base: main\npr_targets: develop=dev-{branch}, main={branch}'
    git -C "$W/seed" push -q origin main:develop
    mk_clone c
    git -C "$W/c" switch -q -c S1-core
    printf 'work\n' > "$W/c/w.txt"; git -C "$W/c" add w.txt; git -C "$W/c" commit -qm "add work"
    printf -- '---\nslug: S1\n---\n# session\n' > "$W/session.md"
    "${VAULT_ROOT}/bin/deliver.sh" "$W/c" --plan --record "$W/session.md" >/dev/null || return 1
    local out; out=$("${VAULT_ROOT}/bin/deliver.sh" "$W/c" --session "$W/session.md") || { echo "$out"; return 1; }
    tail -n1 <<<"$out"
}

@test "MCD-T31: set refuses a newline and leaves the plan unchanged; a delivery line lands in one cell and reads back" {
    cp "${PLAN}" "${T}/before.md"
    run "${PP}" set "${PLAN}" S1 $'evidence=evidence: abc; branch: x\ndevelop https://example.invalid/1'
    [ "$status" -eq 2 ] || { echo "$output"; return 1; }
    [[ "$output" == *"refuses a value holding a newline"* ]]
    cmp "${T}/before.md" "${PLAN}"

    line=$(deliver_line) || { echo "deliver_line failed: $line"; return 1; }
    sha=$(git -C "${T}/d/c" rev-parse --short=12 S1-core)
    [[ "$line" == "evidence: ${sha}; branch: S1-core; develop https://github.com/o/r/pull/dev-S1-core-into-develop; main https://github.com/o/r/pull/S1-core-into-main" ]] || { echo "line: $line"; return 1; }
    run "${PP}" set "${PLAN}" S1 status=done date=2026-11-15 "evidence=${line}"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    row=$(grep '^| S1 |' "${PLAN}")
    [[ "$row" == *"pull/dev-S1-core-into-develop"*"pull/S1-core-into-main"* ]] || { echo "row: $row"; return 1; }
    [ "$(grep -c 'pull/S1-core-into-main' "${PLAN}")" -eq 1 ]
    page=$("${VAULT_ROOT}/bin/render-master.sh" "${PLAN}" --stdout)
    grep -qF 'pull/dev-S1-core-into-develop' <<<"$page"
    grep -qF 'pull/S1-core-into-main' <<<"$page"
    br=$(bash -c '. "$1/bin/gate.sh"; evidence_field "$(master_row "$2" S1 evidence)" branch' _ "${VAULT_ROOT}" "${PLAN}")
    [ "$br" = S1-core ] || { echo "branch read back: $br"; return 1; }
}

# with_answers: one answer built by S1 and one by S2, judged, and written into both briefs.
with_answers() {
    local line='Admins need the filtered order list outside the app.' id
    printf -- '---\ntype: answers\n---\n' > "${T}/p/answers.md"
    printf '\n## %s\n- said: 2026-12-20T10:00:00.000Z, session aaaaaaaa\n\n> Question: %s\n> Answer: %s\n' \
        A1 'Which rows?' 'only the filtered rows' A2 'Where does the button stand?' 'above the table' >> "${T}/p/answers.md"
    sed -i 's/^tier: medium/&\nanswers: [answers.md]/' "${PLAN}"
    printf '# session aaaaaaaa text -\nA1\tbuilds\t%s\t\tS1\t\nA2\tbuilds\t%s\t\tS2\t\n' "$line" "$line" > "${T}/p/plan.answers.tsv"
    "${VAULT_ROOT}/bin/answers.sh" brief "${PLAN}"
}

@test "OA-38 check passes without an answers key, with the answers in the briefs, and with a done builder, and reads no transcript" {
    local state
    for state in "no key" "answers in the briefs" "S1 is done"; do
        [ "$state" != "answers in the briefs" ] || with_answers
        [ "$state" != "S1 is done" ] || "${PP}" set "${PLAN}" S1 status=done
        run env -u CLAUDE_CODE_SESSION_ID ANSWERS_TRANSCRIPTS="${T}/none" "${PP}" check "${PLAN}"
        [[ "$status" -eq 0 && "$output" == *"pm: ok"* ]] || { echo "$state: exit $status: $output"; return 1; }
    done
    grep -qF 'only the filtered rows' "${T}"/p/briefs/S1-*.md
}

@test "OA-38 check refuses a brief whose answers are absent or stale, and names that brief only" {
    local case
    with_answers
    for case in absent "other words" "changed answer"; do
        case $case in
            absent) sed -i '/^## Answers/,$d' "${T}"/p/briefs/S2-*.md ;;
            "other words") sed -i 's/^> Answer: above the table/> Answer: below the table/' "${T}"/p/briefs/S2-*.md ;;
            "changed answer") sed -i 's/^> Answer: above the table/> Answer: left of the table/' "${T}/p/answers.md" ;;
        esac
        run "${PP}" check "${PLAN}"
        [ "$status" -eq 1 ] || { echo "$case: exit $status: $output"; return 1; }
        [[ "$output" == *"gate.sh answers: "*"/briefs/S2-"* && "$output" != *"/briefs/S1-"* ]] || { echo "$case: $output"; return 1; }
        "${VAULT_ROOT}/bin/answers.sh" brief "${PLAN}"
        run "${PP}" check "${PLAN}"
        [ "$status" -eq 0 ] || { echo "$case, after brief: $output"; return 1; }
    done
}

@test "OA-38 check prints the defects of both answers when two rows are wrong" {
    with_answers
    sed -i 's/\tbuilds\t/\tholds\t/' "${T}/p/plan.answers.tsv"
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    [ "$(grep -c '^REFUSED .*gate.sh answers: A[12] has the verdict "holds"' <<<"$output")" -eq 2 ] || { echo "$output"; return 1; }
}

@test "OA-38 check fails and names the file when the answers file cannot be read" {
    with_answers
    rm "${T}/p/answers.md"
    run "${PP}" check "${PLAN}"
    [[ "$status" -ne 0 && "$output" == *"gate.sh answers"*"/p/answers.md"* && "$output" != *"pm: ok"* ]] || { echo "exit $status: $output"; return 1; }
}

@test "OA-38 check refuses an answer that a /v-do or a dropped session builds" {
    with_answers
    cp -r "${T}/p" "${T}/kept"
    sed -i '/^| S2 |/s#/v-work#/v-do#' "${PLAN}"
    sed -i 's#"/v-work#"/v-do#' "${T}"/p/briefs/S2-*.md
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    grep -q 'gate.sh answers: A2 names session S2, whose /v-do' <<<"$output" || { echo "$output"; return 1; }
    rm -rf "${T}/p"; mv "${T}/kept" "${T}/p"
    "${PP}" set "${PLAN}" S2 status=dropped
    run "${PP}" check "${PLAN}"
    [ "$status" -eq 1 ]
    grep -q 'gate.sh answers: A2 names session S2, which is dropped' <<<"$output" || { echo "$output"; return 1; }
}
