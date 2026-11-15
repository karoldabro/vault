#!/usr/bin/env bash
# Exit 0 met, 1 not met, 2 cannot run the question. C3 of vault/plans/2026-11-15-1253-master-close-delivery.md.
# Met when the C3 tests of tests/unit/deliver.bats are titled and read ok, and the four M2 files keep
# their size budgets from the plan's architecture spec.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
mcd_out=$(mktemp -d) || exit 2
trap 'rm -rf "$mcd_out"' EXIT
# shellcheck source=master-close-delivery-tests.sh
. "$root/checks/master-close-delivery-tests.sh"

budget() {
    local f=$root/$1 n
    [ -r "$f" ] || { echo "$1 is missing"; exit 1; }
    n=$(wc -l <"$f")
    [ "$n" -le "$2" ] || { echo "$1 has $n lines, over its budget of $2"; exit 1; }
}
budget bin/deliver.sh 220
budget lib/pr-config.sh 120
budget bin/session-branch.sh 100
budget lib/forge-pr.sh 150

mcd_ok deliver.bats 12 13 14 15 16 17 18 19 20 24 25 26 27 28 30 32 33 34 35 37 ||
    { echo 'a C3 test is missing or failing in tests/unit/deliver.bats'; exit 1; }
