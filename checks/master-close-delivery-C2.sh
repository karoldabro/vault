#!/usr/bin/env bash
# Exit 0 met, 1 not met, 2 cannot run the question. C2 of vault/plans/2026-11-15-1253-master-close-delivery.md.
# Met when MCD-T9 and MCD-T10 in tests/unit/v-work.bats and MCD-T11 in tests/unit/v-pm.bats are titled and read ok.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
mcd_out=$(mktemp -d) || exit 2
trap 'rm -rf "$mcd_out"' EXIT
# shellcheck source=master-close-delivery-tests.sh
. "$root/checks/master-close-delivery-tests.sh"
mcd_ok v-work.bats 9 10 || { echo 'MCD-T9 or MCD-T10 is missing or failing in tests/unit/v-work.bats'; exit 1; }
mcd_ok v-pm.bats 11 || { echo 'MCD-T11 is missing or failing in tests/unit/v-pm.bats'; exit 1; }
