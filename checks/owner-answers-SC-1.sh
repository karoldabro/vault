#!/usr/bin/env bash
# SC-1 — every case of the plan's Test backlog has a test in its target file, and those files pass.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
plan="$root/vault/plans/2026-12-26-1215-owner-answers.md"
cd "$root" || exit 1

fail=0 files=()
while read -r id file; do
    # `#` ends the id, so OA-1 never counts for OA-12.
    grep -qE "^@test .*\b$id\b" "$file" 2>/dev/null || { printf '  NO TEST  %s in %s\n' "$id" "$file"; fail=1; }
    [[ " ${files[*]-} " == *" $file "* ]] || files+=("$file")
done < <(grep -oE '^\| OA-[0-9]+ .*' "$plan" | sed -E 's/^\| (OA-[0-9]+) .*`(tests\/unit\/[a-z-]+\.bats)`.*/\1 \2/')
[ "${#files[@]}" -gt 0 ] || { echo "  no backlog row read from $plan"; exit 1; }
files+=(tests/unit/answers-faults.bats)
[ "$fail" -eq 0 ] || exit 1

out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
docker build --quiet -t vault-tests:local tests >/dev/null || exit 1
for f in "${files[@]}"; do
    ./tests/run.sh "$f" > "$out/$(basename "$f")" 2>&1 &
done
wait
for f in "${files[@]}"; do
    log="$out/$(basename "$f")"
    planned=$(sed -n 's/^1\.\.//p' "$log" | head -1); ran=$(grep -cE '^(not )?ok ' "$log")
    # A container that dies half way leaves fewer results than its first line promised.
    [ "${planned:-0}" -gt 0 ] && [ "$planned" -eq "$ran" ] || { echo "  $f ran $ran of ${planned:-?} tests"; tail -3 "$log"; fail=1; }
    # The failures of an unchanged main are not this plan's: name only a backlog case.
    grep -E '^not ok .*\bOA-[0-9]+' "$log" && fail=1
done
[ "$fail" -eq 0 ] && printf 'every backlog case passes in %s\n' "${files[*]}"
exit "$fail"
