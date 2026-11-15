#!/usr/bin/env bash
# Exit 0 met, 1 not met, 2 cannot run the question. C4 of vault/plans/2026-11-15-1253-master-close-delivery.md.
# Met when T21–T23, T29, T31, T36 and T38 are titled in their files and read ok.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
mcd_out=$(mktemp -d) || exit 2
trap 'rm -rf "$mcd_out"' EXIT
# shellcheck source=master-close-delivery-tests.sh
. "$root/checks/master-close-delivery-tests.sh"
mcd_ok gate.bats 21 || { echo 'MCD-T21 is missing or failing in tests/unit/gate.bats'; exit 1; }
mcd_ok pm-plan.bats 31 || { echo 'MCD-T31 is missing or failing in tests/unit/pm-plan.bats'; exit 1; }
mcd_ok v-work.bats 22 38 || { echo 'MCD-T22 or MCD-T38 is missing or failing in tests/unit/v-work.bats'; exit 1; }
mcd_ok v-team.bats 23 || { echo 'MCD-T23 is missing or failing in tests/unit/v-team.bats'; exit 1; }
mcd_ok session-branch.bats 29 || { echo 'MCD-T29 is missing or failing in tests/unit/session-branch.bats'; exit 1; }
mcd_ok master-close-checks.bats 36 || { echo 'MCD-T36 is missing or failing in tests/unit/master-close-checks.bats'; exit 1; }
