#!/usr/bin/env bash
# SC-1 of vault/plans/2026-12-26-1748-vault-sync-unapplied-edits.md — the integration suite passes and
# holds the seven cases this plan adds.
# Exit 0 met, 1 not met, 2 cannot read the question.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
suite=tests/integration/vault-sync.bats
[ -r "$root/$suite" ] || { echo "$suite is missing"; exit 2; }

out=$("$root/tests/run.sh" "$suite" 2>&1); rc=$?
for name in \
    "a pull that cannot put local edits back exits 1 and names the files and the stash" \
    "a pull whose stash does not apply at all exits 1 and names every stashed file" \
    "a pull puts non-conflicting local edits back and exits 0" \
    "a pull ignores a stash that another worktree makes meanwhile" \
    "push refuses while a file holds unresolved conflicts and publishes nothing" \
    "push works again after the printed steps resolve the conflict" \
    "push commits only the given paths when other files are staged"
do
    grep -qE "^ok [0-9]+ ${name}\$" <<<"$out" || { echo "no passing case: $name"; exit 1; }
done
[ "$rc" -eq 0 ] || { grep '^not ok' <<<"$out"; echo "the suite exited $rc"; exit 1; }
echo "$(grep -c '^ok ' <<<"$out") cases pass in $suite"
