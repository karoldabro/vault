#!/usr/bin/env bash
# SC-2 — scripts/staging-hook.sh refuses removing a worktree or branch that holds unmerged vault notes.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
"$root/tests/run.sh" tests/unit/staging-hook.bats
