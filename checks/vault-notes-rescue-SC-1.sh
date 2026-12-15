#!/usr/bin/env bash
# SC-1 — bin/vault-unmerged.sh lists uncommitted and unmerged vault files and passes merged ones.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
t=tests/unit/vault-unmerged.bats
[ -f "$root/$t" ] || { echo "  MISSING  $t"; exit 1; }
"$root/tests/run.sh" "$t"
