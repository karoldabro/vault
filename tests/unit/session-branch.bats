#!/usr/bin/env bats
# Behaviour tests for bin/session-branch.sh against a local bare origin. The script settles the session
# branch before the first edit: it keeps an unprotected branch sharing history with the base, cuts one
# from origin/<pr_base> otherwise, and merges the branch of each `done` same-repo dependency.
# Contract: vault/plans/2026-11-15-1253-master-close-delivery.md `## Decisions`, the session-branch row;
# commands/v-work/steps/04-execute.md §4.1 acts on its exits.

load "../helpers/setup.bash"

setup() {
    export VAULT_ROOT="${VAULT_ROOT:-/code}"
    SB="${VAULT_ROOT}/bin/session-branch.sh"
    # shellcheck source=../fixtures/delivery/git.bash
    . "${VAULT_ROOT}/tests/fixtures/delivery/git.bash"
    T="$(mktemp -d)"
    export HOME="${T}/home" XDG_STATE_HOME="${T}/state"
    mkdir -p "${HOME}"
    CFG=$'pr_base: main\npr_targets: develop=dev-{branch}, main={branch}\npr_protected: prod'
}

teardown() { rm -rf "${T}"; }

# fresh <case>: a new $W holding origin.git, its seed and a clone `c` that sits on main.
fresh() {
    W="${T}/$1"; mkdir -p "$W"
    mk_origin "${CFG}"
    mk_clone c
}

# master <row>...: $W/m/plan.md, a master whose ## Sessions table holds the given rows, and a brief for S1.
master() {
    mkdir -p "$W/m/briefs"
    {
        printf -- '---\ntype: plan\nslug: demo-master\ntags: [plan, feature-plan]\n---\n\n# demo\n\n## Sessions\n\n'
        printf '| id | repo | scope | command | status | depends | date | evidence |\n'
        printf '|----|------|-------|---------|--------|---------|------|----------|\n'
        printf '%s\n' "$@"
    } > "$W/m/plan.md"
    printf '# S1 brief\n' > "$W/m/briefs/S1-thing.md"
}

head_is() { [ "$(git -C "$1" symbolic-ref --quiet --short HEAD)" = "$2" ] || { echo "HEAD of $1 is not $2"; return 1; }; }
same_commit() { [ "$(git -C "$1" rev-parse "$2")" = "$(git -C "$1" rev-parse "$3")" ] || { echo "$2 != $3 in $1"; return 1; }; }
holds() { git -C "$1" merge-base --is-ancestor "$2" HEAD || { echo "$2 is not in HEAD of $1"; return 1; }; }
lacks() { if git -C "$1" merge-base --is-ancestor "$2" HEAD; then echo "$2 is in HEAD of $1"; return 1; fi; }
absent() { if grep -qF -- "$1" <<<"$2"; then echo "unexpected: $1"; return 1; fi; }
no_local_branch() { if git -C "$1" rev-parse -q --verify "refs/heads/$2" >/dev/null; then echo "local branch $2 exists"; return 1; fi; }
last_line() { [ "$(tail -n1 <<<"$1")" = "$2" ] || { echo "last line: $(tail -n1 <<<"$1")"; return 1; }; }

# ---- the session-branch rows of the dossier, one function per case

on_main_is_cut() {
    fresh main-cut
    master "| S1 | - | this | /v-work | doing | | | |" "| S3 | - | other | /v-work | doing | | | |"
    run "${SB}" "$W/c" "$W/m/plan.md#S1"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    last_line "$output" "session-branch: cut S1-thing"
    head_is "$W/c" S1-thing
    same_commit "$W/c" HEAD origin/main
    # a row with no brief is named <id>-<master slug>
    git -C "$W/c" switch -q main
    run "${SB}" "$W/c" "$W/m/plan.md#S3"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    last_line "$output" "session-branch: cut S3-demo-master"
    head_is "$W/c" S3-demo-master
}

feature_branch_is_kept() {
    fresh keep
    git -C "$W/c" switch -q -c feat
    printf 'mine\n' > "$W/c/b.txt"; git -C "$W/c" add b.txt; git -C "$W/c" commit -qm mine
    local tip; tip=$(git -C "$W/c" rev-parse HEAD)
    seed_commit main c.txt moved "base moves ahead"
    run "${SB}" "$W/c" --name S1-thing
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    last_line "$output" "session-branch: kept feat"
    head_is "$W/c" feat
    same_commit "$W/c" HEAD "$tip"
}

detached_is_cut() {
    fresh detached
    git -C "$W/c" switch -q --detach HEAD
    run "${SB}" "$W/c" --name S1-thing
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    last_line "$output" "session-branch: cut S1-thing"
    head_is "$W/c" S1-thing
}

dirty_is_refused() {
    fresh dirty
    printf 'edit\n' >> "$W/c/a.txt"
    run "${SB}" "$W/c" --name S1-thing
    [ "$status" -eq 1 ]
    [[ "$output" == *"uncommitted changes"* ]]
    head_is "$W/c" main
    git -C "$W/c" diff --quiet -- a.txt && { echo "the edit was lost"; return 1; }
    return 0
}

dependency_is_merged_other_repo_ignored() {
    fresh dep
    seed_commit S0-dep d.txt dep "dependency work"
    git init -q -b main "$W/other"
    # the repo cell is resolved relative to the master's folder
    master "| S0 | ../c | dep | /v-work | done | | 2026-11-14 | evidence: abc1234; branch: S0-dep |" \
           "| S2 | $W/other | elsewhere | /v-work | done | | 2026-11-14 | evidence: def5678; branch: nowhere |" \
           "| S1 | $W/c | this | /v-work | doing | S0, S2 | | |"
    run "${SB}" "$W/c" "$W/m/plan.md#S1"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    [[ "$output" == *"session-branch: merged S0 (S0-dep)"* ]]
    absent "S2" "$output"
    last_line "$output" "session-branch: cut S1-thing"
    holds "$W/c" origin/S0-dep
    [ -f "$W/c/d.txt" ]
}

unreadable_dependency_repo_exits_2() {
    fresh badrepo
    mkdir -p "$W/plain"
    master "| S0 | ../gone | dep | /v-work | done | | 2026-11-14 | evidence: abc1234; branch: S0-dep |" \
           "| S1 | - | this | /v-work | doing | S0 | | |"
    run "${SB}" "$W/c" "$W/m/plan.md#S1"
    [ "$status" -eq 2 ] || { echo "$output"; return 1; }
    [[ "$output" == *"dependency S0 names repo"*"does not exist"* ]]
    git -C "$W/c" switch -q main
    master "| S0 | ../plain | dep | /v-work | done | | 2026-11-14 | evidence: abc1234; branch: S0-dep |" \
           "| S1 | - | this | /v-work | doing | S0 | | |"
    run "${SB}" "$W/c" "$W/m/plan.md#S1"
    [ "$status" -eq 2 ] || { echo "$output"; return 1; }
    [[ "$output" == *"dependency S0 names repo"*"no git repo"* ]]
}

# merge_pending <dir>: start a merge of origin/S0-dep that waits for its commit.
merge_pending() { git -C "$1" merge -q --no-ff --no-commit origin/S0-dep >/dev/null 2>&1; }

merge_on_protected_is_refused() {
    fresh pending
    seed_commit S0-dep d.txt dep "dependency work"
    git -C "$W/c" fetch -q origin
    local before; before=$(git -C "$W/c" rev-parse HEAD)
    merge_pending "$W/c"
    run "${SB}" "$W/c" --name S1-thing
    [ "$status" -eq 1 ] || { echo "$output"; return 1; }
    [[ "$output" == *"a merge is in progress on main"* ]]
    head_is "$W/c" main
    same_commit "$W/c" HEAD "$before"
    git -C "$W/c" rev-parse -q --verify MERGE_HEAD >/dev/null
    git -C "$W/c" merge --abort
    git -C "$W/c" switch -q --detach HEAD
    merge_pending "$W/c"
    run "${SB}" "$W/c" --name S1-thing
    [ "$status" -eq 1 ] || { echo "$output"; return 1; }
    [[ "$output" == *"a merge is in progress on the detached HEAD"* ]]
    same_commit "$W/c" HEAD "$before"
    git -C "$W/c" rev-parse -q --verify MERGE_HEAD >/dev/null
}

dependency_without_branch_names_the_row() {
    fresh nobranch
    master "| S0 | - | dep | /v-work | done | | 2026-11-14 | evidence: abc1234 |" \
           "| S1 | - | this | /v-work | doing | S0 | | |"
    run "${SB}" "$W/c" "$W/m/plan.md#S1"
    [ "$status" -eq 1 ]
    [[ "$output" == *"dependency S0 has no branch: entry"* ]]
}

dependency_conflict_then_resolved() {
    fresh conflict
    seed_commit S0-dep a.txt $'one\nfrom S0\nthree' "S0 edits line two"
    seed_commit S0b-dep a.txt $'one\nfrom S0b\nthree' "S0b edits line two"
    master "| S0 | - | dep | /v-work | done | | 2026-11-14 | evidence: abc1234; branch: S0-dep |" \
           "| S0b | - | dep | /v-work | done | | 2026-11-14 | evidence: abc5678; branch: S0b-dep |" \
           "| S1 | - | this | /v-work | doing | S0, S0b | | |"
    run "${SB}" "$W/c" "$W/m/plan.md#S1"
    [ "$status" -eq 3 ] || { echo "$output"; return 1; }
    [[ "$output" == *"conflict merging dependency S0b (S0b-dep)"* ]]
    [[ "$output" == *"session-branch: conflict file a.txt"* ]]
    # a rerun with the file still unmerged exits 3 again
    printf 'one\nresolved\nthree\n' > "$W/c/a.txt"
    run "${SB}" "$W/c" "$W/m/plan.md#S1"
    [ "$status" -eq 3 ] || { echo "$output"; return 1; }
    [[ "$output" == *"session-branch: conflict file a.txt"* ]]
    # resolved and staged: the rerun concludes the merge and exits 0
    git -C "$W/c" add a.txt
    run "${SB}" "$W/c" "$W/m/plan.md#S1"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    last_line "$output" "session-branch: kept S1-thing"
    if git -C "$W/c" rev-parse -q --verify MERGE_HEAD >/dev/null; then echo "MERGE_HEAD left"; return 1; fi
    holds "$W/c" origin/S0-dep
    holds "$W/c" origin/S0b-dep
    [ "$(sed -n 2p "$W/c/a.txt")" = resolved ]
}

linked_worktree_merges() {
    fresh linked
    seed_commit S0-dep d.txt dep "dependency work"
    git -C "$W/c" worktree add -q -b S1-thing "$W/lw" origin/main 2>/dev/null
    master "| S0 | $W/c | dep | /v-work | done | | 2026-11-14 | evidence: abc1234; branch: S0-dep |" \
           "| S1 | $W/c | this | /v-work | doing | S0 | | |"
    run "${SB}" "$W/lw" "$W/m/plan.md#S1"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    [[ "$output" == *"session-branch: merged S0 (S0-dep)"* ]]
    holds "$W/lw" origin/S0-dep
}

dash_branch_runs_nothing() {
    fresh dash
    seed_commit carrier d.txt dep "would be merged"
    local sha; sha=$(git -C "$W/origin.git" rev-parse refs/heads/carrier)
    git -C "$W/origin.git" update-ref refs/heads/-dep "$sha"
    master "| S0 | - | dep | /v-work | done | | 2026-11-14 | evidence: abc1234; branch: -dep |" \
           "| S1 | - | this | /v-work | doing | S0 | | |"
    run "${SB}" "$W/c" "$W/m/plan.md#S1"
    [ "$status" -eq 1 ] || { echo "$output"; return 1; }
    [[ "$output" == *"dependency S0"* ]]
    lacks "$W/c" "$sha"
    [ ! -e "$W/c/d.txt" ]
}

protected_name_is_refused() {
    fresh protected
    local before; before=$(git -C "$W/c" rev-parse HEAD)
    local n
    for n in prod develop main; do
        run "${SB}" "$W/c" --name "$n"
        [ "$status" -eq 1 ] || { echo "--name $n: $output"; return 1; }
        [[ "$output" == *"the session branch name $n is protected"* ]] || { echo "--name $n: $output"; return 1; }
        head_is "$W/c" main
        same_commit "$W/c" HEAD "$before"
    done
    no_local_branch "$W/c" prod
    no_local_branch "$W/c" develop
}

missing_dependency_branch_is_refused() {
    fresh missing
    master "| S0 | - | dep | /v-work | done | | 2026-11-14 | evidence: abc1234; branch: S0-missing |" \
           "| S1 | - | this | /v-work | doing | S0 | | |"
    run "${SB}" "$W/c" "$W/m/plan.md#S1"
    [ "$status" -eq 1 ] || { echo "$output"; return 1; }
    [[ "$output" == *"dependency S0"* ]]
    [[ "$output" == *"origin does not hold"* ]]
}

doing_dependency_is_not_merged() {
    fresh doingdep
    seed_commit S0-dep d.txt dep "dependency work"
    local sha; sha=$(git -C "$W/origin.git" rev-parse refs/heads/S0-dep)
    master "| S0 | - | dep | /v-work | doing | | 2026-11-14 | evidence: abc1234; branch: S0-dep |" \
           "| S1 | - | this | /v-work | doing | S0 | | |"
    run "${SB}" "$W/c" "$W/m/plan.md#S1"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    absent "merged" "$output"
    last_line "$output" "session-branch: cut S1-thing"
    lacks "$W/c" "$sha"
}

unreadable_origin_exits_7() {
    fresh noorigin
    mv "$W/origin.git" "$W/origin.moved"
    run "${SB}" "$W/c" --name S1-thing
    [ "$status" -eq 7 ] || { echo "$output"; return 1; }
    head_is "$W/c" main
}

orphan_branch_is_cut() {
    fresh orphan
    git -C "$W/c" switch -q --orphan lone
    printf 'alone\n' > "$W/c/lone.txt"; git -C "$W/c" add lone.txt; git -C "$W/c" commit -qm lone
    run "${SB}" "$W/c" --name S1-thing
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
    last_line "$output" "session-branch: cut S1-thing"
    head_is "$W/c" S1-thing
    same_commit "$W/c" HEAD origin/main
}

@test "MCD-T29: on main cuts the brief's name, or <id>-<slug> with no brief" {
    on_main_is_cut
}

@test "MCD-T29: an unprotected branch sharing history with the base is kept" {
    feature_branch_is_kept
}

@test "MCD-T29: a detached HEAD is cut" {
    detached_is_cut
}

@test "MCD-T29: uncommitted changes are refused and kept" {
    dirty_is_refused
}

@test "MCD-T29: a done same-repo dependency is merged, another repo's is ignored" {
    dependency_is_merged_other_repo_ignored
}

@test "MCD-T29: a done dependency without branch: names the row" {
    dependency_without_branch_names_the_row
}

@test "MCD-T29: a dependency repo that is missing or no git repo exits 2" {
    unreadable_dependency_repo_exits_2
}

@test "MCD-T29: a pending merge on a protected branch or detached HEAD is refused" {
    merge_on_protected_is_refused
}

@test "MCD-T29: a dependency conflict exits 3 until resolved and staged" {
    dependency_conflict_then_resolved
}

@test "MCD-T29: a linked worktree of the same repo merges the dependency" {
    linked_worktree_merges
}

@test "MCD-T29: a dependency branch starting with - runs nothing" {
    dash_branch_runs_nothing
}

@test "MCD-T29: --name prod, develop or main is protected and cuts nothing" {
    protected_name_is_refused
}

@test "MCD-T29: a done dependency whose branch origin lacks is refused" {
    missing_dependency_branch_is_refused
}

@test "MCD-T29: a doing dependency is not merged" {
    doing_dependency_is_not_merged
}

@test "MCD-T29: an unreadable origin exits 7" {
    unreadable_origin_exits_7
}

@test "MCD-T29: an orphan branch shares no history and is cut from origin/main" {
    orphan_branch_is_cut
}
