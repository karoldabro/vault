#!/usr/bin/env bash
# Goal script (C0) of vault/plans/2026-11-15-1253-master-close-delivery.md: one `pass` or `fail` line
# per scripted case of its ## Goal cases, decided as its ## Test plan table says. G-14 is the
# operator's and has no line.
# Exit 0 every case passes, 1 a case fails, 2 the tests could not run or a Digitally path is missing.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
mcd_out="${XDG_STATE_HOME:-$HOME/.local/state}/vault/goal-run/master-close-delivery-tap"
mkdir -p "$mcd_out" || exit 2
rm -f "$mcd_out"/*.tap
# shellcheck source=master-close-delivery-tests.sh
. "$root/checks/master-close-delivery-tests.sh"

dt=/home/kdabrow/workspace/digitally/device-tests
dc=/home/kdabrow/workspace/digitally-core
dst=$HOME/vault/digitally-core/plans/device-sync-tests/plan.md
for p in "$dt" "$dc" "$dst"; do [ -e "$p" ] || { printf 'missing: %s\n' "$p"; exit 2; }; done

worst=0
say() { if [ "$1" = 0 ]; then printf 'pass %s\n' "$2"; else printf 'fail %s\n' "$2"; worst=1; fi; }

# targets <repo> <name>...: deliver.sh --plan exits 0 and prints a line starting with each name.
targets() {
    local repo=$1 out t; shift
    [ -x "$root/bin/deliver.sh" ] || return 1
    local rc=0
    out=$("$root/bin/deliver.sh" "$repo" --plan 2>/dev/null) || rc=$?
    [ "$rc" -ne 7 ] || { printf 'origin unreadable: %s\n' "$repo"; exit 2; }
    [ "$rc" -eq 0 ] || return 1
    for t in "$@"; do grep -q "^$t " <<<"$out" || return 1; done
}
page_fresh() {
    local out hp size
    out=$("$root/bin/gate.sh" human "$dst" 2>&1) || return 1
    grep -q '^human: ok' <<<"$out" && ! grep -q 'note' <<<"$out" || return 1
    hp=$(awk 'NR == 1 && $0 == "---" { i = 1; next } i && $0 == "---" { exit } i && /^human_plan:/ { sub(/^human_plan: */, ""); print }' "$dst")
    case "$hp" in https://claude.ai/artifact/*) ;; *) return 1 ;; esac
    size=$("$root/bin/render-master.sh" "$dst" --stdout 2>/dev/null | wc -c)
    [ "$size" -gt 0 ] && [ "$size" -lt 204800 ]
}
goal_owned() {
    local out
    out=$("$root/bin/gate.sh" goal "$dst" 2>&1) || return 1
    ! grep -q 'note' <<<"$out" || return 1
    out=$("$root/bin/goal-trace.sh" "$dst" 2>/dev/null) || return 1
    grep -Eq 'owned ([0-9]+)/\1([^0-9]|$)' <<<"$out"
}

mcd_ok master-page.bats 1 2 3 4 5 6; say $? 'master page renders'
mcd_ok master-page.bats 7 8; say $? 'stale master page refused'
mcd_ok v-work.bats 9 10 && mcd_ok v-pm.bats 11; say $? 'close republishes master page'
mcd_ok deliver.bats 12 13 16; say $? 'one pull request per target'
mcd_ok deliver.bats 17; say $? 'conflict stops and resumes'
mcd_ok deliver.bats 14 15; say $? 'rerun opens no second pull request'
mcd_ok v-work.bats 22; say $? 'close writes pull request links'
mcd_ok session-branch.bats 29; say $? 'session branch cut from base'
mcd_ok deliver.bats 25; say $? 'protected branch names refused'
targets "$dt" main; say $? 'device-tests main target planned'
page_fresh; say $? 'device-sync-tests page fresh at artifact link'
goal_owned; say $? 'device-sync-tests goal tables owned'
targets "$dc" develop staging master; say $? 'digitally-core three targets planned'
printf 'bats output: %s\n' "$mcd_out"
exit "$worst"
