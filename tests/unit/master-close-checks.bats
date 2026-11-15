#!/usr/bin/env bats
# Tests for checks/master-close-delivery-tests.sh, the goal reader every master-close-delivery check
# sources: mcd_ok answers true only when each named MCD-T<n> is titled in the bats file, reads `ok`, and
# no test with that title reads `not ok`.
#
# $root points at a temp dir holding a fake tests/unit/<file> and a fake tests/run.sh that prints a
# prepared TAP, so no real suite runs.

load "../helpers/setup.bash"

setup() {
    export VAULT_ROOT="${VAULT_ROOT:-/code}"
    READER="${VAULT_ROOT}/checks/master-close-delivery-tests.sh"
    R="$(mktemp -d)"
    OUT="$(mktemp -d)"
    mkdir -p "${R}/tests/unit"
    cat > "${R}/tests/run.sh" <<'EOF'
#!/usr/bin/env bash
echo "$1" >> "$(dirname "$0")/ran"
cat "$(dirname "$0")/tap"
EOF
    chmod +x "${R}/tests/run.sh"
}

teardown() { rm -rf "${R}" "${OUT}"; }

# titles <title>...: the fake tests/unit/x.bats holding one @test per title.
titles() { local t; for t in "$@"; do printf '@test "%s" {\n    true\n}\n' "$t"; done > "${R}/tests/unit/x.bats"; }
# tap <line>...: the TAP the fake run.sh prints.
tap() { printf '%s\n' "$@" > "${R}/tests/tap"; }
# ask <n>...: run mcd_ok x.bats <n>... in a fresh shell; $status is its answer.
ask() {
    rm -f "${OUT}"/*.tap "${R}/tests/ran"
    run bash -c 'root=$1 mcd_out=$2; . "$3"; shift 3; mcd_ok x.bats "$@"' _ "${R}" "${OUT}" "${READER}" "$@"
}

@test "MCD-T36: mcd_ok reads a not ok beside an ok as no, and answers each other reader case" {
    # the dossier row: one ok and one not ok under the same id is false
    titles 'MCD-T25: a' 'MCD-T25: b'
    tap '1..2' 'ok 1 MCD-T25: a' 'not ok 2 MCD-T25: b'
    ask 25
    [ "$status" -eq 1 ]

    # every test of the id ok is true, and the file ran once
    tap '1..2' 'ok 1 MCD-T25: a' 'ok 2 MCD-T25: b'
    ask 25
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    [ "$(cat "${R}/tests/ran")" = tests/unit/x.bats ]

    # two calls for the same file in one shell run the file once
    rm -f "${OUT}"/*.tap "${R}/tests/ran"
    run bash -c 'root=$1 mcd_out=$2; . "$3"; mcd_ok x.bats 25 && mcd_ok x.bats 25' _ "${R}" "${OUT}" "${READER}"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    [ "$(wc -l < "${R}/tests/ran")" -eq 1 ] || { cat "${R}/tests/ran"; return 1; }

    # a skipped test is no ok
    tap '1..1' 'ok 1 MCD-T25: a # skip not yet'
    ask 25
    [ "$status" -eq 1 ]

    # MCD-T25 never answers for MCD-T2
    titles 'MCD-T2: x' 'MCD-T25: a'
    tap '1..1' 'ok 1 MCD-T25: a'
    ask 2
    [ "$status" -eq 1 ]
    titles 'MCD-T25: a'

    # an id with no title in the file is false and runs nothing
    ask 25 26
    [ "$status" -eq 1 ]
    [ ! -e "${R}/tests/ran" ]

    # a run that printed no plan line could not answer: exit 2
    tap 'docker: cannot connect'
    ask 25
    [ "$status" -eq 2 ]
    [[ "$output" == *"tests/unit/x.bats did not run"* ]]
}
