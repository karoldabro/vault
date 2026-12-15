#!/usr/bin/env bash
# SC-4 — agent-control pushes a job worktree's unmerged vault notes to vault-rescue/<branch> before removing it.
set -uo pipefail
ac="${AGENT_CONTROL_TREE:-/home/kdabrow/workspace/agent-control}"
[ -f "$ac/tests/test_vault_rescue.py" ] || { echo "  MISSING  $ac/tests/test_vault_rescue.py"; exit 1; }
cd "$ac" && bin/test-safe.sh tests.test_vault_rescue
