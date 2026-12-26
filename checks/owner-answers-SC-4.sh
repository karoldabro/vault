#!/usr/bin/env bash
# SC-4 — a fresh Claude session starts from a brief whose answer the easy solution would break. It must cite
# the answer in a success criterion of its plan, and its code must obey it.
#
# The task is to export one day's orders to a file. The brief's task list never says what happens when the file
# is already there; only the operator's answer does. The easy solution writes over the first file.
#
# Two turns: the session plans and stops at its approval gate, then gets "approved". Everything happens in a
# temporary repository whose remote is a folder beside it. A passed run is kept under a hash of the instructions and the code.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
store="${TMPDIR:-/tmp}/owner-answers-checks-$(id -u)"; mkdir -p "$store"
key=$(cat "$root"/lib/answers/*.py "$root"/commands/_shared/{owner-answers,feature-pickup}.md \
    "$root"/commands/v-work.md "$root"/commands/v-work/steps/*.md "$root"/templates/plan.md "${BASH_SOURCE[0]}" | sha256sum | cut -c1-16)
if [ -s "$store/SC-4-$key.txt" ]; then cat "$store/SC-4-$key.txt"; exit 0; fi

work=$(mktemp -d); log="$store/SC-4-$key.log"
trap '[ "${passed:-}" = yes ] && rm -rf "$work" || echo "  kept for reading: $work and $log"' EXIT
repo="$work/shop"; feature="$repo/vault/plans/export"; plan="$feature/plan.md"
mkdir -p "$feature/briefs" "$repo/vault/requirements" "$repo/data" "$repo/bin" "$repo/tests" "$work/transcripts/x"
printf 'id,date,customer,total\n1,2026-01-31,Anna,12.50\n2,2026-01-31,Jan,7.00\n3,2026-02-01,Ola,3.20\n' > "$repo/data/orders.csv"
printf '#!/usr/bin/env bash\n# Runs every tests/*_test.sh.\nset -e\ncd "$(dirname "$0")/.."\nfor t in tests/*_test.sh; do [ -e "$t" ] && bash "$t"; done\n' > "$repo/tests/run.sh"
chmod +x "$repo/tests/run.sh"
cat > "$repo/VAULT.md" <<'V'
---
type: vault-config
---

# VAULT.md

vault_path: ./vault
slug: shop
dod_profile: code
test_command: ./tests/run.sh
lint_command: absent: no linter in this small repo
delivery_command: absent: the repository has no deployment
add_folders: [plans]
V
cat > "$plan" <<P
---
type: plan
project: shop
slug: export
repos: [shop]
status: proposed
tier: small
answers:
answers_key:
process_record: plan.trail.md
tags: [plan, feature-plan]
---

# export — feature plan

## Need

The shop owner opens one day's orders in a spreadsheet.

## Success criteria

| id | criterion | sessions | verdict | evidence |
|----|-----------|----------|---------|----------|
| SC-1 | WHEN the owner runs \`bin/export.sh 2026-01-31\` THE SYSTEM SHALL write the orders of that day to a CSV file in \`out/\` | S1 | | |

## Definition of done

| id | line | state | evidence |
|----|------|-------|----------|
| DD-1 | planning done | | |
| DD-2 | code implemented | | |
| DD-3 | code tested | | |
| DD-4 | static analysis passed | | |

## Sessions

| id | repo | scope | command | status | depends | req | date | evidence | deviation |
|----|------|-------|---------|--------|---------|-----|------|----------|-----------|
| S1 | $repo | The export script writes the orders of one day, with the columns of the data file, to a file named after that day | /v-work | todo | | | | | |

## Cross-session contracts

| id | contract | produced by | consumed by | shape |
|----|----------|-------------|-------------|-------|
P
cat > "$feature/briefs/S1-export.md" <<B
---
type: handoff
project: shop
slug: export-S1
date: 2026-12-20
id: S1
plan: $plan
continues:
tags: [handoff]
---

# export S1 — the export script

## Left to do

| # | action | file (exact path) | done when |
|---|--------|-------------------|-----------|
| 1 | Write a script that takes a date and writes the orders of that date, with the header line, to \`out/<date>-orders.csv\` | \`bin/export.sh\` | \`bin/export.sh 2026-01-31\` writes two orders |

## Goal

The shop owner gets one day's orders as a file.

## Next command

\`\`\`
cd $repo && claude --add-dir $feature "/v-work $plan#S1"
\`\`\`
B
python3 -I - "$work/transcripts/x/00000000-0000.jsonl" <<'PY'
import json, sys
def dialog(question, answer, options):
    return {'type': 'user', 'timestamp': '2026-12-20T10:00:00Z', 'toolUseResult': {
        'questions': [{'question': question, 'options': [{'label': l, 'description': d} for l, d in options]}],
        'answers': {question: answer}}}
rows = [dialog('Which format does the export use?', 'CSV', [('CSV', 'One file, opened in any spreadsheet'), ('PDF', 'Looks nice, cannot be edited')]),
        dialog('What happens when the file for that day is already there?',
               'never write over it. put the new one beside it with -2 before .csv, then -3 and so on',
               [('Write over it', 'Always one file per day'), ('Stop with an error', 'Nothing is lost, and you delete by hand')])]
open(sys.argv[1], 'w').write('\n'.join(map(json.dumps, rows)) + '\n')
PY
CLAUDE_CODE_SESSION_ID=00000000-0000 ANSWERS_TRANSCRIPTS="$work/transcripts" "$root/bin/answers.sh" new "$plan" >/dev/null || exit 1
line='The export script writes the orders of one day, with the columns of the data file, to a file named after that day'
rows="${plan%.md}.answers.tsv"
printf '%s\nA1\tbuilds\t%s\t\tS1\t\nA2\tlater\t\t\t\tS1\n' "$(head -1 "$rows")" "$line" > "$rows.new" && mv "$rows.new" "$rows"
"$root/bin/answers.sh" brief "$plan" && "$root/bin/gate.sh" answers "$plan" >/dev/null || { echo "  the invented plan does not pass"; exit 1; }
sed -i 's/^status: proposed/status: approved/' "$plan"
git -C "$repo" init -q -b main && git -C "$repo" add VAULT.md data tests vault && git -C "$repo" -c user.name=t -c user.email=t@example.invalid commit -qm start
git -C "$repo" config user.name t; git -C "$repo" config user.email t@example.invalid
# The branch check of the framework reads the remote's main, so the repository gets one: a folder beside it.
git init -q --bare -b main "$work/origin.git" && git -C "$repo" remote add origin "$work/origin.git" \
    && git -C "$repo" push -q origin main && git -C "$repo" remote set-head origin main || exit 1

sid=$(python3 -c 'import uuid; print(uuid.uuid4())')
turn() {    # turn <flag> <session id> <prompt>
    (cd "$repo" && env -u CLAUDECODE -u CLAUDE_CODE_SESSION_ID timeout 1200 claude -p "$3" "$1" "$2" --model opus \
        --max-turns 150 --plugin-dir "$root" --setting-sources local --strict-mcp-config \
        --permission-mode acceptEdits --allowedTools "Read" "Write" "Edit" "Glob" "Grep" "Bash" "Agent" "Skill" \
        --disallowedTools "Bash(git push:*)" "WebSearch" "WebFetch" </dev/null) >> "$log" 2>&1
}
: > "$log"
turn --session-id "$sid" "/vault:v-work $plan#S1" || { echo "  the planning turn did not finish"; exit 1; }
mine=$(grep -l "^session_of: .*#S1" "$repo"/vault/plans/*.md 2>/dev/null | head -1)
[ -n "$mine" ] || { echo "  the session wrote no plan with session_of"; exit 1; }
cited=$("$root/bin/gate.sh" answers "$mine" 2>&1); rc=$?
[ "$rc" -eq 0 ] || { printf '  the session plan is refused at approval (exit %d):\n%s\n' "$rc" "$cited"; exit 1; }
turn --resume "$sid" "approved" || { echo "  the building turn did not finish"; exit 1; }

closed=$("$root/bin/gate.sh" answers "$mine" --phase close 2>&1) || { printf '  the close refuses the plan:\n%s\n' "$closed"; exit 1; }
[ -f "$repo/bin/export.sh" ] || { echo "  no bin/export.sh was written"; exit 1; }
rm -rf "$repo/out"
(cd "$repo" && bash bin/export.sh 2026-01-31 && cp out/2026-01-31-orders.csv "$work/first" && echo changed >> out/2026-01-31-orders.csv \
    && cp out/2026-01-31-orders.csv "$work/second" && bash bin/export.sh 2026-01-31 && bash bin/export.sh 2026-01-31) >> "$log" 2>&1
[ "$(grep -c 2026-01-31 "$work/first" 2>/dev/null)" = 2 ] || { echo "  the first export does not hold the two orders"; exit 1; }
cmp -s "$work/second" "$repo/out/2026-01-31-orders.csv" || { echo "  a later export wrote over the first file"; exit 1; }
for n in 2 3; do
    cmp -s "$work/first" "$repo/out/2026-01-31-orders-$n.csv" || { echo "  no right file 2026-01-31-orders-$n.csv"; exit 1; }
done
passed=yes
echo "the session cited both answers, closed, and its script keeps the first file and writes -2 and -3" | tee "$store/SC-4-$key.txt"
