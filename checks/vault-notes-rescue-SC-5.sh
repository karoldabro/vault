#!/usr/bin/env bash
# SC-5 — every at-risk vault file is on its repo's rescue branch on GitHub, or listed as excluded.
set -uo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ex="$here/../vault/plans/2026-12-15-1330-vault-notes-rescue.excluded.tsv"
ws=/home/kdabrow/workspace
repos=(animation-studio api.mistflare.studio channels creativevlc.com episode-desk kdabrow mistflare.studio social-lab social-planner vault vault-quality-gates)
python3 "$here/vault-notes-rescue-inventory.py" "${repos[@]/#/$ws/}" > "${TMPDIR:-/tmp}/sc5.tsv" || exit 1
bad=0
while IFS=$'\t' read -r repo where file state; do
    [ "$state" = identical ] && continue
    [ "$state" = deleted-locally ] && continue
    grep -qF "$(printf '%s\t%s' "$repo" "$file")" "$ex" 2>/dev/null && continue
    git -C "$ws/$repo" cat-file -e "origin/docs/vault-rescue-2026-12-15:$file" 2>/dev/null && continue
    echo "  LOST  $repo $file ($where)"; bad=1
done < "${TMPDIR:-/tmp}/sc5.tsv"
[ "$bad" -eq 0 ] && echo "  OK    every at-risk vault file is on a rescue branch or excluded"
exit "$bad"
