#!/usr/bin/env bats
# Tests for the /v-team command, persona library, and plan template — file contracts only.
# (Agent-loop behavior is validated by manual dry-runs, not unit tests.)

load "../helpers/setup.bash"

setup() {
    make_test_home
}

teardown() {
    cleanup_test_home
}

@test "install.sh symlinks the v-team command + steps dir" {
    run "${VAULT_ROOT}/install.sh"
    [ "$status" -eq 0 ]
    assert_symlink_to "${HOME}/.claude/commands/v-team.md" "${VAULT_ROOT}/commands/v-team.md"
    assert_symlink_to "${HOME}/.claude/commands/v-team"    "${VAULT_ROOT}/commands/v-team"
}

@test "v-team dispatcher has the looped step routing" {
    local f="${VAULT_ROOT}/commands/v-team.md"
    [ -f "${f}" ]
    grep -q 'v-team/steps/03-propose-loop.md' "${f}"
    grep -q 'v-team/steps/04-execute-loop.md' "${f}"
    # reuses v-work steps 01/02/05
    grep -q 'v-work/steps/01-analyze.md'        "${f}"
    grep -q 'v-work/steps/02-load-context.md'   "${f}"
    grep -q 'v-work/steps/05-commit-capture.md' "${f}"
}

@test "both v-team step files exist" {
    [ -f "${VAULT_ROOT}/commands/v-team/steps/03-propose-loop.md" ]
    [ -f "${VAULT_ROOT}/commands/v-team/steps/04-execute-loop.md" ]
}

@test "plan template exists with type: plan and a test backlog" {
    local f="${VAULT_ROOT}/templates/plan.md"
    [ -f "${f}" ]
    grep -qE '^type: plan$'   "${f}"
    grep -q  'Test backlog'   "${f}"
    grep -q  'Work items'     "${f}"
}

@test "the plan template carries no process record, and points at the sidecar that does" {
    # The plan is a contract document: current truth only. Everything about how it was reached —
    # rounds, findings, rejected options — lives in templates/trail.md, or the plan grows past a
    # thousand lines again.
    local plan="${VAULT_ROOT}/templates/plan.md"
    local trail="${VAULT_ROOT}/templates/trail.md"
    [ -f "${trail}" ]
    grep -qE '^process_record:'          "${plan}"
    ! grep -q  'Critique trail'          "${plan}"
    ! grep -qE '^rounds:'                "${plan}"
    ! grep -qE '^convergence:'           "${plan}"
    ! grep -q  'Round 0'                 "${plan}"
    grep -qE '^type: trail$'             "${trail}"
    grep -q  'Findings & dispositions'   "${trail}"
    grep -q  'Rejected / deferred'       "${trail}"
}

@test "the plan template demands an exact file path per work item" {
    # The first thing lost when a plan is shortened is the path an implementing agent cannot
    # reconstruct. The table column is what protects it.
    grep -q 'file (exact path)' "${VAULT_ROOT}/templates/plan.md"
}

@test "the propose loop writes the trail to the sidecar, not into the plan" {
    local f="${VAULT_ROOT}/commands/v-team/steps/03-propose-loop.md"
    grep -q 'trail sidecar'      "${f}"
    grep -q 'templates/trail.md' "${f}"
    ! grep -q 'as \*\*Round 0\*\*'  "${f}"
}

@test "the execute loop never prints rounds or convergence to the user" {
    # Both are process state, already barred by _shared/communication.md.
    local f="${VAULT_ROOT}/commands/v-team/steps/04-execute-loop.md"
    ! grep -qE '^Review rounds: <n>' "${f}"
    grep -q 'Never print'            "${f}"
}

@test "v-team commits the sidecar alongside the plan" {
    grep -q 'trail.md' "${VAULT_ROOT}/commands/v-team.md"
}

# The architecture spec gate is wired in three places. Deleting any one leaves a session that
# believes the spec was checked, so each has its own guard.

@test "the approval gate runs the architecture spec check" {
    grep -q 'gate.sh arch' "${VAULT_ROOT}/commands/v-team.md"
}

@test "the propose loop instantiates the spec from the shared contract and gates it at finalise" {
    local f="${VAULT_ROOT}/commands/v-team/steps/03-propose-loop.md"
    grep -q 'architecture-spec.md' "${f}"
    grep -q 'arch-profiles/' "${f}"
    grep -q 'gate.sh arch' "${f}"
    grep -q 'arch_spec: <same-slug>.arch.md' "${f}"
}

@test "the human page is rendered, published, recorded and gated in the propose loop and at the approval gate" {
    local f="${VAULT_ROOT}/commands/v-team/steps/03-propose-loop.md"
    local h="${VAULT_ROOT}/commands/_shared/human-plan.md"
    local g s p
    g=$(awk 'index($0, "## (g) Finalise") == 1 {f=1; next} f && /^## / {exit} f' "${f}" | tr '\n' ' ' | tr -s ' ')
    grep -qF '**Human page.** Run the `## Publish` routine of `$VAULT_FRAMEWORK_PATH/commands/_shared/human-plan.md`' <<<"$g"
    s=$(awk 'index($0, "## Step 4 ") == 1 {f=1; next} f && /^## / {exit} f' "${VAULT_ROOT}/commands/v-team.md" | tr '\n' ' ' | tr -s ' ')
    grep -qF 'gate.sh human <plan>' <<<"$s"
    grep -qF 'run the `## Publish` routine of `$VAULT_FRAMEWORK_PATH/commands/_shared/human-plan.md`' <<<"$s"
    p=$(awk 'index($0, "## Publish") == 1 {f=1; next} f && /^## / {exit} f' "${h}")
    grep -qF 'bin/render-human.sh <plan>' <<<"$p"
    grep -qF -- '--record <value>' <<<"$p"
    grep -qF 'bin/gate.sh human <plan>' <<<"$p"
    grep -qF '8. Run `bin/gate.sh human <plan>`' <<<"$p"
    grep -qF 'human_plan' <<<"$p"
    grep -qF 'file:<page name>' <<<"$p"
}

@test "the master plan check is wired into the propose loop and the approval gate" {
    local f="${VAULT_ROOT}/commands/v-team/steps/03-propose-loop.md"
    grep -q 'templates/master-plan.md' "${f}"
    grep -q 'session_of' "${f}"
    grep -q 'gate.sh master' "${f}"
    grep -q 'gate.sh master' "${VAULT_ROOT}/commands/v-team.md"
    [ -f "${VAULT_ROOT}/templates/master-plan.md" ]
}

@test "the human plan contract, renderer, gate library and page skeleton exist" {
    [ -f "${VAULT_ROOT}/commands/_shared/human-plan.md" ]
    [ -x "${VAULT_ROOT}/bin/render-human.sh" ]
    for p in lib/human-render.sh lib/human-check.sh templates/human-plan.html templates/human-plan-sections.tsv; do
        [ -f "${VAULT_ROOT}/${p}" ]
    done
}

@test "the architecture spec contract and both templates exist" {
    [ -f "${VAULT_ROOT}/commands/_shared/architecture-spec.md" ]
    for p in code harness; do
        [ -f "${VAULT_ROOT}/arch-profiles/${p}.tsv" ]
        [ -f "${VAULT_ROOT}/arch-profiles/${p}.md" ]
    done
    grep -q '^arch_spec:' "${VAULT_ROOT}/templates/plan.md"
}

@test "each shared persona declares type: persona and a base_agent" {
    for p in security performance quality skeptic; do
        local f="${VAULT_ROOT}/personas/_shared/${p}.md"
        [ -f "${f}" ] || { echo "missing shared persona: ${f}"; return 1; }
        grep -qE '^type: persona$'  "${f}"
        grep -qE '^base_agent: '    "${f}"
    done
}

@test "each stack pack is a persona-pack that composes shared + a local persona" {
    for pack in api-laravel nuxt flutter; do
        local f="${VAULT_ROOT}/personas/${pack}.md"
        [ -f "${f}" ] || { echo "missing pack: ${f}"; return 1; }
        grep -qE '^type: persona-pack$' "${f}"
        grep -qE '^use_shared: '        "${f}"
        grep -q  '## Persona:'          "${f}"   # at least one stack-local persona
    done
}

@test "resolution doc documents all three auto-detect markers + fallback" {
    local f="${VAULT_ROOT}/personas/_resolution.md"
    [ -f "${f}" ]
    grep -q 'composer.json'  "${f}"
    grep -q 'nuxt.config'    "${f}"
    grep -q 'pubspec.yaml'   "${f}"
    grep -qi 'fallback'      "${f}"
}

@test "VAULT.md template documents the v-team persona config keys" {
    local f="${VAULT_ROOT}/templates/VAULT.md"
    grep -q 'project_type:'             "${f}"
    grep -q 'team_max_rounds:'          "${f}"
    grep -q 'team_max_parallel_critics:' "${f}"
}

@test "skeptic persona carries the pre-mortem technique (ADR-017)" {
    local f="${VAULT_ROOT}/personas/_shared/skeptic.md"
    grep -qi 'pre-mortem'            "${f}"
    grep -qi 'prospective hindsight' "${f}"
}

@test "propose-loop synthesizer carries dissent + grounding-ownership hardening (ADR-017)" {
    local f="${VAULT_ROOT}/commands/v-team/steps/03-propose-loop.md"
    grep -qi 'minority flag' "${f}"
    grep -qi 'sycophancy'    "${f}"
    grep -qi 'critic-owned'  "${f}"
}

@test "every ADR file is registered in decisions/_inventory.md" {
    local dir="${VAULT_ROOT}/vault/decisions"
    for f in "${dir}"/ADR-*.md; do
        local id
        id="$(basename "${f}" | grep -oE '^ADR-[0-9]+')"
        [ -n "${id}" ] || { echo "malformed ADR filename: ${f}"; return 1; }
        grep -q "${id}-" "${dir}/_inventory.md" || { echo "unregistered ADR: ${id}"; return 1; }
    done
}

@test "the propose loop no longer splits feature work; /v-pm does" {
    PL="${VAULT_ROOT}/commands/v-team/steps/03-propose-loop.md"
    ! grep -q '(f3)' "${PL}"
    grep -q 'planned by `/v-pm` instead' "${PL}"
    grep -q "trail sidecar of the caller's plan" "${PL}"
}

@test "shared feature pickup refuses a session that may not start, claims the row, and loads the brief" {
    PU="${VAULT_ROOT}/commands/_shared/feature-pickup.md"
    [ -f "${PU}" ]
    [ ! -e "${VAULT_ROOT}/commands/v-team/steps/00-feature-pickup.md" ]
    grep -q  'pm-plan.sh order <plan>' "${PU}"
    grep -q  '`todo` and `runnable`'   "${PU}"
    grep -q  'status=doing'            "${PU}"
    grep -q  '`## Goal` is the task restatement' "${PU}"
    grep -qi 'legacy layout'           "${PU}"
    grep -q  'commands/_shared/feature-pickup.md' "${VAULT_ROOT}/commands/v-team.md"
    grep -q  'commands/_shared/feature-pickup.md' "${VAULT_ROOT}/commands/v-work.md"
}

# --- the consumer seat -------------------------------------------------------------------
#
# The seat is called guaranteed, and nothing outside prose would notice if it stopped being seated.
# These are the ceiling: they catch the seat being deleted or quietly demoted to a relevance pick.
# They cannot catch a run that skipped it, because there is no runtime to check.

@test "the consumer persona exists and simulates rather than reviews" {
    local f="${VAULT_ROOT}/personas/_shared/consumer.md"
    [ -f "${f}" ]
    grep -q '^id: consumer'        "${f}"
    grep -q '^base_agent: '        "${f}"
    # The dry run is the whole method. A checklist-only version of this seat approves the handoff
    # that reads complete and is not, which is the defect it exists to catch.
    grep -qi 'literal text'        "${f}"
    grep -qi 'one real output'     "${f}"
}

@test "the consumer seat is guaranteed in all three selection regimes" {
    local f="${VAULT_ROOT}/personas/_resolution.md"
    # §2 dev packs, §2.1 testing group, §2.2 business packs each carry their own seat list. A seat
    # written into one of them only is not guaranteed; it is guaranteed for dev work and absent
    # everywhere else.
    [ "$(grep -c 'consumer' "${f}")" -ge 3 ]
    grep -q 'always in on the PROPOSE panel'                    "${f}"
    grep -q 'never dropped by the cap'                          "${f}"
    grep -q 'The testing group replaces the mechanism lenses'   "${f}"
    grep -q 'the primary architect, or `consumer`'              "${f}"
}

@test "the cap may be raised rather than dropping a triggered lens" {
    # architect + consumer + a triggered lens + skeptic is four seats against a default of three.
    # Without this line the resolution silently drops the lens the change itself implicated.
    grep -q 'raise' "${VAULT_ROOT}/personas/_resolution.md"
    tr '\n' ' ' < "${VAULT_ROOT}/personas/_resolution.md" \
        | grep -q 'raises `team_max_parallel_critics` by one'
}

@test "the propose loop spawns the seat and demands its dry run" {
    local f="${VAULT_ROOT}/commands/v-team/steps/03-propose-loop.md"
    grep -q '_shared/consumer.md'  "${f}"
    grep -qi 'literal text'        "${f}"
    # The envelope must say where the dry run goes, or the critic returns prose instead of grounding.
    grep -q '`check` field'        "${f}"
}

@test "v-work writes the plan artifact its own output contract describes" {
    local f="${VAULT_ROOT}/commands/v-work/steps/03-propose.md"
    # The step described a Layer 2 artifact and named no path, so /v-work wrote no plan file and
    # nothing mechanical ever saw its work.
    grep -q 'templates/plan.md'    "${f}"
    grep -q 'plans/YYYY-MM-DD-HHMM' "${f}"
    grep -q 'doc-lint.sh <plan>'   "${f}"
    # It runs no panel, so it must not claim a trail sidecar.
    grep -q 'no trail sidecar'     "${f}"
}

@test "the commit step stages the plan artifact" {
    grep -q 'Stage the plan artifact too' "${VAULT_ROOT}/commands/v-work/steps/05-commit-capture.md"
}

@test "the plan template carries the artifact lifecycle table" {
    local f="${VAULT_ROOT}/templates/plan.md"
    grep -q '^## Artifact lifecycles' "${f}"
    grep -q 'what requires it'        "${f}"
    grep -q 'missing or wrong'        "${f}"
    # The `none` escape must be shown, not described: the first version described it and the two
    # plausible shapes an author would write both failed the check they were meant to escape.
    grep -qF '| none | this plan edits three existing files and hands nothing to anyone | | | |' "${f}"
}

# The execute loop feeds probe rows to every critic. Deleting these lines leaves a review that reads no probes.

@test "T-10 the execute loop records the probe base, runs the helper with posture own and prints the operator line" {
    local f="${VAULT_ROOT}/commands/v-team/steps/04-execute-loop.md"
    grep -q 'PROBE_BASE=' "${f}"
    grep -q 'probe-panel.sh run --posture own' "${f}"
    grep -q 'critic-panel.md' "${f}"
    grep -q 'Probes:' "${f}"
}

@test "T15: v-team and v-work run the goal check, copy the goal block, and always print the goal line" {
    local loop="${VAULT_ROOT}/commands/v-team/steps/03-propose-loop.md"
    grep -q '\*\*Then check the goal:\*\* `$VAULT_FRAMEWORK_PATH/bin/gate.sh goal <plan>`' "${VAULT_ROOT}/commands/v-team.md"
    grep -q '^7\. \*\*Copy the goal block\.\*\*' "${loop}"
    grep -q 'Then run `$VAULT_FRAMEWORK_PATH/bin/gate.sh goal <plan>`' "${loop}"
    grep -q 'the goal line of `commands/v-pm.md` Step 4 for a master or `session_of` plan' "${loop}"
    grep -q 'the master.s goal line in the form of `commands/v-pm.md` Step 4' "${VAULT_ROOT}/commands/v-work/steps/03-propose.md"
    grep -q 'tell the operator to run `/v-pm reconcile <feature>` on the master' "${VAULT_ROOT}/commands/v-work/steps/03-propose.md"
}

# t23_section <file> <heading prefix>: the lines of one section, up to the next heading of level 2 or 3.
t23_section() { awk -v h="$2" 'index($0, h) == 1 {f=1; next} f && /^##+ / {exit} f' "$1"; }
t23_flat() { tr '\n' ' ' <<<"$1" | tr -s ' '; }
t23_absent() { if grep -qF -- "$1" <<<"$2"; then echo "unexpected: $1"; return 1; fi; }

@test "MCD-T23: the approval Impact line copies deliver.sh --plan in the four step files, and a protected base is never named as pushed" {
    local c="${VAULT_ROOT}/commands"
    F=$(t23_flat "$(cat "${c}/v-team.md")")
    grep -qF 'The `Impact` line carries the `Impact:` line that `03-propose-loop.md` §(g) printed' <<<"$F"
    F=$(t23_flat "$(t23_section "${c}/v-team/steps/03-propose-loop.md" '## (g) Finalise')")
    grep -qF 'bin/deliver.sh <repo> --plan --record <plan>`, which pins the delivery targets' <<<"$F"
    F=$(t23_flat "$(t23_section "${c}/v-work/steps/03-propose.md" '### Layer 1')")
    grep -qF 'bin/deliver.sh <repo> --plan --record <plan>` and copy its `Impact:` line into the `Impact` line' <<<"$F"
    F=$(t23_flat "$(t23_section "${c}/v-pm.md" '### Step 4')")
    grep -qF 'bin/deliver.sh <repo> --plan` and put its `Impact:` line in the impact' <<<"$F"

    # --plan on the checked-out protected base names the session branch, never main
    # shellcheck source=../fixtures/delivery/git.bash
    . "${VAULT_ROOT}/tests/fixtures/delivery/git.bash"
    W="${TEST_HOME}/mcd-t23"; mkdir -p "$W"
    export XDG_STATE_HOME="$W/state"
    mk_origin $'pr_base: main\npr_targets: develop=dev-{branch}, main={branch}\npr_protected: prod'
    mk_clone c
    printf -- '---\nslug: S1\n---\n# p\n' > "$W/plan.md"
    run "${VAULT_ROOT}/bin/deliver.sh" "$W/c" --plan --record "$W/plan.md"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    grep -qxF 'Impact: the close pushes the session branch and opens pull requests into develop, main' <<<"$output"
    t23_absent 'pushes main' "$output"
}
