#!/usr/bin/env bats
# Tests for bin/answers.sh check, new and brief: a plan is compared with every answer its operator gave.
# Contract: commands/_shared/owner-answers.md. The storing of his words is tested in answers-record.bats.

load "../helpers/setup.bash"
load "../helpers/answers.bash"

setup() { answers_setup; }
teardown() { rm -rf "$T"; }

@test "OA-01 a built answer needs its line in the plan, a brief or the requirements" {
    answers answers.md "$A1"; feature proposed
    printf '\n## Work items\n\nShow a red banner when the nightly export fails twice.\n
## Open questions\n\nShow a red banner when the nightly export fails twice.\nShould the export hold the refunded orders of last month?\n
## Open & deferred\n\nThe monthly mail to the accountant waits for the next release.\n' >> "$V/feat/plan.md"
    mkdir -p "$V/feat/briefs" "$T/requirements"; printf '# b\n\nWrite each order as one row with the total in cents.\n' > "$V/feat/briefs/S1-export.md"
    printf '# r\n\nThe owner finds every file of a year in one list.\n' > "$T/requirements/feat.md"
    for quote in "$TASK" 'Write each order as one row with the total in cents.' 'The owner finds every file of a year in one list.' \
        'Show a red banner when the nightly export fails twice.'; do
        judge feat/plan.md 0 "<$quote>" "A1|builds|$quote||S1" '1 built here'
    done
    printf '# r\n\nThe owner opens a file with one click on its name.\n' > "$V/feat/requirements.md"
    judge feat/plan.md 0 "requirements.md" 'A1|builds|The owner opens a file with one click on its name.||S1'
    for quote in 'Send the export every night to the printer of the shop.' 'Should the export hold the refunded orders of last month?' \
        'The monthly mail to the accountant waits for the next release.'; do
        judge feat/plan.md 1 "<$quote>" "A1|builds|$quote||S1" ': A1 '
    done
}

@test "OA-02 a quote is a whole line or eight words of it, and never only ids" {
    answers answers.md "$A1"; feature proposed
    printf '\n(A1, A2)\n\nShip it on Friday.\n' >> "$V/feat/plan.md"; mkdir -p "$V/feat/briefs"
    printf '# b\n\n## Answers\n\n> Answer: CSV with one row per order and a header line\n' > "$V/feat/briefs/S1-export.md"
    for quote in '' '(A1, A2)' 'Build the export screen for the shop' 'build the export screen for the shop owner' \
        '> Answer: CSV with one row per order and a header line'; do
        judge feat/plan.md 1 "<$quote>" "A1|builds|$quote||S1" ': A1 '
    done
    for quote in 'Build the export screen for the shop owner' 'Ship it on Friday.' '  Build  the export   screen for the shop owner '; do
        judge feat/plan.md 0 "<$quote>" "A1|builds|$quote||S1"
    done
    answers ready.md 'D-12|Which size?|big' 'D-13|Which font?|plain'; feature proposed '[RDY=../ready.md]'
    printf '\n(RDY D-12, RDY D-13)\n' >> "$V/feat/plan.md"
    judge feat/plan.md 1 "ids with their keys" $'RDY D-12|builds|(RDY D-12, RDY D-13)||S1\nRDY D-13|kept' ': RDY D-12 ' 'only ids'
}

@test "OA-03 the builder is an open session of the plan, or this in a plan without sessions" {
    answers answers.md "$A1"; feature proposed
    for row in "builds|$TASK|" "part|$TASK|a header line"; do
        [[ $row == part* ]] && to=R9 || to=''
        for who in '' S9 this S2 S3 S4 S1,S2; do judge feat/plan.md 1 "${row%%|*} by <$who>" "A1|$row|$who|$to" ': A1 '; done
        for who in S1 S5 S1,S5; do judge feat/plan.md 0 "${row%%|*} by <$who>" "A1|$row|$who|$to"; done
    done
    feature approved; judge feat/plan.md 0 "a done builder after approval" "A1|builds|$TASK||S4"
    for who in S2 S3; do judge feat/plan.md 1 "builder $who after approval" "A1|builds|$TASK||$who" "$who"; done
    one p.md proposed A1; judge p.md 0 "this without sessions" "A1|builds|$CRIT||this"
    for who in '' S1; do judge p.md 1 "<$who> without sessions" "A1|builds|$CRIT||$who" ': A1 '; done
}

@test "OA-04 a part needs its line, builder, receiver and the left-out words of that very answer" {
    answers answers.md "$A1" "$A2"; feature proposed; kept=$'\nA2|kept'
    judge feat/plan.md 0 "complete" "A1|part|$TASK|a header line|S1|S5$kept" '"a header line"' 'S5'
    for row in "|a header line|S1|S5" "$TASK||S1|S5" "$TASK|a header line||S5" "$TASK|a header line|S1|"; do
        judge feat/plan.md 1 "one cell empty <$row>" "A1|part|$row$kept" ': A1 '
    done
    for words in 'a blue footer' 'a green button' 'a head' 'A Header Line'; do
        judge feat/plan.md 1 "words <$words>" "A1|part|$TASK|$words|S1|S5$kept" ': A1 ' "$words"
    done
    for words in 'a  header   line' 'CSV … a header line'; do judge feat/plan.md 0 "words <$words>" "A1|part|$TASK|$words|S1|S5$kept"; done
}

@test "OA-05 a receiver that cannot build the work is refused, and an unknown plan key is noted" {
    answers answers.md "$A1"; feature proposed '' 'answers_key: R1'
    plan next.md proposed 'answers_key: R7'; plan old.md executed 'answers_key: R8'
    plan bad.md failed 'answers_key: R6'; plan gone.md superseded 'answers_key: R5'
    for row in "part|$TASK|a header line|S1" 'later|||'; do
        for who in '' R1 S2 S3 S4 S9 R5 R6 R8; do judge feat/plan.md 1 "${row%%|*} to <$who>" "A1|$row|$who" ': A1 '; done
        for who in S5 R7; do judge feat/plan.md 0 "${row%%|*} to <$who>" "A1|$row|$who" "$who" '!no plan yet'; done
        judge feat/plan.md 0 "${row%%|*} to a key no plan carries" "A1|$row|R9" 'R9 (no plan yet)'
    done
    judge feat/plan.md 1 "a part to its own builder" "A1|part|$TASK|a header line|S1|S1" ': A1 '
    for row in "builds|$TASK||S1|S5" 'kept||||S5'; do judge feat/plan.md 1 "a receiver of ${row%%|*}" "A1|$row" ': A1 ' 'the receiver S5'; done
    feature approved '' 'answers_key: R1'
    for who in S2 S3 S9; do judge feat/plan.md 1 "later to $who after approval" "A1|later||||$who" "$who"; done
    for who in S4 R5 R6 R8; do judge feat/plan.md 0 "later to $who after approval" "A1|later||||$who"; done
    verdicts feat/plan.md; child S1 proposed; judge S1.md 1 "S9 is not in the master" 'A1|later||||S9' 'S9'
    judge S1.md 1 "a plan key the master does not name" 'A1|later||||R9' R9 'feat/plan.answers.tsv'
    verdicts feat/plan.md 'A1|later||||R9'; judge S1.md 0 "a plan key the master names" 'A1|later||||R9' 'R9 (no plan yet)'
}

@test "OA-06 an answer handed to this plan refuses later and kept" {
    answers other/giver.answers.md "$A1" "$A2"; kept=$'\nG A2|kept'
    plan other/giver.md approved $'answers_key: R3\nanswers: [G=giver.answers.md]'
    plan r4.md proposed $'answers_key: R4\nanswers: [G=other/giver.answers.md]'
    feature proposed '[G=../other/giver.answers.md]' 'answers_key: R5'; child S1 proposed
    verdicts other/giver.md 'G A1|later||||R4,R5' 'G A2|kept'
    for row in 'later||||R9' 'later||||S5' kept; do
        for name in r4.md feat/plan.md; do judge "$name" 1 "$name: owed and $row" "G A1|$row$kept" ': G A1 ' giver.md; done
    done
    judge feat/plan.md 0 "owed and built by a session" "G A1|builds|$TASK||S1$kept"
    for row in 'later||||R9' kept; do judge S1.md 1 "S1.md: owed and $row" "G A1|$row" ': G A1 ' feat/plan.md; done
    judge feat/plan.md 0 "not owed and later" "G A1|builds|$TASK||S1"$'\nG A2|later||||R9'
    for state in superseded failed; do set_line other/giver.md status: $state; judge r4.md 0 "a $state plan hands over nothing" "G A1|kept$kept"; done
}

@test "OA-07 a broken answer always refuses, and a dispute with a reason shows both sides" {
    answers answers.md "$A1"; said="A1|breaks|$TASK|a header line" absent='Send the export every night to the printer of the shop.'
    for state in proposed: proposed:approve approved: approved:approve approved:close executed:close superseded: failed:close; do
        one p.md "${state%:*}"
        PHASE=${state#*:} judge p.md 1 "$state" "$said" ': A1 ' "$TASK"
    done
    one p.md proposed
    for end in '' '||disputed: the file has one'; do
        judge p.md 1 "no plan line, $end" "A1|breaks||a header line$end" ': A1 ' 'plan line'
        judge p.md 1 "a line the plan lacks, $end" "A1|breaks|$absent|a header line$end" 'do not hold'
        judge p.md 1 "no words, $end" "A1|breaks|$TASK|$end" ': A1 ' 'no words'
        judge p.md 1 "words he never said, $end" "A1|breaks|$TASK|a blue footer$end" 'does not hold'
    done
    judge p.md 1 "no reason" "$said||disputed:" ': A1 ' 'reason'
    judge p.md 0 "a dispute" "$said||disputed: the file has a header" 'CSV with one row per order' "$TASK" 'the file has a header'
}

@test "OA-08 a disputed answer that this plan owes passes approval and needs its met criterion to close" {
    said="A1|breaks|$TASK|a header line||disputed: the file has a header"
    answers answers.md "$A1"; feature approved; verdicts feat/plan.md "A1|builds|$TASK||S1"
    child S1 proposed A1; PHASE=approve judge S1.md 0 "approval" "$said"
    PHASE=close judge S1.md 1 "close with a blank criterion" "$said" ': A1 '
    child S1 approved A1 MET; PHASE=close judge S1.md 0 "close with a met criterion" "$said"
    child S1 approved '' MET; PHASE=close judge S1.md 1 "close without a criterion" "$said" ': A1 '
}

@test "OA-09 missing verdicts refuse until the approval, and are one line after it" {
    answers answers.md "$A1" "$A2" 'A3|Which paper?|white'
    for state in proposed draft Proposed '"proposed"' aproved ''; do one p.md "$state"; judge p.md 1 "status <$state>" 'A3|kept' 'without a verdict: A1, A2'; done
    for state in approved 'approved   # since Monday' executed superseded failed; do
        one p.md "$state"
        PHASE=approve judge p.md 1 "status <$state> at the approval" 'A3|kept' 'without a verdict: A1, A2'
        for phase in '' close; do
            PHASE=$phase judge p.md 0 "status <$state>, phase <$phase>" 'A3|kept'
            [ "$(grep -c 'A1, A2' <<<"$output")" -eq 1 ]
        done
    done
}

@test "OA-10 an owed answer without a verdict refuses in every phase after the approval" {
    answers answers.md "$A1"; feature approved; child S1 approved; verdicts feat/plan.md "A1|builds|$TASK||S1"
    for phase in '' close; do
        PHASE=$phase judge S1.md 1 "an empty row, phase <$phase>" A1 'without a verdict: A1'
        rm "${V:?}/S1.answers.tsv"
        expect 1 "a deleted file, phase <$phase>" 'without a verdict: A1' -- check S1.md ${phase:+--phase $phase}
    done
}

@test "OA-10 the close refuses an uncompared answer of this session, of the plan's own file, or of a plan never compared" {
    now='A3|Which paper?|white|aaaaaaaa'
    answers answers.md "$A1" "$A2"; one p.md approved
    PHASE=close judge p.md 0 "said earlier, in a shared file" 'A1|kept' 'Not compared with this plan yet: A2.'
    PHASE=close judge p.md 1 "no row has a verdict" $'A1\nA2' 'without a verdict: A1, A2'
    rm "${V:?}/p.answers.tsv"; expect 1 "the verdict file is gone" 'without a verdict: A1, A2' -- check p.md --phase close
    answers answers.md "$A1" "$A2" "$now"
    PHASE=close judge p.md 1 "said in this session" 'A1|kept' 'without a verdict: A3.'
    judge p.md 0 "said in this session, before the close" 'A1|kept' 'yet: A2, A3.'
    answers p.answers.md "$A1" "$A2"; one p.md approved; set_line p.md answers: '[p.answers.md]'
    PHASE=close judge p.md 1 "the plan's own file" 'A1|kept' 'without a verdict: A2.'
    judge p.md 0 "the plan's own file, before the close" 'A1|kept' 'yet: A2.'
    answers answers.md "$A1" "$A2" "$now"; feature approved; child S1 approved
    verdicts feat/plan.md 'A1|kept' 'A2|kept'; PHASE=close judge S1.md 1 "a session plan" 'A1|kept' 'without a verdict: A3.'
}

@test "OA-11 a verdict file with a wrong form exits 1 and names the row" {
    answers answers.md "$A1"; one p.md proposed
    judge p.md 0 "cells left out at the end" 'A1|kept'
    judge p.md 1 "an unknown verdict" 'A1|holds' ': A1 ' holds
    judge p.md 1 "seven columns" 'A1|builds|Build the export|screen for the shop owner||this|' '7 columns'
    judge p.md 1 "one id twice" $'A1|kept\nA1|kept' ': A1 '
    judge p.md 1 "an id of no file" $'A1|kept\nA9|kept' ': A9 '
    printf 'A1\tkept\n' > "$V/p.answers.tsv"; expect 1 "no first line" 'first line' -- check p.md
}

@test "OA-11 a dash in a cell reads as an empty cell" {
    answers answers.md "$A1"; feature proposed
    for c in 'A1|-|-|-|-|-~without a verdict: A1.' 'A1|builds|-|-|S1|-~quotes no plan line' "A1|part|$TASK|-|S1|S5~names no words" \
        "A1|builds|$TASK|-|-|-~names no builder" 'A1|later|-|-|-|-~names nobody who builds it'; do
        judge feat/plan.md 1 "<${c%~*}>" "${c%~*}" "${c#*~}"
    done
    for row in "builds|$TASK|-|S1|-" 'kept|-|-|-|-'; do judge feat/plan.md 0 "<$row>" "A1|$row"; done
}

@test "OA-12 a criterion serves the whole ids it cites, and a cited answer must be built" {
    files='[answers.md, RDY=ready.md]' built="A1|builds|$CRIT||this" rest=$'\nA12|kept\nRDY D-30|kept'
    answers answers.md "$A1" 'A12|Which paper?|white'; answers ready.md 'D-30|Who may export?|only the owner'
    one p.md proposed A12; set_line p.md answers: "$files"
    judge p.md 1 "A12 never serves A1" "$built"$'\n'"A12|builds|$CRIT||this"$'\nRDY D-30|kept' ': A1 ' '!: A12 '
    one p.md proposed 'A1, RDY D-30'; set_line p.md answers: "$files"
    judge p.md 0 "one criterion for two" "$built"$'\nA12|kept\n'"RDY D-30|builds|$CRIT||this" '2 built here'
    for state in proposed: approved: approved:close; do
        one p.md "${state%:*}" A1 MET; set_line p.md answers: "$files"
        for row in '' 'A1|kept' 'A1|later||||R9' "A1|builds|$TASK||this"; do PHASE=${state#*:} judge p.md 1 "$state <$row> and cited" "$row$rest" 'A1'; done
        PHASE=${state#*:} judge p.md 0 "$state built and cited" "$built$rest"
    done
}

@test "OA-13 words handed to this plan cannot be handed on, and a builder leaves out only what the master gave away" {
    answers answers.md 'A1|Which format?|one row per order and a header line with the shop name and a footer line with the day total'
    feature approved; child S1 proposed A1; child S5 proposed A1
    verdicts feat/plan.md "A1|part|$TASK|a header line with the shop name|S1|S5"
    for who in R9 S1 S6; do judge S5.md 1 "the handed words to $who" "A1|part|$CRIT|a header line with the shop name|this|$who" ': A1 '; done
    for words in 'header line' 'with the shop name and a footer line' 'one row per order and a header line with the shop name and a footer line'; do
        judge S5.md 1 "overlap <$words>" "A1|part|$CRIT|$words|this|S1" 'hands on words'
    done
    for words in 'one row per order' 'the shop name and a footer line'; do judge S5.md 0 "no overlap <$words>" "A1|part|$CRIT|$words|this|S1"; done
    for words in 'a header line with the shop name' 'a header line'; do judge S1.md 0 "the builder leaves out <$words>" "A1|part|$CRIT|$words|this|S5"; done
    judge S1.md 1 "the builder leaves out more" "A1|part|$CRIT|a header line with the shop name and a footer line|this|S5" 'hands on words'
    for who in R9 'S5, R9'; do judge S1.md 1 "the builder names $who" "A1|part|$CRIT|a header line|this|$who" 'hands on words'; done
    # An answer owed by key: the sessions of the plan share its words, and no other plan gets them.
    feature proposed '' 'answers_key: R5'; one giver.md approved; verdicts giver.md 'A1|later||||R5'
    judge feat/plan.md 0 "own sessions split it" "A1|part|$TASK|a header line|S1|S5"
    for who in R9 'S5, R9'; do judge feat/plan.md 1 "split with $who" "A1|part|$TASK|a header line|S1|$who" 'hands on words'; done
    answers answers.md 'A1|Which list?|a red frame and an ordered list'; feature approved; verdicts feat/plan.md "A1|part|$TASK|red|S1|S5"
    judge S5.md 0 "red is no part of ordered" "A1|part|$CRIT|an ordered list|this|S1"
}

@test "OA-13 a plan owes the part of each giver, and all of an answer that replaced a handed part" {
    a1='A1|Which format?|one row per order and a header line and a footer line'; answers answers.md "$a1"; one one.md approved; one two.md approved
    plan r4.md proposed $'answers_key: R4\nanswers: [answers.md]' "$(criteria "SC-1|$CRIT|A1, A2|")"
    parts() { verdicts one.md "A1|part|$TASK|a header line|this|R4"; verdicts two.md "A1|part|$TASK|a footer line|this|R4"; }
    parts; judge r4.md 0 "words nobody handed over" "A1|part|$CRIT|one row per order|this|R9"
    for words in 'a header line' 'a footer line'; do judge r4.md 1 "handed over: $words" "A1|part|$CRIT|$words|this|R9" 'hands on words'; done
    for giver in one.md two.md; do
        parts; verdicts $giver 'A1|later||||R4'; judge r4.md 1 "$giver hands over all of it" "A1|part|$CRIT|one row per order|this|R9" 'hands on words'
    done
    parts; answers answers.md "$a1" 'A2|Which format now?|a spreadsheet with one colour per day||A1'
    judge r4.md 1 "a part of the new answer" "A2|part|$CRIT|one colour per day|this|R9" 'hands on words'
    judge r4.md 0 "all of the new answer" "A2|builds|$CRIT||this"
}

@test "OA-14 the close needs a met criterion, unless its work is still open" {
    answers answers.md "$A1"
    for c in 'MET||0' 'NOT MET||1' '||1' '|TODO|0' '|DONE|1' 'MET|DONE|0'; do
        IFS='|' read -r verdict work want <<<"$c"
        one p.md approved A1 "$verdict"
        [ -z "$work" ] || printf '## Work items\n\n| id | item | covers | status |\n|---|---|---|---|\n| W1 | button | SC-1 | %s |\n' "$work" >> "$V/p.md"
        judge p.md 0 "criterion <$verdict> before the close" "A1|builds|$CRIT||this"
        PHASE=close judge p.md "$want" "criterion <$verdict>, work <$work>" "A1|builds|$CRIT||this"
        [ "$want" -eq 0 ] || [[ $output == *': A1 '*SC-1* ]] || { echo "$c: $output"; return 1; }
    done
    for c in 'MET||SC-2' 'NOT MET|MET|SC-1'; do       # two criteria cite the answer, and one of them is not met
        IFS='|' read -r one two open <<<"$c"
        plan p.md approved 'answers: [answers.md]' "$(criteria "SC-1|$CRIT|A1|$one" "SC-2|A day without orders gives the header alone|A1|$two")"
        PHASE=close judge p.md 1 "two criteria <$one>, <$two>" "A1|builds|$CRIT||this" "its criterion $open is not MET"
    done
}

@test "OA-14 open work stops the close of a session, and shows his words at the close of a single plan" {
    work=$'## Work items\n\n| id | item | covers | status |\n|---|---|---|---|\n| W1 | button | SC-1 | TODO |\n'
    answers answers.md "$A1"; one p.md approved A1; echo "$work" >> "$V/p.md"
    PHASE=close judge p.md 0 "a single plan" "A1|builds|$CRIT||this" '- You said "CSV with one row per order' 'SC-1 is still open'
    judge p.md 0 "a single plan before the close" "A1|builds|$CRIT||this" '!still open'
    sed 's/$/\r/' "$V/p.md" > "$V/crlf.md"; PHASE=close judge crlf.md 0 "a plan with CRLF" "A1|builds|$CRIT||this" 'SC-1 is still open'
    feature approved; verdicts feat/plan.md "A1|builds|$TASK||S1"; child S1 approved A1; echo "$work" >> "$V/S1.md"
    PHASE=close judge S1.md 1 "a session plan" "A1|builds|$CRIT||this" ': A1 ' 'SC-1 is still open'
    sed -i 's/| SC-1 | TODO/| SC-2 | TODO/' "$V/p.md"
    PHASE=close judge p.md 1 "a criterion that no work item covers is due" "A1|builds|$CRIT||this" 'SC-1 is not MET'
}

@test "OA-15 the close still passes after the gate wrote the quoted row and a work item turned DONE" {
    item='| W1 | Add the export button | SC-1 | TODO |'
    answers answers.md "$A1" "$A2"; one p.md approved A1
    sed -i 's|`x`|`checks/ok.sh`|' "$V/p.md"
    printf '## Work items\n\n| id | item | covers | status |\n|---|---|---|---|\n%s\n' "$item" >> "$V/p.md"
    mkdir "$V/checks"; printf '#!/bin/sh\necho "1 | row"\n' > "$V/checks/ok.sh"; chmod +x "$V/checks/ok.sh"
    printf '# session aaaaaaaa text -\nA1\tbuilds\t%s\t\tthis\nA2\tbreaks\t%s\ta green button\t\tdisputed: it is green\n' \
        "$(grep '^| SC-1' "$V/p.md")" "$item" > "$V/p.answers.tsv"
    expect 0 "before the work" "!$STALE" -- check p.md --judged
    sed -i 's/| TODO |/| DONE |/' "$V/p.md"; run "$VAULT_ROOT/bin/gate.sh" verdict "$V/p.md" --run
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    has p.md '^| SC-1 .*| MET |'
    expect 0 "the close" "!$STALE" -- check p.md --phase close
}

@test "OA-15 a changed state, disposition, deviation or date cell leaves the text as the reviewer read it" {
    answers answers.md "$A1"; one p.md proposed; verdicts p.md 'A1|kept'
    printf '\n| id | step | state | disposition | deviation | date |\n|---|---|---|---|---|---|\n| X1 | print | w1 | w2 | w3 | w4 |\n' >> "$V/p.md"
    expect 0 "the reviewer read it" "!$STALE" -- check p.md --judged
    for cell in w1 w2 w3 w4; do sed -i "s/| $cell |/| new |/" "$V/p.md"; expect 0 "the cell of $cell" "!$STALE" -- check p.md; done
    sed -i 's/| print |/| send |/' "$V/p.md"; expect 0 "another cell of that row" "$STALE" -- check p.md
}

@test "OA-16 two masters with one answers file owe each other nothing, and a key is no session id" {
    answers answers.md "$A1"; feature approved; cp -r "$V/feat" "$V/twin"
    verdicts feat/plan.md 'A1|later||||S1'; verdicts twin/plan.md 'A1|kept'
    child S1 proposed; plan twin.md proposed 'session_of: twin/plan.md#S1'
    expect 1 "S1 of the first master" 'without a verdict: A1' -- check S1.md
    expect 0 "S1 of the second master" -- check twin.md
    for c in S4:1 S12:1 R4:0; do
        plan k.md proposed $'answers: none\nanswers_key: '"${c%:*}"
        expect "${c#*:}" "key ${c%:*}" -- check k.md
    done
}

@test "OA-17 a handed answer reaches its receiver, whose own answers stay in its own file" {
    answers other/giver.answers.md "$A1"; cp "$V/other/giver.answers.md" "$T/before"
    plan other/giver.md approved $'answers_key: R3\nanswers: [giver.answers.md]'
    verdicts other/giver.md 'A1|later||||R4'
    for list in none '[r4.answers.md]'; do
        rm -f "${V:?}"/r4.*; transcript aaaaaaaa-1111 '{"type": "user"}'
        [ "$list" = none ] || answers r4.answers.md 'A1|Who may export?|only the owner'
        plan r4.md proposed $'answers_key: R4\nanswers: '"$list"
        expect 1 "$list lacks the file" 'giver' 'answers.sh new' -- check r4.md
        expect 0 "new with $list" -- new r4.md
        has r4.md '^answers: .*R3=other/giver.answers.md'; has r4.answers.tsv '^R3 A1'
        transcript aaaaaaaa-1111 "$(dialog 'Which paper for the export?' 'thick white paper')"
        expect 0 "record with $list" -- record r4.md
        has r4.answers.md 'thick white paper'; cmp "$V/other/giver.answers.md" "$T/before"
    done
    rm "${V:?}"/r4.*; plan r4.md approved $'answers_key: R4\nanswers: [X=other/giver.answers.md]'
    expect 1 "owed under another prefix" 'without a verdict: X A1' -- check r4.md
}

@test "OA-17 a session hands work to a sibling only after the master's row names the sibling" {
    answers answers.md "$A1" "$A2"; feature approved; child S1 proposed; child S5 approved
    verdicts feat/plan.md 'A2|kept'; judge S1.md 1 "the master does not name S5" 'A1|later||||S5' ': A1 ' S5
    verdicts feat/plan.md 'A1|later||||S5' 'A2|kept'; judge S1.md 0 "the master names S5" 'A1|later||||S5'
    expect 1 "S5 owes it" 'without a verdict: A1' -- check S5.md
}

@test "OA-17 an answer given in one session is stored for the feature and judged in the next session" {
    transcript bbbbbbbb-2222 '{"type": "user"}'
    for list in none '' '[answers.md]'; do
        rm -f "${V:?}"/*.md "${V:?}"/*.tsv "${V:?}"/feat/*; transcript aaaaaaaa-1111 "$(dialog 'Which paper for the export?' 'thick white paper')"
        feature approved "$list"; set_line feat/plan.md answers: "$list"; [ "$list" != '[answers.md]' ] || answers feat/answers.md "$A1"
        verdicts feat/plan.md 'A1|kept'; [ "$list" = '[answers.md]' ] || rm "${V:?}/feat/plan.answers.tsv"
        child S1 proposed; child S5 proposed
        expect 0 "<$list>: S1 records" -- record S1.md
        has feat/answers.md '^> Answer: thick white paper'; has feat/plan.md '^answers: \[answers.md\]'; [ ! -e "$V/S1.answers.md" ]
        CLAUDE_CODE_SESSION_ID=bbbbbbbb-2222 expect 0 "<$list>: S5 starts" -- new S5.md
        id=$(sed -n 's/^## \(A[0-9]*\)$/\1/p' "$V/feat/answers.md" | tail -1)
        expect 1 "<$list>: S5 has to judge it" "without a verdict: $id." -- check S5.md
    done
}

@test "OA-17 new adds each file under its own key, else under the key or the name of the plan that hands it over" {
    for c in 'K=giver.answers.md|answers_key: R3|K' 'giver.answers.md|answers_key: R3|R3' 'giver.answers.md|tags: [plan]|giver' ; do
        IFS='|' read -r list key want <<<"$c"; rm -f "${V:?}"/r4.*
        answers other/giver.answers.md "$A1"; plan other/giver.md approved "answers: [$list]"$'\n'"$key"
        verdicts other/giver.md 'A1|later||||R4'; [ "$want" != K ] || verdicts other/giver.md 'K A1|later||||R4'
        answers r4.answers.md 'A1|Who may export?|only the owner'; plan r4.md proposed $'answers_key: R4\nanswers: [r4.answers.md]'
        expect 0 "$c" -- new r4.md; has r4.md "^answers: \\[r4.answers.md, $want=other/giver.answers.md\\]"
        expect 1 "$c, both judged" "A1, $want A1." -- check r4.md
    done
}

@test "OA-17 new gives files that want the same key different keys" {
    for dir in a b; do
        answers $dir/export.answers.md "$A1"; plan $dir/export.md approved 'answers: [export.answers.md]'; verdicts $dir/export.md 'A1|later||||R4'
    done
    answers r4.answers.md 'A1|Who may export?|only the owner'
    for c in 'r4.answers.md|export|export-2|A1' 'export=r4.answers.md|export-2|export-3|export A1'; do
        IFS='|' read -r list one two own <<<"$c"; rm -f "${V:?}/r4.answers.tsv"; plan r4.md proposed $'answers_key: R4\nanswers: ['"$list]"
        expect 0 "$c" -- new r4.md; has r4.md "^answers: \\[$list, $one=a/export.answers.md, $two=b/export.answers.md\\]"
        expect 1 "$c, every answer" "without a verdict: $own, $one A1, $two A1." -- check r4.md
    done
}

@test "OA-17 a hand-over inside a _features folder reaches its receiver" {
    f=../_features; answers $f/a/answers.md "$A1"; plan $f/a/plan.md approved 'answers: [answers.md]'; verdicts $f/a/plan.md 'A1|later||||R4'
    plan $f/b/plan.md proposed $'answers_key: R4\nanswers: none'
    expect 1 "the file is missing" 'a/answers.md' 'answers.sh new' -- check $f/b/plan.md
    expect 0 "new" -- new $f/b/plan.md; has $f/b/plan.md '^answers: \[a=../a/answers.md\]'
    expect 1 "after new" 'without a verdict: a A1.' -- check $f/b/plan.md
}

@test "OA-18 each state of the answers key is read as the contract says" {
    for name in p.md feat/plan.md; do
        [ "$name" = p.md ] && file=p.answers.md || file=feat/answers.md
        for key in 'answers: none' ''; do
            rm -f "${V:?}/${file:?}" "${V:?}/${name%.md}.answers.tsv"
            plan "$name" approved "$key"; expect 0 "$name <$key> approved" '!no answers on file' -- check "$name"
            plan "$name" proposed "$key"; expect 0 "$name <$key>" 'no answers on file' -- check "$name"
            answers "$file" "$A1"
            expect 1 "$name <$key> beside a filled file" 'answers.sh new' -- check "$name"
            expect 0 "$name <$key>: new" -- new "$name"; has "$name" "^answers: \[${file##*/}\]"
            expect 1 "$name <$key> after new" 'without a verdict: A1' -- check "$name"
        done
    done
    for key in 'answers:' 'answers: []' 'answers:    # `bin/answers.sh new` fills it: [<path>, <KEY>=<path>], or none'; do
        plan empty.md proposed "$key"; expect 1 "an empty key <$key>" 'answers.sh new' -- check empty.md
    done
    cp "$VAULT_ROOT/templates/plan.md" "$V/fresh.md"
    expect 1 "the template as it is" 'answers.sh new' -- check fresh.md
    expect 0 "new on the template" 'no answers on file' -- new fresh.md
    expect 0 "the template after new" 'no answers on file' -- check fresh.md
}

@test "OA-18 a session plan reads the answers of its master, whatever its own key says" {
    answers feat/files/a.md "$A1"; feature approved '[files/a.md]'; verdicts feat/plan.md
    for key in '' $'\nanswers: none'; do
        plan S1.md proposed "session_of: feat/plan.md#S1$key"; rm -f "${V:?}/S1.answers.tsv"
        expect 1 "key <$key>" 'without a verdict: A1' -- check S1.md
        judge S1.md 0 "key <$key> and a verdict" 'A1|kept' '1 checked'
    done
    plan S1.md proposed $'session_of: feat/plan.md#S1\nanswers:    # filled by new'
    expect 1 "an empty key" 'answers.sh new' -- check S1.md
    expect 0 "new writes the inherited list" -- new S1.md; has S1.md '^answers: \[feat/files/a.md\]'
    answers own.md 'A1|Which paper?|white'; plan S1.md proposed $'session_of: feat/plan.md#S1\nanswers: [OWN=own.md]'; rm "${V:?}/S1.answers.tsv"
    expect 1 "its own list beside that of the master" 'without a verdict: A1, OWN A1.' -- check S1.md
}

@test "OA-18 a session plan is refused until its master names its answers, which the session's new does" {
    answers feat/answers.md "$A1"
    for list in '' none; do
        rm -f "${V:?}/S1.answers.tsv" "${V:?}/feat/plan.answers.tsv"; feature approved; set_line feat/plan.md answers: "$list"; child S1 proposed
        expect 1 "master <$list>" 'feat/plan.md' 'answers.sh new' -- check S1.md
        expect 0 "master <$list>: new" -- new S1.md; has feat/plan.md '^answers: \[answers.md\]'
        expect 1 "master <$list> after new" 'without a verdict: A1.' -- check S1.md
    done
    rm "${V:?}/feat/answers.md"; set_line feat/plan.md answers: ''; child S1 proposed
    expect 1 "an empty master and no answers" 'feat/plan.md is empty' -- check S1.md
    expect 0 "an empty master: new" -- new S1.md; has feat/plan.md '^answers: none'
}

@test "OA-18 new gives the plan's own answers file a key when the plan lists another file" {
    answers one.md "$A1"; answers p.answers.md 'A1|Which paper?|white'
    for c in 'tags: [plan]|p' 'answers_key: R4|R4'; do
        key=${c#*|}; plan p.md proposed "${c%|*}"$'\nanswers: [one.md]'; rm -f "${V:?}/p.answers.tsv"
        expect 1 "$c" 'p.answers.md' 'answers.sh new' -- check p.md
        expect 0 "$c: new" -- new p.md; has p.md "^answers: \\[one.md, $key=p.answers.md\\]"
        expect 1 "$c, both judged" "without a verdict: A1, $key A1." -- check p.md
    done
}

# one_line <answers key>...: check and new exit 2 on each key and leave the plan as it was.
one_line() {
    answers a.md "$A1"; answers b.md "$A2"
    for key in "$@"; do
        plan p.md proposed "$key"; cp "$V/p.md" "$T/before"
        for cmd in check new; do expect 2 "$cmd <$key>" 'p.md' 'one line' -- $cmd p.md; cmp "$V/p.md" "$T/before"; done
    done
}

@test "OA-18 a list with one file on each line exits 2, and the plan stays as it was" {
    one_line $'answers:\n  - a.md' $'answers:   # the files\n- a.md\n- b.md'
}

@test "OA-18 a bracketed list over several lines exits 2, and the plan stays as it was" {
    one_line $'answers: [a.md,\n  b.md]' $'answers: [\n  a.md]' $'answers:\n  [a.md, b.md]'
}

@test "OA-18 a list that goes on without an indent, after a comment or after a blank line exits 2" {
    one_line $'answers: [a.md,\nb.md]' $'answers: [a.md,\n  # the second file\n  b.md]' $'answers: [a.md,\n\n  b.md]' $'answers:\n\n  - a.md'
}

@test "OA-19 an answers file that cannot be read exits 2 and is never taken for no answers" {
    said='- said: 2026-12-20T10:00:00.000Z, session zzzzzzzz' table='| id | answer |\n|---|---|\n'
    plan p.md proposed 'answers: [a.md]'
    expect 2 "no file" 'a.md' '!no answers' -- check p.md
    printf -- '---\ntype: answers\n---\n\nHe agreed to everything.\n' > "$V/a.md"
    expect 2 "no id" 'a.md' '!no answers' -- check p.md
    # Each shape stands below one good entry, so skipping it would look like a complete file.
    for shape in "a row without an id~$table| | green |" "a first cell that is no id~$table| note | green |" 'a row without a header~| A2 | green |' \
        'an entry without said~## A2\n\n> Question: q\n> Answer: green' "an entry without an answer~## A2\n$said\n\n> Question: q" \
        "a loose line in an entry~## A2\n$said\n\n> Question: q\n> Answer: green\nand on the left" \
        "a row with a loose pipe~$table| A2 | green | or red |" "a said line under a longer heading~## A2 (colour)\n$said\n\n> Question: q\n> Answer: green" \
        "a quoted line above the question~## A2\n$said\n\n> and on the left\n> Question: q\n> Answer: green" \
        'a heading that is only an id~## A2\n\ngreen, on the left' "a second entry with one id~## A1\n$said\n\n> Question: q\n> Answer: green"; do
        answers a.md "$A1"; printf '\n%b\n' "${shape#*~}" >> "$V/a.md"
        judge p.md 2 "${shape%%~*}" 'A1|kept' 'a.md:' '!checked'
    done
    for rows in '| A2 | green | |' '| | |\n| A2 | green |'; do
        answers a.md "$A1"; printf "\n$table$rows\n" >> "$V/a.md"; judge p.md 0 "<$rows>" $'A1|kept\nA2|kept' '2 checked'
    done
    answers a.md "$A1" 'A2|q|two||A7'; expect 2 "replaces an id of no file" 'a.md' 'A7' -- check p.md
    answers a.md 'A1|q|one||A2' 'A2|q|two||A1'
    expect 2 "answers that replace each other" 'A1' 'A2' -- check p.md
}

@test "OA-19 a session plan whose master cannot be read exits 2 in every phase" {
    answers answers.md "$A1"; feature approved; child S1 approved
    plan lost.md approved 'session_of: gone/plan.md#S1'
    for phase in approve close; do
        expect 2 "no verdict file, $phase" 'feat/plan.md' '!no answers' -- check S1.md --phase "$phase"
        expect 2 "no master, $phase" 'gone/plan.md' '!no answers' -- check lost.md --phase "$phase"
    done
}

@test "OA-19 new in a session creates the missing verdict file of its master" {
    answers answers.md "$A1"; feature approved; child S1 proposed
    expect 0 "new" '1 to judge' -- new S1.md
    for file in feat/plan.answers.tsv S1.answers.tsv; do [ "$(sed 1d "$V/$file")" = $'A1\t\t\t\t\t' ] || { cat "$V/$file"; return 1; }; done
    expect 1 "after new" 'without a verdict: A1.' -- check S1.md
}

@test "OA-20 table ids get the key of their file, and a repeated id holds the words of both rows" {
    rest=$'\nRDY F1-20|kept\nRDY D-12|kept\nRDY D-13|kept\nRDY D-14|kept'
    printf '| id | finding | answer |\n|---|---|---|\n| R2-D-01 | colour | a green button |\n| RDY F1-20 | paper | white |\n| D-12 | size | big |\n| D-13, D-14 | font | plain |\n
Follow-up:\n\n| id | question | reply |\n|---|---|---|\n| R2-D-01 | where | on the left side |\n' > "$V/ready.md"
    plan p.md proposed 'answers: [RDY=ready.md]'
    expect 1 "ids" 'without a verdict: RDY D-12, RDY D-13, RDY D-14, RDY F1-20, RDY R2-D-01.' -- check p.md
    for c in 'a green button:0' 'on the left side:0' 'white:1'; do
        judge p.md "${c#*:}" "words <$c>" "RDY R2-D-01|breaks|$TASK|${c%:*}||disputed: it does$rest" 'R2-D-01'
    done
    answers one.md "$A1"; answers two.md 'A1|Which paper?|white'
    plan p.md proposed 'answers: [one.md, two.md]'; expect 2 "one id in two files" 'A1' -- check p.md
    plan p.md proposed 'answers: [K=one.md, K=two.md]'; expect 2 "one id in two files under one key" 'K A1' one.md two.md -- check p.md
    plan p.md proposed 'answers: [ONE=one.md, TWO=two.md]'; expect 1 "two keys" 'without a verdict: ONE A1, TWO A1.' -- check p.md
    answers two.md "$A2"; plan p.md proposed 'answers: [K=one.md, K=two.md]'; expect 1 "one key and two ids" 'without a verdict: K A1, K A2.' -- check p.md
}

@test "OA-21 only the last answer of a chain counts, and a debt follows it" {
    new='A2|Which format now?|a spreadsheet||A1'
    answers answers.md "$A1" "$new" 'A3|Which format at last?|plain text||A2'; one p.md proposed
    judge p.md 1 "a chain" '' 'without a verdict: A3.'
    judge p.md 0 "the last one judged" 'A3|kept'
    answers answers.md "$A1" "$new"
    one p.md proposed; judge p.md 1 "replaced while proposed" 'A1|kept' 'without a verdict: A2.'
    one p.md approved; judge p.md 0 "replaced and never built here" 'A1|kept' 'A2'
    one p.md approved A1; judge p.md 1 "replaced after it was built here" "A1|builds|$CRIT||this" 'without a verdict: A2.'
    feature approved; child S1 approved; verdicts feat/plan.md "A1|builds|$TASK||S1"
    expect 1 "the debt follows" 'without a verdict: A2.' -- check S1.md
    verdicts feat/plan.md "A1|builds|$TASK||S1" 'A2|kept'; expect 0 "the old row assigns nothing" -- check S1.md
}

@test "OA-21 a replacement never hits the same id of another file" {
    answers one.md "$A1" 'A2|Which format now?|a spreadsheet||A1'; answers two.md 'A1|Which paper?|white'
    for list in '[K=one.md, two.md]' '[two.md, K=one.md]'; do
        plan p.md proposed "answers: $list"
        judge p.md 1 "$list" 'K A2|kept' 'without a verdict: A1.'
        judge p.md 0 "$list judged" $'K A2|kept\nA1|kept'
    done
    answers one.md "$A1" 'A2|Which paper now?|grey||two.md#A1'
    plan p.md proposed 'answers: [K=one.md, two.md]'; judge p.md 1 "an id of a listed file" 'K A2|kept' 'without a verdict: K A1.'
    plan p.md proposed 'answers: [one.md]'; judge p.md 1 "an id of a file the plan does not list" 'A2|kept' 'without a verdict: A1.'
}

@test "OA-21 a row counts for nothing once a later answer of the chain has a verdict, however far down" {
    answers answers.md "$A1" 'A2|Which format now?|a spreadsheet||A1' 'A3|Which format at last?|plain text||A2'
    feature approved; child S1 approved; child S5 approved
    for last in '' $'\nA3'; do
        verdicts feat/plan.md "A1|builds|$TASK||S1" "A2|builds|$TASK||S5$last"
        judge S1.md 0 "the first row, <$last>" 'A3|kept'
        judge S5.md 1 "the second row, <$last>" 'A3|kept' ': A3 ' feat/plan.md
    done
    verdicts feat/plan.md "A1|builds|$TASK||S1" "A2|builds|$TASK||S5" 'A3|kept'
    judge S5.md 0 "the third row" 'A3|kept'
    verdicts feat/plan.md "A1|builds|$TASK||S1" 'A3|kept'; judge S1.md 0 "the third row, and none for the second" 'A3|kept'
}

@test "OA-21 every reader of a changed answer is refused until it reads the file with the change" {
    answers other/giver.answers.md "$A1"; plan other/giver.md approved 'answers: [giver.answers.md]'
    verdicts other/giver.md 'A1|later||||R4,R5'
    plan r4.md approved $'answers_key: R4\nanswers: [G=other/giver.answers.md, r4.answers.md]'
    plan r5.md approved $'answers_key: R5\nanswers: [G=other/giver.answers.md]'
    answers r4.answers.md 'A1|Which font?|plain'
    expect 1 "a file that changes nothing it reads" 'without a verdict: G A1.' '!r4.answers' -- check r5.md
    answers r4.answers.md 'A9|Which format now?|a spreadsheet||other/giver.answers.md#A1'
    for name in r5.md other/giver.md; do
        expect 1 "$name" 'r4.answers.md' "answers.sh new" -- check "$name"
        expect 0 "$name: new" -- new "$name"; has "$name" '^answers: .*r4=[./]*r4.answers.md'
        has "${name%.md}.answers.tsv" '^r4 A9'
    done
    expect 1 "the change is owed" 'without a verdict: r4 A9.' -- check r5.md
}

@test "OA-21 two answers that both replace an owed one are both owed" {
    answers answers.md "$A1" 'A2|Which format now?|a spreadsheet||A1' 'A3|Which format at last?|plain text||A1'
    feature approved; child S1 approved; verdicts feat/plan.md "A1|builds|$TASK||S1"
    expect 1 "without rows" 'without a verdict: A2, A3.' -- check S1.md
    judge S1.md 1 "with rows that build nothing" $'A2|kept\nA3|kept' ': A2 is handed' ': A3 is handed'
    # A verdict for one of them in the file that hands the old one over settles nothing for the other.
    mkdir "$V/feat/briefs"; echo '# S1' > "$V/feat/briefs/S1-x.md"; verdicts feat/plan.md "A1|builds|$TASK||S1" 'A2|kept'
    judge S1.md 1 "one is settled" $'A2|kept\nA3|kept' ': A3 is handed' '!: A2 '
    expect 0 "brief" -- brief feat/plan.md; has feat/briefs/S1-x.md '^> Answer: plain text'
    [ "$(grep -c '^### ' "$V/feat/briefs/S1-x.md")" -eq 1 ] || { cat "$V/feat/briefs/S1-x.md"; return 1; }
    one giver.md approved; verdicts giver.md 'A1|later||||R4' 'A2|kept'; plan r4.md approved $'answers_key: R4\nanswers: [answers.md]'
    judge r4.md 1 "one is settled, owed by key" $'A2|kept\nA3|kept' ': A3 is handed' '!: A2 '
}

@test "OA-21 a change is found by the type of its file, in a table cell and through a chain, and a broken file blocks nothing" {
    answers one.md "$A1"; plan p.md proposed 'answers: [one.md]'; plan q.md proposed 'answers: [one.md, two=two.md]'
    printf '## A2\n- replaces: one.md#A1\n\n> Answer: it has no time\n' > "$V/broken.answers.md"
    printf '\377 replaces one.md#A1\n' > "$V/bytes.answers.md"
    judge p.md 0 "broken neighbours" 'A1|kept'; rm "${V:?}/p.answers.tsv"
    answers two.md 'A1|Which format now?|a spreadsheet||one.md#A1'
    printf '| id | answer | replaces |\n|---|---|---|\n| A1 | plain text | two.md#A1 |\n' > "$V/three.answers.md"
    expect 1 "a file known by its type" 'two.md' 'answers.sh new' -- check p.md
    expect 1 "a table cell" 'three.answers.md' 'answers.sh new' -- check q.md
    expect 0 "one new for the chain" -- new p.md; has p.md '^answers: \[one.md, two=two.md, three=three.answers.md\]'
    expect 1 "the end of the chain" 'without a verdict: three A1.' -- check p.md
}

@test "OA-22 a blank row in the master's file hides no answer" {
    answers answers.md "$A1" "$A2"; feature approved; child S1 proposed
    verdicts feat/plan.md A1 'A2|kept'; judge S1.md 1 "a blank row" '' 'without a verdict: A1.'
}

@test "OA-22 a session plan needs a row for owed and recent answers only" {
    answers answers.md "$A1" "$A2" 'A3|Which paper?|white'; feature approved; child S1 proposed A2
    verdicts feat/plan.md 'A1|kept' "A2|builds|$TASK||S1"
    judge S1.md 1 "no row" '' 'without a verdict: A2, A3.'
    judge S1.md 1 "the recent one" "A2|builds|$CRIT||this" 'without a verdict: A3.'
    judge S1.md 0 "both" "A2|builds|$CRIT||this"$'\nA3|kept' '2 checked'
    judge S1.md 1 "a break of the third" "A2|builds|$CRIT||this"$'\nA3|kept\n'"A1|breaks|$TASK|a header line" ': A1 '
}

@test "OA-23 an edit after the review shows on every run until the reviewer reads the new text" {
    answers answers.md "$A1"; feature proposed; verdicts feat/plan.md "A1|builds|$TASK||S1"
    mkdir -p "$V/feat/briefs"; printf '# b\n\n## Contract\n\nOne file.\n' > "$V/feat/briefs/S1-export.md"
    expect 0 "the reviewer read it" "!$STALE" -- check feat/plan.md --judged
    sed -i -e 's/| todo |/| doing |/' -e 's/^status: .*/status: approved/' "$V/feat/plan.md"
    expect 0 "live cells and frontmatter" "!$STALE" -- check feat/plan.md
    expect 0 "brief" -- brief feat/plan.md; has feat/briefs/S1-export.md 'a header line'
    expect 0 "after brief" "!$STALE" -- check feat/plan.md
    printf '\nThe file is sent by mail as well.\n' >> "$V/feat/plan.md"; cp "$V/feat/plan.answers.tsv" "$T/before"
    expect 0 "a real edit" "$STALE" -- check feat/plan.md; first=$output
    expect 0 "the second run" "$STALE" -- check feat/plan.md
    [ "$output" = "$first" ]; cmp "$V/feat/plan.answers.tsv" "$T/before"
    sed -i 's/\tS1/\tS5/' "$V/feat/plan.answers.tsv"; expect 0 "a corrected row" "$STALE" -- check feat/plan.md
    expect 0 "new" -- new feat/plan.md; expect 0 "after new" "$STALE" -- check feat/plan.md
    expect 0 "the reviewer again" "!$STALE" -- check feat/plan.md --judged
    expect 0 "after the reviewer" "!$STALE" -- check feat/plan.md
    sed -i 's/One file/Three files/' "$V/feat/briefs/S1-export.md"; expect 0 "an edited brief" "$STALE" -- check feat/plan.md
    sed -i "s/$TASK/a line the plan lacks/" "$V/feat/plan.answers.tsv"
    expect 1 "a reading that finds a defect" 'do not hold' -- check feat/plan.md --judged
    sed -i "s/a line the plan lacks/$TASK/" "$V/feat/plan.answers.tsv"
    expect 0 "the row corrected, the text as read" "!$STALE" -- check feat/plan.md
}

@test "OA-23 the order of rows and files does not change the output" {
    rows=("O A1|part|$TASK|a header line|S1|S5" "O A2|later||||R9" "T A1|part|$TASK|white|S1|S5" "T A2|later||||S5")
    answers one.md "$A1" "$A2"; answers two.md 'A1|Which paper?|white and thick' 'A2|Which size?|big'
    feature proposed '[O=../one.md, T=../two.md]'; verdicts feat/plan.md "${rows[@]}"
    expect 0 "one order" -- check feat/plan.md; first=$output
    feature proposed '[T=../two.md, O=../one.md]'; expect 0 "files turned round" -- check feat/plan.md
    [ "$output" = "$first" ] || { printf 'files:\n%s\n---\n%s\n' "$first" "$output"; return 1; }
    verdicts feat/plan.md "${rows[3]}" "${rows[2]}" "${rows[1]}" "${rows[0]}"
    expect 0 "rows turned round" -- check feat/plan.md
    [ "$output" = "$first" ] || { printf 'rows:\n%s\n---\n%s\n' "$first" "$output"; return 1; }
}

@test "OA-24 the approval lines show every exception once, on stdout" {
    answers answers.md "$A1" "$A2" 'A3|Which paper?|white and thick' 'A4|Which size?|big' 'A5|Which font?|plain' 'A6|Which printer?|the old one' \
        'A7|Which language?|Polish|aaaaaaaa' 'A8|Which currency?|euro|aaaaaaaa' 'A9|Which paper now?|grey and thin|aaaaaaaa|A3' \
        'A10|Which day?|Monday' 'A11|Which day now?|Friday||A10' 'A12|Which door?|the red one' 'A13|Which door now?|the blue one||A12'
    printf '\n| id | question | answer | replaces |\n|---|---|---|---|\n| T1 | Which hour now? | at noon | T2 |\n| T2 | Which hour? | at night | |\n' >> "$V/answers.md"
    feature proposed
    verdicts feat/plan.md "A1|part|$TASK|a header line|S1|S5" "A2|breaks|$TASK|a green button||disputed: it is green" 'A4|later||||S5' 'A5|later||||S5' \
        'A6|later||||R9' 'A7|kept' 'A8|later||||S5' "A9|builds|$TASK||S1" 'A11|kept' 'A12|kept' 'A13|kept' 'T1|kept'
    ans check feat/plan.md --judged > "$T/out" 2> "$T/err" || { cat "$T/err"; return 1; }
    [ ! -s "$T/err" ] || { cat "$T/err"; return 1; }
    for c in '1|11 checked, 1 built here, 1 partly, 4 later, 4 not affected, 1 disputed' '1|^- S5 .*2' '1|^- R9 .*1' '9|^- ' '0|Monday' '0|plain' \
        '1|^- .*CSV with one row per order.*Which format for the export file.*"a header line".*S5' \
        "1|^- .*a green button on the left side.*Which colour.*$TASK.*it is green" \
        '1|^- .*Polish.*Which language.*Nothing in this plan touches it' '1|^- .*euro.*Which currency.*S5 builds it' \
        '1|^- .*A3.*A9.*white and thick.*grey and thin' '1|^- .*A12.*A13.*the red one.*the blue one' '1|^- .*T2.*T1.*at night.*at noon'; do
        [ "$(grep -c -- "${c#*|}" "$T/out")" -eq "${c%%|*}" ] || { echo "not <$c>:"; cat "$T/out"; return 1; }
    done
}

@test "OA-24 a replacement that only a table names is shown, also after the approval" {
    printf '| id | question | answer | replaces |\n|---|---|---|---|\n| T1 | Which hour now? | at noon | T2 |\n| T2 | Which hour? | at night | |\n' > "$V/answers.md"
    for state in proposed approved; do one p.md "$state"; judge p.md 0 "$state" 'T1|kept' 'at night' 'at noon'; done
}

@test "OA-36 new names the file, lists the current answers and prints what nobody recorded" {
    transcript aaaaaaaa-1111 "$(dialog 'Which format?' 'CSV with a header')" "$(said 'the button must be green')"
    plan p.md proposed 'answers:    # filled by new'
    expect 0 "the first run" 'the button must be green' '!CSV with a header' -- new p.md
    has p.md '^answers: \[p.answers.md\]'; has p.answers.tsv '^# session aaaaaaaa text '
    [ "$(sed 1d "$V/p.answers.tsv" | cut -f1)" = A1 ] || { cat "$V/p.answers.tsv"; return 1; }
    verdicts p.md "A1|breaks|$TASK|a header||disputed: it has one"
    expect 0 "the reviewer" -- check p.md --judged; first=$(cat "$V/p.answers.tsv")
    expect 0 "record the message" -- record p.md --said 'must be green'
    expect 0 "the second run" '!the button must be green' -- new p.md
    [ "$(head -2 "$V/p.answers.tsv")" = "$first" ] || { cat "$V/p.answers.tsv"; return 1; }
    [ "$(sed 1,2d "$V/p.answers.tsv" | cut -f1)" = A2 ] || { cat "$V/p.answers.tsv"; return 1; }
    transcript bbbbbbbb-2222 '{"type": "user"}'; CLAUDE_CODE_SESSION_ID=bbbbbbbb-2222 expect 0 "the third run, in another session" -- new p.md
    [ "$(head -2 "$V/p.answers.tsv")" = "${first/session aaaaaaaa/session bbbbbbbb}" ] || { cat "$V/p.answers.tsv"; return 1; }
    transcript aaaaaaaa-1111 '{"type": "user"}'; rm "${V:?}/p.answers.tsv"
    answers p.answers.md "$A1" 'A2|Which colour?|green||A1'
    expect 0 "a replaced answer" -- new p.md
    [ "$(sed 1d "$V/p.answers.tsv" | cut -f1)" = A2 ] || { cat "$V/p.answers.tsv"; return 1; }
}

@test "OA-37 brief copies the exact words of each session and touches nothing else" {
    other() { awk '/^## /{s = /^## Answers/} !s' "$1"; }
    answers answers.md "$A1" "$A2" 'A3|Which paper?|white and thick' 'A4|Which size?|big'
    printf '>   and the total\n>   below ~ it | here\n' > "$T/more"; sed -i "/^> Answer: a green button/r $T/more" "$V/answers.md"
    feature approved; mkdir -p "$V/feat/briefs"
    verdicts feat/plan.md "A1|part|$TASK|a header line|S1|S5" "A2|builds|$TASK||S1" 'A3|later||||S5' 'A4|kept'
    for s in S1 S5 S6; do printf '# %s\n\n## Contract\n\nOne file.\n\n' $s > "$V/feat/briefs/$s-x.md"; done
    for s in S5 S6; do printf '## Answers\n\nold words\n\n## Next command\n\ncd  /x\n' >> "$V/feat/briefs/$s-x.md"; done
    cp -r "$V/feat/briefs" "$T/old"
    expect 0 "the first run" -- brief feat/plan.md
    for c in 'S1|1|1|0' 'S5|1|0|1' 'S6|0|0|0'; do        # how often each brief holds A1, A2 and A3
        IFS='|' read -r s a b d <<<"$c"; file="$V/feat/briefs/$s-x.md"
        [ "$(other "$file")" = "$(other "$T/old/$s-x.md")" ] || { echo "$s changed:"; cat "$file"; return 1; }
        [ "$(grep -cxF '> Answer: CSV with one row per order and a header line' "$file")" -eq "$a" ]
        [ "$(grep -A2 -xF '> Answer: a green button on the left side' "$file" | grep -cxFf "$T/more")" -eq $((b * 2)) ]
        [ "$(grep -cxF '> Answer: white and thick' "$file")" -eq "$d" ]
        [ "$(grep -c '^## Answers' "$file")" -eq "$a" ]
        [ "$(grep -c 'old words\|Which size' "$file")" -eq 0 ]
    done
    cp -r "$V/feat/briefs" "$T/new"
    expect 0 "the second run" -- brief feat/plan.md; diff -r "$V/feat/briefs" "$T/new"
    rm "${V:?}/feat/briefs/S6-x.md"; expect 0 "no brief and no answers" -- brief feat/plan.md
    rm "${V:?}/feat/briefs/S5-x.md"; expect 1 "no brief for S5" S5 -- brief feat/plan.md
    mv "$V/feat/briefs" "$V/feat/gone"; expect 0 "no briefs at all" 'no briefs' -- brief feat/plan.md
}

@test "OA-37 a brief names the part of each session, follows a replaced answer, and has no block twice" {
    is() {      # <session> <the lines of its brief that count, joined by ~>
        [ "$(grep -E '^(- build: |## |### |> Answer: |old)' "$V/feat/briefs/$1-x.md" | paste -sd'~')" = "$2" ] || { cat "$V/feat/briefs/$1-x.md"; return 1; }
    }
    answers answers.md "$A1"; feature approved; mkdir -p "$V/feat/briefs"; verdicts feat/plan.md "A1|part|$TASK|a header line|S1|S5"
    for s in S1 S5 S6; do printf '# %s\n\n## Answers \n\nold words\n\n## Next\n' $s > "$V/feat/briefs/$s-x.md"; done
    expect 1 "old blocks under a heading with a space" S1-x.md S5-x.md S6-x.md 'answers.sh brief' -- check feat/plan.md --briefs
    expect 0 "brief" -- brief feat/plan.md; words='> Answer: CSV with one row per order and a header line'
    is S1 "## Answers~### A1~- build: everything except \"a header line\", which S5 builds~$words~## Next"
    is S5 "## Answers~### A1~- build: \"a header line\"~$words~## Next"; is S6 '## Next'
    expect 0 "new blocks" -- check feat/plan.md --briefs
    answers answers.md "$A1" 'A2|Which format now?|a spreadsheet||A1'; new='## Answers~### A2~- build: all of it~> Answer: a spreadsheet~## Next'
    expect 0 "brief after the change" -- brief feat/plan.md; is S1 "$new"; is S5 "$new"
    verdicts feat/plan.md "A1|part|$TASK|a header line|S1|S5" "A2|builds|$TASK||S1"
    expect 0 "brief after the new verdict" -- brief feat/plan.md; is S1 "$new"; is S5 '## Next'
}
