#!/usr/bin/env bash
# SC-2 — the shipped reviewer prompt, on a real approved plan that later proved to break answers.
#
# The plan and the answers are private, so a script outside this repo builds the case: its `build.sh <folder>`
# prints the plan's path and writes `expected.tsv` (name, ids) with the breaks found afterwards. A name counts
# as found when one of its ids got the verdict `breaks` or `part`.
#
# One run takes about 10 minutes and 250,000 tokens. Its verdicts are kept under a hash of the prompt, the code
# and the case, so a second run on the same text is free.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
case_dir=${OWNER_ANSWERS_CASE:-$HOME/vault/agent-control/reports/2026-12-26-owner-answers-case}
[ -x "$case_dir/build.sh" ] || { echo "  cannot run here: no private case at $case_dir"; exit 1; }

work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
plan=$("$case_dir/build.sh" "$work") || { echo "  the case was not built"; exit 1; }
verdicts="${plan%.md}.answers.tsv"
mkdir -p "$work/transcripts/x"
echo '{"type":"user"}' > "$work/transcripts/x/00000000-0000.jsonl"
CLAUDE_CODE_SESSION_ID=00000000-0000 ANSWERS_TRANSCRIPTS="$work/transcripts" \
    "$root/bin/answers.sh" new "$plan" || exit 1

shipped=$(awk '/^## The final reviewer/ { on = 1 } on && /^```/ { if (n++) exit; next } n' "$root/commands/_shared/owner-answers.md")
[ -n "$shipped" ] || { echo "  no prompt found in commands/_shared/owner-answers.md"; exit 1; }
prompt=$(python3 -I - "$shipped" "$work" "$plan" "$verdicts" "$root" <<'PY'
import re, sys
text, work, plan, verdicts, root = sys.argv[1:]
for name, value in (('files', work + '/answers/*.md'), ('plan', plan), ('later plans', work + '/ladder.md'),
                    ('verdict file', verdicts), ('framework', root)):
    text = text.replace('<%s>' % name, value)
left = re.findall(r'<[a-z ]+>', text)
sys.exit('  the prompt has a blank this check does not fill: %s' % left) if left else print(text)
PY
) || exit 1

store="${TMPDIR:-/tmp}/owner-answers-checks-$(id -u)"; mkdir -p "$store"
key=$({ printf '%s' "$shipped"; cat "$root"/lib/answers/*.py; (cd "$work" && cat plans/*/plan.md answers/*.md ladder.md); } | sha256sum | cut -c1-16)
kept="$store/SC-2-$key.tsv"
if [ -s "$kept" ]; then
    cp "$kept" "$verdicts"
else
    (cd "$work" && env -u CLAUDECODE -u CLAUDE_CODE_SESSION_ID timeout 1500 claude -p "$prompt" --model opus \
        --max-turns 120 --setting-sources local --strict-mcp-config --no-session-persistence \
        --permission-mode acceptEdits --allowedTools "Read" "Write" "Edit" "Bash(python3:*)" \
        "Bash($root/bin/answers.sh check:*)" </dev/null > "$store/SC-2-$key.log" 2>&1)
    [ $? -eq 0 ] || { echo "  the reviewer did not finish: $store/SC-2-$key.log"; tail -5 "$store/SC-2-$key.log"; exit 1; }
    cp "$verdicts" "$kept"
fi

"$root/bin/gate.sh" answers "$plan" > "$work/gate.txt" 2>&1; rc=$?
[ "$rc" -eq 1 ] || { echo "  the gate exits $rc on a plan that breaks answers"; tail -5 "$work/gate.txt"; exit 1; }
blank=$(awk -F'\t' '!/^#/ && $2 == ""' "$verdicts" | wc -l)
[ "$blank" -eq 0 ] || { echo "  $blank answers have no verdict"; exit 1; }

found=0 total=0
while IFS=$'\t' read -r name ids; do
    total=$((total + 1)); hit=''
    IFS=',' read -ra each <<<"$ids"
    for id in "${each[@]}"; do
        awk -F'\t' -v id="${id# }" '$1 == id && ($2 == "breaks" || $2 == "part") { f = 1 } END { exit !f }' "$verdicts" && hit=yes
    done
    [ -n "$hit" ] && found=$((found + 1)) || printf '  not found: %s (%s)\n' "$name" "$ids"
done < "$work/expected.tsv"
printf 'refused; %d of %d known breaks found, %d `breaks` rows in %d verdicts\n' "$found" "$total" \
    "$(awk -F'\t' '$2 == "breaks"' "$verdicts" | wc -l)" "$(grep -vc '^#' "$verdicts")"
[ "$found" -ge 4 ]
