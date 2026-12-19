#!/usr/bin/env bats
# Tests for bin/plan-test.sh — the scripts /v-plan-test runs (ADR-036).

load "../helpers/setup.bash"

setup() {
    export VAULT_ROOT="${VAULT_ROOT:-/code}"
    PT="${VAULT_ROOT}/bin/plan-test.sh"
    T="$(mktemp -d)"
    mkdir -p "$T/plans" "$T/reports/run"
    printf '# Plan\nRule A cites ANS T1.\n' > "$T/plans/plan.md"
    printf '# Direction\n' > "$T/dir.md"
    printf '| id | finding | answer |\n|---|---|---|\n| T1 | a | agree |\n| T2 | b | agree |\n| T3 | c | dropped |\n' > "$T/answers.md"
    printf '# Scenarios\n' > "$T/scen.md"
    sed -e 's/<owner first name>/Ana/' \
        -e 's|<direction file>|dir.md|' \
        -e 's/<what the plan builds, as a noun phrase>/the shop/' \
        -e 's/<two sentences: what it does and who operates it>/It sells. Ana runs it./' \
        -e 's/<the tracker, with its URL>/the tracker/' \
        -e 's/<every action[^"]*>/start, cancel./' \
        -e 's/"<owner>", "<each automated controller the plan defines>"/"Ana", "shop"/' \
        -e 's/"<engine or service>", //; s/"<tracker> API", //' \
        "${VAULT_ROOT}/templates/plan-test/plan-test.toml" > "$T/plan-test.toml"
    python3 - "$T/plan-test.toml" <<'EOF'
import sys, pathlib
p = pathlib.Path(sys.argv[1]); s = p.read_text()
s = s.replace("answer_files = [\n", 'answer_files = [\n  { prefix = "ANS", path = "answers.md", no_change_when = ["dropped"] },\n')
s = s.replace("persona_sources = []", 'persona_sources = ["dir.md"]')
p.write_text(s)
EOF
    cat > "$T/reports/run/run.toml" <<'EOF'
topic = "t"
plan_files = ["plans/plan.md"]
end_state = "step 3"
answer_prefix = "RDY"
scenarios_file = "scen.md"
scenarios = ["H-01"]
methods = ["stpa", "red_team"]
[[finders]]
model = "opus"
role = "the owner"
verb = "the shop does"
focus = "waits"
[[finders]]
model = "sonnet"
role = "the cost owner"
verb = "is spent"
focus = "spend"
EOF
}

teardown() { rm -rf "$T"; }

@test "render fills every slot of the round and writes the brief into the run folder" {
    run "$PT" render "$T/reports/run/run.toml"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    [ -f "$T/reports/run/raw/brief.md" ]
    ! grep -rn '{{' "$T/reports/run/raw/prompts"
    [ -f "$T/reports/run/raw/prompts/finder-2.md" ]
    grep -q 'Model: sonnet' "$T/reports/run/raw/prompts/finder-2.md"
    grep -q 'Ana' "$T/reports/run/raw/prompts/stpa.md"
}

@test "render skips the red team unless public inputs reach an agent" {
    run "$PT" render "$T/reports/run/run.toml"
    [ ! -f "$T/reports/run/raw/prompts/red-team.md" ]
    sed -i 's/^public_inputs = false/public_inputs = true/' "$T/plan-test.toml"
    run "$PT" render "$T/reports/run/run.toml"
    [ -f "$T/reports/run/raw/prompts/red-team.md" ]
    [ -f "$T/reports/run/raw/prompts/blue-team.md" ]
}

@test "render with --out leaves the run folder untouched" {
    run "$PT" render "$T/reports/run/run.toml" --out "$T/dry"
    [ "$status" -eq 0 ]
    [ ! -e "$T/reports/run/raw/brief.md" ]
}

@test "render exits 1 and names the slot when a config value is missing" {
    sed -i '/^end_state/d' "$T/reports/run/run.toml"
    run "$PT" render "$T/reports/run/run.toml"
    [ "$status" -eq 1 ]
    [[ "$output" == *"run.end_state"* ]]
}

@test "render renders the game and scenario stages" {
    run "$PT" render "$T/reports/run/run.toml" --stage game --out "$T/g"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    [ -f "$T/g/game-failures.md" ] && [ -f "$T/g/critic-estimator.md" ]
    grep -q 'game-flows.md`, `game-failures.md`' "$T/g/false-positive-game.md"
    grep -q "$T/reports/run/verified-game.md" "$T/g/validation-game.md"
    ! grep -rn '{{' "$T/g"
    run "$PT" render "$T/reports/run/run.toml" --stage scenarios --out "$T/s"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
}

@test "precheck lists an answer no plan file cites and skips a no-change answer" {
    run "$PT" precheck "$T/reports/run/run.toml"
    [ "$status" -eq 1 ]
    [[ "$output" == *"ANS T2"* ]]
    [[ "$output" != *"ANS T1:"* ]]
    [[ "$output" != *"ANS T3"* ]]
}

@test "estimate reproduces jackknife Mh and Chapman on a known table" {
    {
        printf '| cluster | members | finders | sev |\n|---|---|---|---|\n'
        printf '| D-01 | a | {1,2} | x |\n| D-02 | a | {1} | x |\n| D-03 | a | {2} | x |\n| D-04 | a | {1,2} | x |\n'
    } > "$T/m.md"
    run "$PT" estimate "$T/m.md" --finders 2 --json "$T/e.json"
    [ "$status" -eq 0 ]
    python3 -c "import json,sys;e=json.load(open(sys.argv[1]));assert e['S']==4 and e['N1']==5.0 and e['pairs'][0]['k']==2, e" "$T/e.json"
}

@test "count takes counts from the rows, not from a header" {
    printf 'Confirmed: 9\n\n| id | verdict | severity |\n|---|---|---|\n| F1 | confirmed | annoyance |\n| F2 | dropped | annoyance |\n' > "$T/v.md"
    run "$PT" count "$T/v.md"
    [[ "$output" == *"rows: 2"* ]]
    [[ "$output" == *"confirmed 1; dropped 1"* ]]
}

@test "page refuses an item whose severity is outside the scale" {
    mkdir -p "$T/reports/run/page"
    printf '{"head":{"title":"t","lead":"l","how":"- h"},"items":[{"id":"D-01","status":"confirmed","sev":"Ana asked twice"}]}' > "$T/reports/run/page/data.json"
    run "$PT" page "$T/reports/run/run.toml"
    [ "$status" -eq 1 ]
    sed -i 's/Ana asked twice/annoyance/' "$T/reports/run/page/data.json"
    run "$PT" page "$T/reports/run/run.toml"
    [ "$status" -eq 0 ]
    ! grep -q '__DATA__' "$T/reports/run/page/index.html"
}
