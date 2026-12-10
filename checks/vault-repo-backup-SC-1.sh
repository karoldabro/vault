#!/usr/bin/env bash
# SC-1 — vault-remote.sh lists vaults without git or a remote, and vault-init.sh refuses a vault it cannot back up.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
for t in tests/integration/vault-remote.bats tests/integration/vault-init.bats; do
    [ -f "$root/$t" ] || { echo "  MISSING  $t"; exit 1; }
    "$root/tests/run.sh" "$t" || exit 1
done
