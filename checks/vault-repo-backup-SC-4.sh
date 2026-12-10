#!/usr/bin/env bash
# SC-4 — the live guard-bash hook allows `git push origin master` in the givore vault and denies it in a gated code repo.
set -uo pipefail
hook=${QG_ROOT:-$HOME/workspace/vault-quality-gates}/templates/claude-hooks/guard-bash.sh
judge() { printf '{"tool_name":"Bash","tool_input":{"command":"git push origin master"},"cwd":"%s"}' "$1" | "$hook" >/dev/null 2>&1; echo $?; }
notes=${VAULT_HOME:-$HOME/vault}/givore; code=$HOME/workspace/agent-control
[ "$(judge "$notes")" = 0 ] || { echo "  FAIL  guard-bash denies git push origin master in $notes"; exit 1; }
[ "$(judge "$code")" = 2 ] || { echo "  FAIL  guard-bash allows git push origin master in $code"; exit 1; }
echo "  OK  $notes may push master; $code may not"
