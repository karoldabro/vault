#!/usr/bin/env bash
# Invented plans, answers files, verdict files and transcripts for the tests of bin/answers.sh.
# Every path is relative to $V, a `plans/` folder under $T.

answers_setup() {
    export VAULT_ROOT="${VAULT_ROOT:-/code}"
    T="$(mktemp -d)"; V="$T/plans"; mkdir -p "$V" "$T/tr/project"
    export CLAUDE_CODE_SESSION_ID=aaaaaaaa-1111 ANSWERS_TRANSCRIPTS="$T/tr"
    transcript aaaaaaaa-1111 '{"type": "user"}'
    A="$V/p.answers.md"; ME=aaaaaaaa-1111        # where `record` writes for p.md, and the session it reads
    TASK='Build the export screen for the shop owner with one file per day.'      # the line every plan holds
    CRIT='WHEN the owner exports a day THE SYSTEM SHALL write one row per order'
    A1='A1|Which format for the export file?|CSV with one row per order and a header line'
    A2='A2|Which colour for the button?|a green button on the left side'
    STALE='not the one the reviewer compared'
}

ans() { "$VAULT_ROOT/bin/answers.sh" "$1" "$V/$2" "${@:3}"; }

# plan <path> <status> <frontmatter lines> [<body>]: a plan with one quotable task line.
plan() {
    mkdir -p "$(dirname "$V/$1")"
    printf -- '---\ntype: plan\nstatus: %s\n%s\n---\n\n# p\n\n## Task\n\nBuild the export screen for the shop owner with one file per day.\n\n%s\n' \
        "$2" "$3" "${4:-}" > "$V/$1"
}

# sessions "<id>|<command>|<status>|<scope>"...: a Sessions table.
sessions() {
    printf '## Sessions\n\n| id | repo | scope | command | status | depends |\n|---|---|---|---|---|---|\n'
    local s id cmd st scope
    for s in "$@"; do IFS='|' read -r id cmd st scope <<<"$s"; printf '| %s | /x | %s | %s | %s | |\n' "$id" "$scope" "$cmd" "$st"; done
    printf '\n'
}

# criteria "<id>|<criterion>|<answers>|<verdict>"...: a Success criteria table.
criteria() {
    printf '## Success criteria\n\n| id | criterion | kind | how | check | expect | answers | verdict | evidence |\n|---|---|---|---|---|---|---|---|---|\n'
    local s id text cites verdict
    for s in "$@"; do IFS='|' read -r id text cites verdict <<<"$s"; printf '| %s | %s | behaviour | command | `x` | exit 0 | %s | %s | |\n' "$id" "$text" "$cites" "$verdict"; done
    printf '\n'
}

# answers <path> "<id>|<question>|<answer>[|<session>[|<replaces>]]"...: an answers file as `record` writes it.
answers() {
    mkdir -p "$(dirname "$V/$1")"
    printf -- '---\ntype: answers\n---\n' > "$V/$1"
    local file=$1 s id q a sid old; shift
    for s in "$@"; do
        IFS='|' read -r id q a sid old <<<"$s"
        printf '\n## %s\n- said: 2026-12-20T10:00:00.000Z, session %s\n' "$id" "${sid:-zzzzzzzz}"
        [ -z "$old" ] || printf -- '- replaces: %s\n' "$old"
        printf '\n> Question: %s\n> Answer: %s\n' "$q" "$a"
    done >> "$V/$file"
}

# verdicts <plan path> "<id>|<verdict>|<plan line>|<words>|<builder>|<receiver>"...: the reviewer's file.
verdicts() {
    local file="$V/${1%.md}.answers.tsv"; shift
    printf '# session aaaaaaaa text -\n' > "$file"
    [ $# -eq 0 ] || printf '%s\n' "$@" | tr '|' '\t' >> "$file"
}

# transcript <session id> <json line>...: the transcript of a session.
transcript() { local sid=$1; shift; printf '%s\n' "$@" > "$T/tr/project/$sid.jsonl"; }

# dialog <question> <answer> [<time>] [<options as JSON>] [<multiSelect>] [<note>]: an answered AskUserQuestion.
dialog() {
    python3 -c 'import json, sys
q, a, t, options, multi, note = (sys.argv[1:] + [""] * 6)[:6]
print(json.dumps({"type": "user", "timestamp": t or "2026-12-20T10:00:00.000Z",
    "message": {"role": "user", "content": [{"type": "tool_result", "content": "x"}]},
    "toolUseResult": {"questions": [{"question": q, "options": json.loads(options or "[]"), "multiSelect": multi == "true"}],
                      "answers": {q: a}, "annotations": {q: {"notes": note}} if note else {}}}))' "$@"
}

# said <text> [<time>] [<origin kind>]: a typed message. queued: the same text, stored as a queued message. reply: agent text.
said() {
    python3 -c 'import json, sys
text, t, kind = (sys.argv[1:] + [""] * 3)[:3]
print(json.dumps({"type": "user", "timestamp": t or "2026-12-20T10:01:00.000Z", "origin": {"kind": kind or "human"},
                  "message": {"role": "user", "content": text}}))' "$@"
}
queued() {
    python3 -c 'import json, sys
print(json.dumps({"type": "attachment", "timestamp": "2026-12-20T10:01:30.000Z", "attachment": {"type": "queued_command",
                  "prompt": sys.argv[1], "origin": {"kind": sys.argv[2] if len(sys.argv) > 2 else "human"}}}))' "$@"
}
reply() {
    python3 -c 'import json, sys
print(json.dumps({"type": "assistant", "timestamp": "2026-12-20T10:00:30.000Z",
                  "message": {"content": [{"type": "text", "text": sys.argv[1]}]}}))' "$@"
}

# expect <exit> <case> [<text in the output> | !<text not in it>]... -- <answers.sh arguments>
expect() {
    local want=$1 name=$2 texts=() t; shift 2
    while [ "$1" != -- ]; do texts+=("$1"); shift; done; shift
    run ans "$@"
    [ "$status" -eq "$want" ] || { echo "$name: exit $status instead of $want: $output"; return 1; }
    for t in "${texts[@]}" '!Traceback'; do
        case "$t" in !*) [[ $output != *"${t#!}"* ]] ;; *) [[ $output == *"$t"* ]] ;; esac ||
            { echo "$name: wrong about <$t>: $output"; return 1; }
    done
}
# judge <plan> <exit> <case> <verdict rows> [<text>...]: check a plan with these rows, in $PHASE when it is set.
judge() {
    verdicts "$1" "$4"
    expect "$2" "$3" "${@:5}" -- check "$1" ${PHASE:+--phase "$PHASE"}
}
# one <path> <status> [<cited ids> [<verdict>]]: a plan without sessions, with one criterion.
one() { plan "$1" "$2" 'answers: [answers.md]' "$(criteria "SC-1|$CRIT|${3:-}|${4:-}")"; }
# feature <status> [<answers key> [<more frontmatter>]]: feat/plan.md, where S1, S5 and S6 are open.
feature() {
    plan feat/plan.md "$1" "answers: ${2:-[../answers.md]}${3:+$'\n'$3}" "$(sessions 'S1|/v-work|todo|export' 'S2|/v-team|dropped|mail' \
        'S3|/v-do|todo|label' 'S4|/v-work|done|login' 'S5|/v-team|doing|print' 'S6|/v-work|todo|list')"
}
# child <session> <status> [<cited ids> [<verdict>]]: <session>.md, the plan of one session of feat/plan.md.
child() { plan "$1.md" "$2" "session_of: feat/plan.md#$1" "$(criteria "SC-1|$CRIT|${3:-}|${4:-}")"; }
# set_line <file> <start of the line> <new rest>
set_line() { sed -i "s~^$2.*~$2 $3~" "$V/$1"; }
# has <file> <line pattern>: the file holds such a line; otherwise print the file.
has() { grep -q -- "$2" "$V/$1" || { echo "no <$2> in $1:"; cat "$V/$1"; return 1; }; }

# rec: `record` for p.md. fresh: p.md before the first `record`.
rec() { ans record p.md "$@"; }
fresh() { rm -f "$A"; plan p.md proposed "${1:-answers:}"; }
# same <case> <expected> <got>: equal, or the case name with both values. exits <case> <code>: the exit code of the
# last `run`, and never a stack trace.
same() { [ "$2" = "$3" ] || { printf 'case: %s\nexpected: %s\ngot: %s\n' "$@"; return 1; }; }
exits() { [[ "$output" != *Traceback* && "$status" -eq "$2" ]] || { printf '%s: expected exit %s, got %s\n%s\n' "$1" "$2" "$status" "$output"; return 1; }; }
# opts "<label>|<text>"...: the options of a dialog, as JSON. field <id> <name>: one field of an entry, read from its
# block quote. replaced <id>: what the entry replaces.
opts() { python3 -c 'import json, sys; print(json.dumps([dict(zip(("label", "description"), a.split("|"))) for a in sys.argv[1:]]))' "$@"; }
field() {
    awk -v head="## $1" -v name="> $2: " '
        $0 == head { inside = 1; next }  /^## / { inside = 0 }  !inside || !/^>/ { next }
        index($0, name) == 1 { on = 1; print substr($0, length(name) + 1); next }
        /^> (Question|Answer|Meaning|Notes): / { on = 0 }  on { print substr($0, 5) }' "$A"
}
replaced() { awk -v head="## $1" '$0 == head { inside = 1; next } /^## / { inside = 0 } inside && sub(/^- replaces: /, "")' "$A"; }
entries() { if [ -e "$A" ]; then grep -c '^## A[0-9]' "$A" || true; else echo 0; fi; }
# judged: the ids that a new verdict file asks for, so those that nothing replaced. table "<row>"...: answers in a table.
judged() { rm -f "$V/p.answers.tsv"; ans new p.md >/dev/null; grep -v '^#' "$V/p.answers.tsv" | cut -f1 | tr '\n' ' '; }
# on_file: five answers, of which A3 replaced A2. The next id is A13.
on_file() {
    plan p.md proposed "answers: [p.answers.md]"
    answers p.answers.md "A1|Which format?|CSV" "A2|Which header?|the red one" "A3|Which header?|the blue one||A2" \
        "A5|How often?|every week" "A12|Which font?|a serif one"
}
table() { { printf -- '---\ntype: answers\n---\n\n| id | question | answer |\n|---|---|---|\n'; printf '%s\n' "$@"; } > "$A"; }
