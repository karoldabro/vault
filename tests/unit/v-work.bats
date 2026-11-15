#!/usr/bin/env bats
# Contract tests for the /v-work step files that a session follows at pickup and close: they must
# name the goal runs, the background start and the push, so a session cannot skip them by reading.

load "../helpers/setup.bash"

setup() {
    export VAULT_ROOT="${VAULT_ROOT:-/code}"
    PICKUP="${VAULT_ROOT}/commands/_shared/feature-pickup.md"
    CLOSE="${VAULT_ROOT}/commands/v-work/steps/05-commit-capture.md"
    HUMAN="${VAULT_ROOT}/commands/_shared/human-plan.md"
    PROPOSE="${VAULT_ROOT}/commands/v-team/steps/03-propose-loop.md"
    PM_CAPTURE="${VAULT_ROOT}/commands/v-pm/steps/05-capture.md"
}

# section <file> <heading prefix>: the lines of one section, up to the next heading of its level.
section() { awk -v h="$2" 'index($0, h) == 1 {f=1; next} f && /^## / {exit} f' "$1"; }

# span <text> <start ERE> <end ERE>: the lines of <text> from the first match of <start> up to, not
# including, the next match of <end> (to the end when <end> never matches).
span() {
    local start end rest
    start=$(grep -m1 -nE -- "$2" <<<"$1" | cut -d: -f1)
    [ -n "$start" ] || return 0
    rest=$(tail -n "+$((start + 1))" <<<"$1")
    end=$(grep -m1 -nE -- "$3" <<<"$rest" | cut -d: -f1)
    if [ -n "$end" ]; then sed -n "${start},$((start + end - 1))p" <<<"$1"; else sed -n "${start},\$p" <<<"$1"; fi
}

# flat <text>: one line with runs of whitespace squeezed, so a phrase wrapped across lines matches.
flat() { tr '\n' ' ' <<<"$1" | tr -s ' '; }

# absent <fixed string> <text>: fails when the string is in the text. A bare `! grep` mid-test never fails.
absent() { if grep -qF -- "$1" <<<"$2"; then echo "unexpected: $1"; return 1; fi; }

# absent_word <word> <text>: fails when the word stands alone in the text, so `enforce` never trips `force`.
absent_word() { if grep -qwF -- "$1" <<<"$2"; then echo "unexpected word: $1"; return 1; fi; }

# before <text> <a> <b>: both strings are in the text and the first <a> comes before the first <b>.
before() {
    local pa="${1%%"$2"*}" pb="${1%%"$3"*}"
    [ "$pa" != "$1" ] || { echo "missing: $2"; return 1; }
    [ "$pb" != "$1" ] || { echo "missing: $3"; return 1; }
    [ "${#pa}" -lt "${#pb}" ] || { echo "out of order: $2 / $3"; return 1; }
}

@test "T28: pickup runs the goal baseline in the background, pushes it, and names the repair on a refusal" {
    S=$(section "${PICKUP}" '## 0.4a Goal baseline')
    [ -n "$S" ]
    grep -qF 'bin/gate.sh goal baseline <plan>' <<<"$S"
    grep -qF 'run_in_background' <<<"$S"
    grep -qF -- '-m "goal baseline"' <<<"$S"
    grep -q 'Exit 1\*\* ends the session' <<<"$S"
    grep -q 'the operator repairs the script named in the `goal script`' <<<"$S"
    grep -q 'not written yet' <<<"$S"
}

@test "T28: pickup orders a /v-team master that has no repo column" {
    grep -q 'A `/v-team` master has no `repo` column' <<<"$(section "${PICKUP}" '## 0.2 ')"
}

@test "T29: the close marks own cases before done, runs the last goal run after it, and routes a failure to reconcile" {
    S=$(section "${CLOSE}" '## 5.1a ')
    [ -n "$S" ]
    grep -qF 'bin/gate.sh goal close <master> <id> <case id>...' <<<"$S"
    grep -q 'Exit 1 stops the close' <<<"$S"
    grep -qF 'bin/gate.sh goal last <master>' <<<"$S"
    grep -qF -- '-m "goal last run" <master>' <<<"$S"
    grep -qF 'run_in_background' <<<"$S"
    grep -q 'never skip it on your own reading' <<<"$S"
    grep -qF '`goal: last run failed` — put `/v-pm reconcile <master>`' <<<"$S"
    grep -qF '`goal: last run not run`' <<<"$S"
    grep -q 'nothing was written; go on' <<<"$S"
    awk '/goal close <master>/{c=NR} /pm-plan.sh set <master> <id> status=done/{d=NR} /goal last <master>/{l=NR} END{exit !(c && d && l && c < d && d < l)}' <<<"$S"
}

@test "MCD-T9: §5.1b republishes the master page through the shared routine after §5.1a and never stops the close" {
    a=$(grep -m1 -n '^## 5.1a ' "${CLOSE}" | cut -d: -f1)
    b=$(grep -m1 -n '^## 5.1b ' "${CLOSE}" | cut -d: -f1)
    c=$(grep -m1 -n '^## 5.2 ' "${CLOSE}" | cut -d: -f1)
    [ -n "$a" ]
    [ -n "$b" ]
    [ -n "$c" ]
    [ "$a" -lt "$b" ]
    [ "$b" -lt "$c" ]
    S=$(section "${CLOSE}" '## 5.1b ')
    [ -n "$S" ]
    F=$(flat "$S")
    grep -qF 'commands/_shared/human-plan.md' <<<"$F"
    grep -qF 'the `## Publish` routine' <<<"$F"
    grep -qF 'A refusal from its gate or a failed publish never stops the close' <<<"$F"
    absent 'render-master.sh' "$S"
    absent 'render-human.sh' "$S"
    absent 'artifact-design' "$S"
    absent_word 'force' "$S"
    absent 'quickstart' "$S"
    absent 'claude.ai/artifact' "$S"
    absent 'skip' "$(tr '[:upper:]' '[:lower:]' <<<"$S")"
}

@test "MCD-T10: the Publish routine renders, reads before it publishes, never forces, pulls and renders again on a refusal, records file: after a failed publish, and its three callers restate none of it" {
    P=$(section "${HUMAN}" '## Publish')
    [ -n "$P" ]
    grep -qF 'runs in the main session, never in a subagent' <<<"$(flat "$P")"
    S1=$(flat "$(span "$P" '^1\. ' '^2\. ')")
    grep -qF 'Run `bin/render-master.sh <plan> --kind`' <<<"$S1"
    grep -qF 'Stop on `none`' <<<"$S1"
    grep -qF 'on `master` when the frontmatter has no `human_plan` key' <<<"$S1"
    grep -qF 'bin/vault-sync.sh pull' <<<"$(span "$P" '^2\. ' '^3\. ')"
    S3=$(flat "$(span "$P" '^3\. ' '^4\. ')")
    grep -qF 'Run `bin/gate.sh human <plan>`' <<<"$S3"
    grep -qF 'the published page is current: stop' <<<"$S3"
    grep -qF 'artifact-design' <<<"$(span "$P" '^4\. ' '^5\. ')"
    S5=$(flat "$(span "$P" '^5\. ' '^6\. ')")
    before "$S5" '`action: read`' 'publish the page file with `url` set to it'
    grep -qF 'Never merge the live version into it by hand' <<<"$S5"
    grep -qF 'never pass `force`' <<<"$S5"
    grep -qF 'Publish once more only when the render differs from the refused file' <<<"$S5"
    S6=$(flat "$(span "$P" '^6\. ' '^7\. ')")
    grep -qF '`human_plan` is empty or `file:<page name>`' <<<"$S6"
    grep -qF '`action: quickstart`' <<<"$S6"
    S7=$(flat "$(span "$P" '^7\. ' '^8\. ')")
    grep -qF 'Run `bin/render-master.sh <plan> --record <value>`' <<<"$S7"
    grep -qF '`*.human.html merge=union` to the plan folder' <<<"$S7"
    grep -qF '`.gitattributes`' <<<"$S7"
    grep -qF '`file:<page name>` after a failed publish' <<<"$S7"
    grep -qF 'On a refused publish, pull and render again' <<<"$S5"
    G=$(span "$(section "${PROPOSE}" '## (g) Finalise')" '^\*\*Human page\.\*\*' '^$')
    C=$(section "${CLOSE}" '## 5.1b ')
    V=$(section "${PM_CAPTURE}" '## 5.3a ')
    for T in "$G" "$C" "$V"; do
        [ -n "$T" ]
        grep -qF 'commands/_shared/human-plan.md' <<<"$T"
        grep -qF 'the `## Publish` routine' <<<"$(flat "$T")"
    done
    for T in "$(section "${PROPOSE}" '## (g) Finalise')" "$C" "$V"; do
        absent 'artifact-design' "$T"
        absent_word 'force' "$T"
        absent 'quickstart' "$T"
        absent 'merge=union' "$T"
    done
}
