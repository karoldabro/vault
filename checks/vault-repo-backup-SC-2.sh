#!/usr/bin/env bash
# SC-2 — guard-bash lets a repo directly under $HOME/vault/ push master and nothing else.
set -uo pipefail
qg=${QG_ROOT:-$HOME/workspace/vault-quality-gates}
[ -d "$qg" ] || { echo "  MISSING  $qg"; exit 2; }
grep -q notes_repo "$qg/tests/unit/guard-claude-hooks.bats" \
    || { echo "  FAIL  guard-claude-hooks.bats has no notes_repo case"; exit 1; }
cd "$qg" && ./tests/run.sh tests/unit/guard-claude-hooks.bats
