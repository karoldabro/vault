#!/usr/bin/env bash
# Shared by checks/master-close-delivery-*.sh: reads MCD-T<n> tests of
# vault/plans/2026-11-15-1253-master-close-delivery.md. Sourced; needs $root and $mcd_out set.
# Defines mcd_ok <bats file> <n>...: true when every MCD-T<n> is titled in the file, reads `ok`, and no
# test with that title reads `not ok`.
#
# A title missing from the file is false, and runs no bats. tests/run.sh reads only its first
# argument, so each file runs once on its own. A run that printed no `1..N` line exits 2: the tests
# could not run, which is no answer. Bats output stays in $mcd_out, never on stdout or stderr.

declare -A mcd_ran=()

mcd_run() {
    local f=$1
    [ -z "${mcd_ran[$f]+x}" ] || return 0
    mcd_ran[$f]=1
    (cd "$root" && ./tests/run.sh "tests/unit/$f") > "$mcd_out/$f.tap" 2>&1
    grep -q '^1\.\.[0-9]' "$mcd_out/$f.tap" || { printf 'tests/unit/%s did not run; output in %s\n' "$f" "$mcd_out"; exit 2; }
}

mcd_ok() {
    local f=$1 n; shift
    [ -f "$root/tests/unit/$f" ] || return 1
    for n in "$@"; do grep -q "^@test \"MCD-T$n:" "$root/tests/unit/$f" || return 1; done
    mcd_run "$f"
    for n in "$@"; do
        grep -E "^ok [0-9]+ MCD-T$n:" "$mcd_out/$f.tap" | grep -v '# skip' | grep -q . || return 1
        if grep -qE "^not ok [0-9]+ MCD-T$n:" "$mcd_out/$f.tap"; then return 1; fi
    done
}
