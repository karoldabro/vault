#!/usr/bin/env bash
# Exit 0 met, 1 not met, 2 cannot run the question. C1 of vault/plans/2026-11-15-1253-master-close-delivery.md.
# Met when MCD-T1 to MCD-T8 are titled in tests/unit/master-page.bats and each reads ok.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
mcd_out=$(mktemp -d) || exit 2
trap 'rm -rf "$mcd_out"' EXIT
# shellcheck source=master-close-delivery-tests.sh
. "$root/checks/master-close-delivery-tests.sh"
mcd_ok master-page.bats 1 2 3 4 5 6 7 8 || { echo 'MCD-T1 to MCD-T8 are not all present and passing in tests/unit/master-page.bats'; exit 1; }
