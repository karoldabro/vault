#!/usr/bin/env bats
# Contracts for the generative test-design fan-out (split-test-planning-step):
# the design/ generator group, the system-domain-expert critic, and the PROPOSE (f2) wiring.
# File contracts only — agent-loop behavior is validated by manual dry-runs.

load "../helpers/setup.bash"

setup() {
    export VAULT_ROOT="${VAULT_ROOT:-/code}"
    TESTING_DIR="${VAULT_ROOT}/personas/_shared/testing"
    DESIGN_DIR="${TESTING_DIR}/design"
    GENERATORS="fault-relation-prospector business-logic-cartographer boundary-property-explorer api-contract-mapper abuse-case-designer performance-budget-designer"
}

@test "design generator group dir exists with a README index" {
    [ -d "${DESIGN_DIR}" ]
    [ -f "${DESIGN_DIR}/README.md" ]
    grep -qE '^group: testing-design$' "${DESIGN_DIR}/README.md"
}

@test "all six generators exist with valid generator frontmatter" {
    for g in ${GENERATORS}; do
        local f="${DESIGN_DIR}/${g}.md"
        [ -f "${f}" ] || { echo "missing generator: ${f}"; return 1; }
        grep -qE '^type: persona$'                       "${f}"
        grep -qE "^id: ${g}$"                            "${f}"
        grep -qE '^group: testing-design$'               "${f}"
        grep -qE '^base_agent: '                         "${f}"
        grep -q  'tags: \[persona, shared, testing, generator\]' "${f}"
    done
}

@test "generators bind NO analyzer and ground in the design plan (not code)" {
    for g in ${GENERATORS}; do
        local f="${DESIGN_DIR}/${g}.md"
        # The whole point of the decorrelation: generators must not carry a critic's Bound analyzer.
        ! grep -q '## Bound analyzer' "${f}" || { echo "${g}: must not bind an analyzer"; return 1; }
        grep -qi 'design plan'        "${f}" || { echo "${g}: no design-plan grounding"; return 1; }
        grep -q  '## Output'          "${f}" || { echo "${g}: no Output section"; return 1; }
    done
}

@test "each generator declares BOTH vertical (->critic) and horizontal (->generator) decorrelation" {
    for g in ${GENERATORS}; do
        local f="${DESIGN_DIR}/${g}.md"
        grep -q  '## Decorrelation'        "${f}" || { echo "${g}: no Decorrelation section"; return 1; }
        # vertical: names a testing critic it defers to
        grep -qE 'NOT → (edge-case-hunter|assertion-auditor|flakiness-sentinel|test-double-critic|test-behaviorist|test-harness-critic|system-domain-expert)' "${f}" \
            || { echo "${g}: no vertical NOT->critic"; return 1; }
        # horizontal: names another generator
        grep -qE "NOT → ($(echo ${GENERATORS} | tr ' ' '|'))" "${f}" \
            || { echo "${g}: no horizontal NOT->generator"; return 1; }
    done
}

@test "system-domain-expert critic exists with a real two-stage bound analyzer" {
    local f="${TESTING_DIR}/system-domain-expert.md"
    [ -f "${f}" ]
    grep -qE '^id: system-domain-expert$'             "${f}"
    grep -q  'tags: \[persona, shared, testing\]'     "${f}"
    grep -q  '## Bound analyzer'                      "${f}"
    grep -q  '## Mandate'                             "${f}"
    grep -q  '## Severity rubric'                     "${f}"
    grep -q  '## Checklist'                           "${f}"
    grep -q  '## Output'                              "${f}"
    # absence is confirmed by coverage, not a bare keyword grep (skeptic-r2-2)
    grep -qi 'coverage'                               "${f}"
    grep -qi 'indications'                            "${f}"
}

@test "(f2) sub-phase is wired into PROPOSE: generation-only, sole backlog writer, dedup, hint sink" {
    local f="${VAULT_ROOT}/commands/v-team/steps/03-propose-loop.md"
    grep -q  '(f2)'                            "${f}"
    grep -qi 'sole authoritative writer'       "${f}"
    grep -qi 'no confirmation'                 "${f}"
    grep -qi 'dedup'                           "${f}"
    grep -qi 'Advisory test hints'             "${f}"
    grep -q  '`PROPOSED_TESTS` are \*\*not\*\* authoritative' "${f}"
    grep -qi 'fail open'                       "${f}"
    # the generators see the tests that exist, and a row may end without a new test
    grep -q  'path of the list of existing tests' "${f}"
    grep -q  'covered by <file> :: <test>'     "${f}"
}

@test "EXECUTE loop confirms the dossier post-impl and seats the system-domain-expert" {
    local f="${VAULT_ROOT}/commands/v-team/steps/04-execute-loop.md"
    grep -qi 'system-domain-expert'            "${f}"
    grep -qi 'generate→confirm\|generate→confirm loop\|post-impl half' "${f}"
}

@test "design README routes metamorphic/property artifacts to assertion-auditor, and an existing test may cover a row" {
    local f="${DESIGN_DIR}/README.md"
    grep -qi 'metamorphic'      "${f}"
    grep -qi 'assertion-auditor' "${f}"
    grep -qi 'traceability'     "${f}"
    grep -q  'covered by <file> :: <test>' "${f}"
}

@test "resolution doc (2.1a) seats domain-expert regardless of glob and never selects generators" {
    local f="${VAULT_ROOT}/personas/_resolution.md"
    grep -q  '2.1a'                              "${f}"
    grep -qi 'never selected\|never.*panel'      "${f}"
    grep -qi 'regardless of the test-file glob'  "${f}"
    grep -qi 'system-domain-expert'              "${f}"
}

@test "plan template has the test design dossier, source column, and traceability rule" {
    local f="${VAULT_ROOT}/templates/plan.md"
    grep -qi 'Test design dossier'  "${f}"
    grep -q  'maps to at least one' "${f}"
    grep -q  '| id | source |'      "${f}"
    grep -q  'covered by <file> :: <test>' "${f}"
}

@test "advisory test hints land in the record sidecar, not in the plan" {
    # They are panel input, not contract content. Keeping them in the plan is how a contract
    # document starts carrying a second job.
    grep -qi 'Advisory test hints' "${VAULT_ROOT}/templates/trail.md"
    ! grep -qi 'Advisory test hints' "${VAULT_ROOT}/templates/plan.md"
}

@test "v-team dispatcher documents the (f2) fan-out + cost envelope" {
    local f="${VAULT_ROOT}/commands/v-team.md"
    grep -qi 'team_max_test_designers' "${f}"
    grep -q  '(f2)'                     "${f}"
}

@test "VAULT template documents team_max_test_designers" {
    grep -q 'team_max_test_designers:' "${VAULT_ROOT}/templates/VAULT.md"
}

@test "v-work 03-propose gains decision-table + name-the-fault vocabulary, and the rule for new tests" {
    local f="${VAULT_ROOT}/commands/v-work/steps/03-propose.md"
    grep -qi 'decision table' "${f}"
    grep -qi 'name.*fault\|fault that would break' "${f}"
    grep -q  'Before a test is added' "${f}"
}

@test "the rules for adding and removing a test stand where /v-work reads them, and an independent pruner removes" {
    local loop="${VAULT_ROOT}/commands/_shared/testing-loop.md" s2
    # /v-work reads only sections 1 and 2 of this file
    s2="$(awk '/^## 2\. /{on=1; next} /^## /{on=0} on' "${loop}")"
    grep -q  '^### Before a test is added'       <<<"${s2}"
    grep -q  '^### Before a test is removed'     <<<"${s2}"
    s2="$(tr -s ' \n' ' ' <<<"${s2}")"
    grep -q  'neither planned nor wrote a test'  <<<"${s2}"
    grep -q  'Each must fail at an assertion on this behaviour' <<<"${s2}"
    grep -q  'Before a test is removed'          "${VAULT_ROOT}/commands/v-work/steps/04-execute.md"
    # one reviewer names the pairs, and the report names what covers the behaviour now
    grep -q  'redundant-test'                    "${TESTING_DIR}/test-behaviorist.md"
    awk '/^## 5\. /{on=1; next} /^## /{on=0} on' "${loop}" | grep -q 'redundant-test'
    grep -q  '^Tests removed: '                  "${VAULT_ROOT}/commands/v-work/steps/05-commit-capture.md"
}

@test "the design README seats every generator by a rule and routes it to the testing loop" {
    local f="${DESIGN_DIR}/README.md"
    for g in ${GENERATORS}; do
        grep "\[\[${g}\]\]" "${f}" | grep -qiE 'every `\(f2\)`|trigger:' \
            || { echo "README gives ${g} no seating rule"; return 1; }
    done
    grep -q 'testing loop' "${f}"
    grep -q 'team_max_test_designers` (default 5)' "${f}"
}
