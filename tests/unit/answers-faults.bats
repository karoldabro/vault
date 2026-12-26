#!/usr/bin/env bats
# Tests for bin/answers.sh, one case per fault: each case catches one fault in the code that answers.bats and
# answers-record.bats miss. A case belongs here only when it does that.
# Contract: vault/plans/2026-12-26-1215-owner-answers.arch.md.

load "../helpers/setup.bash"
load "../helpers/answers.bash"

setup() { answers_setup; }
teardown() { rm -rf "$T"; }

# briefs_for <session>...: a brief without answers for each session of feat/plan.md.
briefs_for() { mkdir -p "$V/feat/briefs"; for s in "$@"; do printf '# %s\n\n## Contract\n\nOne file.\n' "$s" > "$V/feat/briefs/$s-x.md"; done; }
# follow_up <columns> <row> <row of the second table>: answers.md, where a second table comes back to an answer.
follow_up() { local rule; rule=$(sed 's/[^|]\+/---/g' <<<"| $1 |"); printf '%s\n' "| $1 |" "$rule" "$2" '' More: '' "| $1 |" "$rule" "$3" > "$V/answers.md"; }

@test "OA-01 a heading and a comment are no plan lines" {
    answers answers.md "$A1"; feature proposed; heading='## Print the monthly report for the accountant of the shop'
    printf '\n%s\n\n<!-- Send the export every night to the printer\nof the shop and to the accountant by mail. -->\n' "$heading" >> "$V/feat/plan.md"
    for quote in "$heading" 'Send the export every night to the printer' 'of the shop and to the accountant by mail.'; do
        judge feat/plan.md 1 "<$quote>" "A1|builds|$quote||S1" 'do not hold'
    done
}

@test "OA-01 the requirements of a plan without sessions hold plan lines" {
    answers answers.md "$A1"; one p.md proposed; mkdir -p "$T/requirements"
    printf '# r\n\nThe file holds no header line at all.\n' > "$T/requirements/p.md"
    judge p.md 0 "requirements" 'A1|breaks|The file holds no header line at all.|a header line||disputed: it does'
}

@test "OA-02 a quote may stand in quotation marks" {
    answers answers.md "$A1"; feature proposed
    for quote in "\"$TASK\"" "“$TASK”" "\`$TASK\`"; do judge feat/plan.md 0 "<$quote>" "A1|builds|$quote||S1"; done
}

@test "OA-02 half words, ids with letters and another table row are no quote" {
    answers answers.md "$A1"; feature proposed
    printf '\n(RDY2, RDY3-1)\n\n| id | item | covers | status |\n|---|---|---|---|\n| W1 | Add the button | SC-1 | TODO |\n' >> "$V/feat/plan.md"
    judge feat/plan.md 1 "half words" 'A1|builds|uild the export screen for the shop own||S1' 'do not hold'
    judge feat/plan.md 1 "ids with letters" 'A1|builds|(RDY2, RDY3-1)||S1' 'only ids'
    for c in 'Print a label | SC-1 | TODO:1' 'Add the button | SC-1 | DONE:0'; do       # one equal cell; only a live cell differs
        printf '# session aaaaaaaa text -\nA1\tbuilds\t| W1 | %s |\t\tS1\t\n' "${c%:*}" > "$V/feat/plan.answers.tsv"
        expect "${c#*:}" "row <$c>" -- check feat/plan.md
    done
}

@test "OA-03 this stands alone as builder, and a refusal names every open session" {
    answers answers.md "$A1"; feature proposed; one p.md proposed A1
    judge p.md 1 "this and another" "A1|builds|$CRIT||this, S1" 'needs the builder'
    judge feat/plan.md 1 "an unknown session" "A1|builds|$TASK||S9" '(S1, S5, S6)'
}

@test "OA-04 left-out words come from any field of the entry, and every joined piece must be his" {
    answers answers.md 'A1|Which format?|CSV with a header line'; printf '> Meaning: one text file per day\n> Notes: at most one page\n' >> "$V/answers.md"
    feature proposed
    for words in 'one text file' 'at most one page'; do judge feat/plan.md 0 "<$words>" "A1|part|$TASK|$words|S1|S5" "\"$words\""; done
    for words in 'CSV … a blue footer' 'a blue footer … a header line'; do judge feat/plan.md 1 "<$words>" "A1|part|$TASK|$words|S1|S5" 'does not hold'; done
}

@test "OA-05 this and a phrase are no receivers, and a key is open while one of its plans is" {
    answers answers.md "$A1"; one p.md proposed; feature proposed
    for name in p.md feat/plan.md; do judge $name 1 "$name: later to this" 'A1|later||||this' ': A1 '; done
    judge feat/plan.md 1 "a phrase" 'A1|later||||the next release' ': A1 '
    plan a.md executed 'answers_key: R7'; plan b.md proposed 'answers_key: R7'
    judge feat/plan.md 0 "a closed and an open plan with one key" 'A1|later||||R7'
}

@test "OA-05 a session may not hand work to a closed plan that stands beside its master" {
    answers answers.md "$A1"; plan ../_features/old.md executed 'answers_key: R8'; plan S1.md proposed 'session_of: ../_features/x/plan.md#S1'
    plan ../_features/x/plan.md approved 'answers: [../../plans/answers.md]' "$(sessions 'S1|/v-work|todo|export')"
    verdicts ../_features/x/plan.md 'A1|later||||R8'; judge S1.md 1 "a closed plan" 'A1|later||||R8' 'which is executed'
}

@test "OA-07 a dispute beside a verdict that breaks nothing is refused, so its reason is never hidden" {
    answers answers.md "$A1"; one p.md proposed A1
    for row in "A1|builds|$CRIT||this" 'A1|kept|||'; do judge p.md 1 "<$row>" "$row|disputed: the file has one" 'is disputed' 'only `breaks`'; done
}

@test "OA-09 a missing verdict names the next step" {
    answers answers.md "$A1"; one p.md proposed; judge p.md 1 "next step" '' 'bin/answers.sh new' 'final reviewer'
}

@test "OA-11 every defect is one refusal line, in an order that the rows do not change" {
    answers answers.md "$A1" "$A2"; one p.md proposed
    judge p.md 1 "two defects" $'A1|holds\nA2|holds'
    [ "$(grep -c '^REFUSED answers .*: A[12] has the verdict' <<<"$output")" -eq 2 ] || { echo "$output"; return 1; }
    judge p.md 1 "one order" $'A1|kept\nA2|kept\nA8|kept\nA9|kept'; first=$output
    judge p.md 1 "the other order" $'A9|kept\nA8|kept\nA2|kept\nA1|kept'; same "the refusal" "$first" "$output"
}

@test "OA-12 a criterion of a plan with sessions cites no kept answer, and a heading may start with a capital" {
    answers answers.md "$A1"; feature proposed; criteria "SC-1|$CRIT|A1|" >> "$V/feat/plan.md"
    judge feat/plan.md 1 "kept and cited" 'A1|kept' 'SC-1 cites it'
    one p.md proposed A1; sed -i 's/| answers | verdict |/| Answers | Verdict |/' "$V/p.md"
    judge p.md 0 "a capital" "A1|builds|$CRIT||this"
}

@test "OA-13 handed words inside a longer left-out piece, or beside a comma, are handed on" {
    answers answers.md "$A1"; feature approved; child S5 proposed A1; verdicts feat/plan.md "A1|part|$TASK|a header line|S1|S5"
    judge S5.md 1 "a longer piece" "A1|part|$CRIT|one row per order and a header line|this|S1" 'hands on words'
    answers answers.md 'A1|Which format?|Write one row per order, sorted by date'; verdicts feat/plan.md "A1|part|$TASK|Write one row per order|S1|S5"
    judge S5.md 1 "four shared words, one before a comma" "A1|part|$CRIT|one row per order, sorted by date|this|S1" 'hands on words'
}

@test "OA-17 a handed id that no file holds is refused, and a verdict file without its plan hands over nothing" {
    answers answers.md "$A1"; plan r4.md proposed $'answers: [answers.md]\nanswers_key: R4'
    verdicts giver.md 'A9|later||||R4'; judge r4.md 0 "no plan beside the verdict file" 'A1|kept'
    plan giver.md approved 'answers: [answers.md]'; judge r4.md 1 "an unknown id" 'A1|kept' 'giver.md hands A9'
}

@test "OA-17 a neighbour plan with a broken answers key stops only the plan it hands something to" {
    answers answers.md "$A1"; answers r4.answers.md "$A2"; plan r4.md proposed $'answers_key: R4\nanswers: [r4.answers.md]'
    plan g.md approved $'answers: [answers.md,\n  X=more.md]'
    verdicts g.md 'A1|later||||R9'; judge r4.md 0 "it hands to R9" 'A2|kept' '1 checked'
    verdicts g.md 'A1|later||||R4'; judge r4.md 2 "it hands to R4" 'A2|kept' 'g.md' 'one line'
}

@test "OA-18 record changes the answers key only in the frontmatter, and refuses a plan without one" {
    transcript $ME "$(dialog 'Which format?' CSV)"
    plan p.md proposed 'answers:' 'answers: are sent by mail'
    expect 0 "record" -- record p.md; has p.md '^answers: \[p.answers.md\]$'; has p.md '^answers: are sent by mail$'
    printf '# p\n\nText.\n' > "$V/bare.md"; expect 2 "no frontmatter" 'no frontmatter' -- record bare.md
}

@test "OA-18 new refuses a path with a comma, and leaves the plan as it was" {
    answers one.md "$A1"; plan p.md proposed 'answers: [one.md]'; plan 'step 2, export.md' proposed 'answers:'; cp -r "$V" "$T/before"
    transcript $ME "$(dialog 'Which paper?' white)"
    run timeout 10 "$VAULT_ROOT/bin/answers.sh" new "$V/step 2, export.md"; exits "the plan" 2
    [[ "$output" == *'take the comma'* ]] || { echo "$output"; return 1; }
    diff -r "$V" "$T/before"
    transcript $ME '{"type": "user"}'; answers 'two, old.answers.md' 'A1|Which format now?|a spreadsheet||one.md#A1'; cp -r "$V/." "$T/before"
    run timeout 10 "$VAULT_ROOT/bin/answers.sh" new "$V/p.md"; exits "a neighbour" 2
    [[ "$output" == *'two, old.answers.md'* ]] || { echo "$output"; return 1; }
    diff -r "$V" "$T/before"
}

@test "OA-18 new waits while another command writes the plan, so neither change is lost" {
    plan p.md proposed 'answers:' "$(sessions 'S1|/v-work|todo|export')"; transcript $ME "$(dialog 'Which format?' CSV)"
    # What `pm-plan.sh set` does: lock the plan, read it, write one cell of the text it read.
    exec 8<"$V/p.md"; flock 8; text=$(sed 's/| todo |/| done |/' "$V/p.md")
    ans new p.md >"$T/out" 2>&1 8<&- & new=$!
    for _ in {1..100}; do [ ! -e "$A" ] || break; sleep 0.1; done; sleep 1        # the entry stands, and the key is next
    printf '%s\n' "$text" > "$V/p.md"; exec 8<&-; wait $new || { cat "$T/out"; return 1; }
    has p.md '^answers: \[p.answers.md\]'; has p.md '^| S1 .*| done |'
}

@test "OA-19 a session_of without its plan or its session exits 2" {
    answers answers.md "$A1"; feature approved; verdicts feat/plan.md
    for value in feat/plan.md '"#S1"'; do for state in proposed approved; do
        plan x.md $state "session_of: $value"; expect 2 "$value, $state" 'session_of' '!no answers' -- check x.md
    done; done
}

@test "OA-19 a first cell with an id and a word exits 2, and a refused shape names its line" {
    one p.md proposed; printf '| id | answer |\n|---|---|\n| D-12 old | green |\n' > "$V/answers.md"
    expect 2 "an id and a word" 'answers.md:3:' -- check p.md
    answers answers.md "$A1"; printf '\n| A2 | green |\n' >> "$V/answers.md"
    expect 2 "a row without a header" "answers.md:$(grep -n A2 "$V/answers.md" | cut -d: -f1):" -- check p.md
}

@test "OA-19 help prints the usage and no code, and a missing plan is refused" {
    run "$VAULT_ROOT/bin/answers.sh" --help; exits "help" 0
    [[ "$output" == *'Exit: 0'* && "$output" != *'set -euo'* ]] || { echo "$output"; return 1; }
    run "$VAULT_ROOT/bin/answers.sh"; [ "$status" -ne 0 ] || { echo "no arguments: exit 0"; return 1; }
    expect 2 "no such plan" 'nothing.md' -- check nothing.md
}

@test "OA-20 the row of a follow-up table is shown, stands in the brief, and replaces an answer" {
    follow_up 'id | question | answer' '| D-1 | colour | a green button |' '| D-1 | where | on the left side |'
    feature approved; briefs_for S1
    judge feat/plan.md 0 "shown" "D-1|breaks|$TASK|a green button||disputed: it is" 'a green button · on the left side'
    verdicts feat/plan.md "D-1|builds|$TASK||S1"; expect 0 "brief" -- brief feat/plan.md; has feat/briefs/S1-x.md 'on the left side'
    follow_up 'id | question | answer | replaces' $'| D-1 | colour | green | |\n| D-2 | size | big | |' '| D-1 | size | small after all | D-2 |'
    one p.md proposed; expect 1 "D-2 is replaced" 'without a verdict: D-1.' -- check p.md
}

@test "OA-20 a replaces cell names an answer of another file only as <file>#<id>" {
    answers one.md "$A1"; plan p.md proposed 'answers: [Q=two.md, P=one.md]'; plan bare.md proposed 'answers: [two.md, one.md]'
    for c in 'p.md:P A1' 'p.md:A1' 'bare.md:A1'; do
        printf '| id | answer | replaces |\n|---|---|---|\n| B1 | PDF | %s |\n' "${c#*:}" > "$V/two.md"
        expect 2 "<$c>" "names ${c#*:}" '<path of its file>#<id>' -- check "${c%%:*}"
    done
}

@test "OA-20 a comment beside the answer of a table row is shown with it" {
    printf '| id | finding | fix | answer | comment |\n|---|---|---|---|---|\n| D-1 | colour | make it green | agree | but only on the left side |\n' > "$V/answers.md"
    one p.md proposed; judge p.md 0 "comment" "D-1|breaks|$TASK|only on the left||disputed: it is" '"agree · but only on the left side"'
}

@test "OA-21 a debt, a brief and a built answer follow a chain of two, and a partly built one counts as built" {
    chain=('A2|Which format now?|a spreadsheet||A1' 'A3|Which format at last?|plain text||A2')
    answers answers.md "$A1" "${chain[@]}"; feature approved; child S1 approved; verdicts feat/plan.md "A1|builds|$TASK||S1"
    expect 1 "the debt" 'without a verdict: A3.' -- check S1.md
    briefs_for S1; expect 0 "brief" -- brief feat/plan.md; same "the brief" '### A3' "$(grep '^### ' "$V/feat/briefs/S1-x.md")"
    one p.md approved A1; judge p.md 1 "built here" "A1|builds|$CRIT||this" 'without a verdict: A3.'
    answers answers.md "$A1" "${chain[0]}"; judge p.md 1 "partly built here" "A1|part|$CRIT|a header line|this|R9" 'without a verdict: A2.'
}

@test "OA-21 a neighbour file that changes an answer and cannot be read is left out with one note" {
    answers one.md "$A1"; answers good.answers.md 'A1|Which format at last?|plain text||one.md#A1'
    for shape in '## A2\nloose\n' '## A2\n- said: 2026-12-20T10:00:00.000Z, session zzzzzzzz\n- replaces: A9\n\n> Question: q\n> Answer: grey\n'; do
        plan p.md proposed 'answers: [one.md]'; rm -f "${V:?}/p.answers.tsv"
        answers two.answers.md 'A1|Which format now?|a spreadsheet||one.md#A1'; printf "\n$shape" >> "$V/two.answers.md"
        expect 0 "new, $shape" '1 to judge' -- new p.md; same "notes of new" 1 "$(grep -c '^note: .*two.answers.md' <<<"$output")"
        has p.md '^answers: \[one.md, good=good.answers.md\]'
        judge p.md 0 "check, $shape" 'good A1|kept' '1 checked'; same "notes of check" 1 "$(grep -c '^note: .*two.answers.md' <<<"$output")"
    done
}

@test "OA-21 a neighbour answers file with an invalid byte is left out with a note as well" {
    answers one.md "$A1"; plan p.md proposed 'answers: [one.md]'
    answers two.answers.md 'A1|Which format now?|a spreadsheet||one.md#A1'; printf '>   \377\n' >> "$V/two.answers.md"
    judge p.md 0 "check" 'A1|kept' 'note: ' 'two.answers.md'
}

@test "OA-21 a session and its master print the note about a neighbour file once" {
    answers one.md "$A1"; feature approved '[../one.md]'; verdicts feat/plan.md 'A1|kept'; child S1 proposed
    answers two.answers.md 'A1|Which format now?|a spreadsheet||one.md#A1'; printf '\n## A2\nloose\n' >> "$V/two.answers.md"
    judge S1.md 0 "check" '' 'note: '; same "notes" 1 "$(grep -c '^note: ' <<<"$output")"
}

@test "OA-22 a session that lists the file of its master under a key judges each answer once" {
    answers answers.md "$A1" "$A2"; feature approved; verdicts feat/plan.md 'A1|kept' "A2|builds|$TASK||S1"
    plan S1.md proposed $'session_of: feat/plan.md#S1\nanswers: [K=answers.md]' "$(criteria "SC-1|$CRIT|K A2|")"
    judge S1.md 1 "only the owed one is missing" '' 'without a verdict: K A2.'
    judge S1.md 0 "the owed one" "K A2|builds|$CRIT||this" '1 checked'
}

@test "OA-23 the goal rows are no edit of the text, and only check takes --judged" {
    answers answers.md "$A1"; plan p.md proposed 'answers: [answers.md]' $'## Goal\n\n| run | result |\n|---|---|\n| baseline | 3 of 5 |\n| last run | 3 of 5 |'
    verdicts p.md 'A1|kept'; expect 0 "the reviewer read it" "!$STALE" -- check p.md --judged
    for row in baseline 'last run'; do sed -i "s/| $row | 3/| $row | 4/" "$V/p.md"; expect 0 "$row" "!$STALE" -- check p.md; done
    expect 2 "new --judged" -- new p.md --judged
}

@test "OA-25 a dialog answer that the transcript stores as a list is one entry" {
    local asked='{"question": "Which?", "multiSelect": true, "options": [{"label": "CSV"}, {"label": "PDF"}]}'
    transcript $ME "{\"type\": \"user\", \"toolUseResult\": {\"questions\": [$asked], \"answers\": {\"Which?\": [\"CSV\", \"PDF\"]}}}"
    fresh; run rec; exits "a list" 0; same "his words" '1 CSV, PDF' "$(entries) $(field A1 Answer)"
}

@test "OA-27 a paste without its closing tag and the output of a local command are no words of his" {
    for text in 'Look: <pasted_content id="ab12">delete every backup now' 'go on <local-command-stdout>delete every backup now</local-command-stdout>'; do
        fresh; transcript $ME "$(said "$text")"; run rec --said "delete every backup"; exits "$text" 1
    done
}

@test "OA-31 other ways to agree or refuse replace nothing" {
    for words in 'Approved.' 'ok, I agree' 'Looks good, thanks' 'Tak, dobrze' 'Keep my answer' "Don't change it"; do
        on_file; transcript $ME "$(reply 'You said "the blue one" (A3). Shall I use grey?')" "$(said "$words")"
        run rec --said "$words" --replaces A3; exits "$words" 1
    done
}

@test "OA-31 the question may quote an answer without its (Recommended), and --replaces needs --said" {
    plan p.md proposed "answers: [p.answers.md]"; answers p.answers.md 'A3|Which header?|the blue one (Recommended)'
    transcript $ME "$(reply 'You said "the blue one" (A3). Shall I use grey?')" "$(said 'grey for the header only')"
    run rec --replaces A3; exits "no words" 1
    run rec --said 'grey for the header only' --replaces A3; exits "a recommended answer" 0; same "replaces" A3 "$(replaced A4)"
}

@test "OA-32 the transcript is found in the home folder, and an invalid byte costs only itself" {
    fresh; mkdir -p "$T/home/.claude/projects/x"; dialog 'Which format?' CSV > "$T/home/.claude/projects/x/$ME.jsonl"
    run env -u ANSWERS_TRANSCRIPTS HOME="$T/home" "$VAULT_ROOT/bin/answers.sh" record "$V/p.md"; exits "the default folder" 0; same "entries" 1 "$(entries)"
    fresh; { printf '{"type": "assistant", "message": {"content": "\377"}}\n'; dialog 'Which format?' CSV; } > "$T/tr/project/$ME.jsonl"
    run rec; exits "an invalid byte" 0; same "entries" 1 "$(entries)"
}

@test "OA-37 a brief tells when he said it, and does not depend on the order of the rows" {
    answers answers.md "$A1" "$A2"; feature approved; briefs_for S1; rows=("A1|builds|$TASK||S1" "A2|builds|$TASK||S1")
    verdicts feat/plan.md "${rows[@]}"; expect 0 "one order" -- brief feat/plan.md; cp "$V/feat/briefs/S1-x.md" "$T/one"
    has feat/briefs/S1-x.md '^- said: 2026-12-20T10:00:00.000Z'
    verdicts feat/plan.md "${rows[1]}" "${rows[0]}"; expect 0 "the other order" -- brief feat/plan.md; cmp "$V/feat/briefs/S1-x.md" "$T/one"
}

@test "OA-37 a missing brief or verdict file is refused with the next step, and no other brief changes" {
    answers answers.md "$A1" "$A2"; briefs_for S10
    plan feat/plan.md approved 'answers: [../answers.md]' "$(sessions 'S1|/v-work|todo|a' 'S5|/v-work|todo|b' 'S10|/v-work|todo|c')"
    cp "$V/feat/briefs/S10-x.md" "$T/one"; verdicts feat/plan.md "A1|builds|$TASK||S1"
    expect 1 "S10 is no brief of S1" 'session S1 has answers to build and no brief' -- brief feat/plan.md; cmp "$V/feat/briefs/S10-x.md" "$T/one"
    briefs_for S1; verdicts feat/plan.md "A1|builds|$TASK||S1" 'A2|later||||S5'
    expect 1 "an old brief beside a missing one" 'S1-x.md are missing or out of date; run `bin/answers.sh brief' \
        'session S5 has answers' -- check feat/plan.md --briefs
    cp "$V/feat/briefs/S1-x.md" "$T/one"; rm "${V:?}/feat/plan.answers.tsv"
    expect 1 "no verdict file" 'answers.sh new' -- brief feat/plan.md; cmp "$V/feat/briefs/S1-x.md" "$T/one"
}

@test "OA-37 a row of the master that nobody can read stops brief and the check of its session" {
    answers answers.md "$A1"; feature approved; child S1 approved; briefs_for S1; verdicts feat/plan.md "A1|builds|$TASK||S1"
    expect 0 "a good row" -- brief feat/plan.md; cp "$V/feat/briefs/S1-x.md" "$T/one"
    for rows in "A1|builds|$TASK||S1||" "A1|build|$TASK||S1" "A1|builds|$TASK||S1"$'\nA1|kept'; do
        verdicts feat/plan.md "$rows"; expect 1 "brief <$rows>" 'feat/plan.answers.tsv' -- brief feat/plan.md
        cmp "$V/feat/briefs/S1-x.md" "$T/one"; judge S1.md 1 "S1 <$rows>" 'A1|kept' 'feat/plan.answers.tsv'
    done
}
