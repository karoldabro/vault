#!/usr/bin/env bash
# SC-3 — the real ~/vault/mistflare has a remote and nothing unpushed, and the check no longer lists it.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
v=${VAULT_HOME:-$HOME/vault}/mistflare
out=$("$root/bin/vault-remote.sh" check 2>&1)
if printf '%s\n' "$out" | grep -q '^mistflare'; then echo "  FAIL  check still lists mistflare: $(printf '%s\n' "$out" | grep '^mistflare')"; exit 1; fi
git -C "$v" fetch --quiet 2>/dev/null || { echo "  FAIL  cannot fetch $v"; exit 1; }
head=$(git -C "$v" rev-parse HEAD 2>/dev/null); up=$(git -C "$v" rev-parse '@{u}' 2>/dev/null)
[ -n "$head" ] && [ "$head" = "$up" ] || { echo "  FAIL  $v HEAD=$head upstream=$up"; exit 1; }
echo "  OK  mistflare is backed up at $(git -C "$v" remote get-url origin)"
