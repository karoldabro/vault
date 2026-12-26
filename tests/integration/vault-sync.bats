#!/usr/bin/env bats
# Tests for bin/vault-sync.sh — git sync for an out-of-repo project vault.
#
# Real git against real repos, all inside $TEST_HOME with a local bare remote. No network.
# The exit codes are the contract every v-* command branches on (commands/_shared/vault-sync.md),
# so each one gets a test — and so does the promise that a failure leaves the worktree clean.

load "../helpers/setup.bash"

SYNC() { "${VAULT_ROOT}/bin/vault-sync.sh" "$@"; }

git_init() {
    local dir="$1"
    mkdir -p "${dir}"
    git -C "${dir}" init --quiet --initial-branch=main 2>/dev/null \
        || git -C "${dir}" init --quiet
    git -C "${dir}" config user.email "test@local"
    git -C "${dir}" config user.name  "test"
}

# A vault repo wired to a bare remote, with one commit on both sides.
make_vault_with_remote() {
    local vault="$1" remote="$2"
    git init --quiet --bare "${remote}"
    git_init "${vault}"
    echo "seed" > "${vault}/seed.md"
    git -C "${vault}" add seed.md
    git -C "${vault}" commit --quiet -m "init"
    git -C "${vault}" remote add origin "${remote}"
    git -C "${vault}" push --quiet -u origin HEAD
}

# A second clone of the same remote, to create divergence from "somewhere else".
make_peer() {
    local peer="$1" remote="$2"
    git_init "${peer}"
    git -C "${peer}" remote add origin "${remote}"
    git -C "${peer}" fetch --quiet origin
    git -C "${peer}" checkout --quiet -B main origin/HEAD 2>/dev/null \
        || git -C "${peer}" checkout --quiet -B main origin/main
    git -C "${peer}" branch --quiet --set-upstream-to=origin/main main 2>/dev/null || true
}

# Commit one file in a clone and push it. Usage: commit_and_push <clone> <file> <text>
commit_and_push() {
    echo "$3" > "$1/$2"
    git -C "$1" add "$2"
    git -C "$1" commit --quiet -m "change $2"
    git -C "$1" push --quiet origin HEAD:main
}

# A vault whose uncommitted edit to one file (default seed.md) conflicts with a newer remote commit.
make_conflicting_local_edit() {
    local file="${1:-seed.md}"
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    commit_and_push "${VAULT}" "${file}" "BASE"
    make_peer "${PEER}" "${REMOTE}"
    commit_and_push "${PEER}" "${file}" "THEIRS"
    echo "OURS" > "${VAULT}/${file}"
}

# Commands that run inside the vault in the middle of a pull, after git stashed the local edits.
# A pull that rebases a local commit runs the hook post-checkout instead of post-merge.
run_during_pull() {
    local hook="${VAULT}/.git/hooks/${2:-post-merge}"
    printf '#!/bin/sh\nunset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX\n%s\n' "$1" > "${hook}"
    chmod +x "${hook}"
}

# The script's own warnings. Git prints file names and stash ids as well, so a match on the whole
# output would also pass for a script that warns about nothing.
warnings() { grep -F -- "[warn]" <<<"$1"; }

setup() {
    make_test_home
    export GIT_AUTHOR_NAME="test"      GIT_AUTHOR_EMAIL="test@local"
    export GIT_COMMITTER_NAME="test"   GIT_COMMITTER_EMAIL="test@local"

    VAULT="${TEST_HOME}/vault/myproject"
    REMOTE="${TEST_HOME}/remotes/myproject.git"
    PEER="${TEST_HOME}/peer"
    # A code repo that holds an in-repo vault for the "vault is in-repo" cases.
    CODE_REPO="${TEST_HOME}/work/myproject"
    git_init "${CODE_REPO}"
    echo "code" > "${CODE_REPO}/README.md"
    git -C "${CODE_REPO}" add README.md
    git -C "${CODE_REPO}" commit --quiet -m "init"
}

teardown() {
    cleanup_test_home
}

# --- usage -------------------------------------------------------------------------------

@test "--help exits 0 and prints usage" {
    run SYNC --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"vault-sync.sh"* ]]
}

@test "a missing subcommand is a usage error" {
    run SYNC "${TEST_HOME}"
    [ "$status" -eq 2 ]
}

# --- pull --------------------------------------------------------------------------------

@test "pull fast-forwards a clean vault when the remote is ahead" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    make_peer "${PEER}" "${REMOTE}"
    echo "from elsewhere" > "${PEER}/peer.md"
    git -C "${PEER}" add peer.md
    git -C "${PEER}" commit --quiet -m "peer"
    git -C "${PEER}" push --quiet origin HEAD:main

    run SYNC pull "${VAULT}"
    [ "$status" -eq 0 ]
    [ -f "${VAULT}/peer.md" ]
}

@test "pull rebases local edits over an advanced remote without losing them" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    make_peer "${PEER}" "${REMOTE}"
    echo "from elsewhere" > "${PEER}/peer.md"
    git -C "${PEER}" add peer.md
    git -C "${PEER}" commit --quiet -m "peer"
    git -C "${PEER}" push --quiet origin HEAD:main

    echo "local work" > "${VAULT}/local.md"
    git -C "${VAULT}" add local.md
    git -C "${VAULT}" commit --quiet -m "local"

    run SYNC pull "${VAULT}"
    [ "$status" -eq 0 ]
    [ -f "${VAULT}/peer.md" ]
    [ -f "${VAULT}/local.md" ]
}

@test "a conflicting pull exits 1 and leaves no rebase in progress" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    make_peer "${PEER}" "${REMOTE}"
    echo "THEIRS" > "${PEER}/seed.md"
    git -C "${PEER}" commit --quiet -am "theirs"
    git -C "${PEER}" push --quiet origin HEAD:main

    echo "OURS" > "${VAULT}/seed.md"
    git -C "${VAULT}" commit --quiet -am "ours"

    run SYNC pull "${VAULT}"
    [ "$status" -eq 1 ]

    # The worktree must be usable afterwards: our commit intact, nothing half-applied.
    git_dir="$(git -C "${VAULT}" rev-parse --absolute-git-dir)"
    [ ! -d "${git_dir}/rebase-merge" ]
    [ ! -d "${git_dir}/rebase-apply" ]
    [ "$(cat "${VAULT}/seed.md")" = "OURS" ]
    run git -C "${VAULT}" status --porcelain
    [ -z "$output" ]
}

@test "a pull that cannot put local edits back exits 1 and names the files and the stash" {
    make_conflicting_local_edit

    run SYNC pull "${VAULT}"
    [ "$status" -eq 1 ]

    stash="$(git -C "${VAULT}" stash list --format=%h)"
    [ -n "${stash}" ]
    [ "$(git -C "${VAULT}" show "${stash}:seed.md")" = "OURS" ]
    warned="$(warnings "$output")"
    [[ "${warned}" == *"${stash}"* ]]
    [[ "${warned}" == *"seed.md"* ]]
    [[ "${warned}" == *"git -C ${VAULT} add"* ]]
}

@test "a pull whose stash does not apply at all exits 1 and names every stashed file" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    commit_and_push "${VAULT}" other.md "one"
    make_peer "${PEER}" "${REMOTE}"
    commit_and_push "${PEER}" peer.md "from elsewhere"
    echo "local seed" > "${VAULT}/seed.md"
    echo "local other" > "${VAULT}/other.md"
    # Another session writes a stashed file while the pull runs, so git applies none of the stash.
    run_during_pull "echo 'someone else' > '${VAULT}/other.md'"

    run SYNC pull "${VAULT}"
    [ "$status" -eq 1 ]
    [ -z "$(git -C "${VAULT}" ls-files -u)" ]

    stash="$(git -C "${VAULT}" stash list --format=%h)"
    warned="$(warnings "$output")"
    [[ "${warned}" == *"seed.md"* ]]
    [[ "${warned}" == *"other.md"* ]]
    [[ "${warned}" == *"stash apply ${stash}"* ]]
}

@test "a pull puts non-conflicting local edits back and exits 0" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    make_peer "${PEER}" "${REMOTE}"
    commit_and_push "${PEER}" peer.md "from elsewhere"
    echo "local edit" > "${VAULT}/seed.md"

    run SYNC pull "${VAULT}"
    [ "$status" -eq 0 ]
    [ -f "${VAULT}/peer.md" ]
    [ "$(cat "${VAULT}/seed.md")" = "local edit" ]
    [ -z "$(git -C "${VAULT}" stash list)" ]
}

@test "a pull ignores a stash that another worktree makes meanwhile" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    # One worktree on the vault's own commit makes a plain stash; one on another commit an autostash.
    same="${TEST_HOME}/same"
    ahead="${TEST_HOME}/ahead"
    git -C "${VAULT}" worktree add --quiet -b same "${same}"
    git -C "${VAULT}" worktree add --quiet -b ahead "${ahead}"
    git -C "${ahead}" commit --quiet --allow-empty -m "ahead"
    make_peer "${PEER}" "${REMOTE}"
    commit_and_push "${PEER}" peer.md "from elsewhere"
    echo "local edit" > "${VAULT}/seed.md"
    run_during_pull "echo 'side edit' | tee '${same}/seed.md' > '${ahead}/seed.md'
        git -C '${same}' stash push --quiet
        git -C '${ahead}' stash store -m autostash \$(git -C '${ahead}' stash create)"

    run SYNC pull "${VAULT}"
    [ "$status" -eq 0 ]
    [ "$(cat "${VAULT}/seed.md")" = "local edit" ]
    [ "$(git -C "${VAULT}" stash list | wc -l)" -eq 2 ]
}

@test "a pull stays silent about a stash that was there before it" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    echo "set aside" > "${VAULT}/seed.md"
    git -C "${VAULT}" stash push --quiet

    for flag in --dry-run ""; do
        run SYNC pull "${VAULT}" ${flag}
        [ "$status" -eq 0 ]
        [ -z "$(warnings "$output")" ]
    done
}

@test "an aborted pull that cannot put local edits back names them too" {
    make_conflicting_local_edit
    git -C "${VAULT}" commit --quiet -am "ours"
    echo "mine" > "${VAULT}/new.md"
    git -C "${VAULT}" add new.md
    run_during_pull "echo 'someone else' > '${VAULT}/new.md'" post-checkout

    run SYNC pull "${VAULT}"
    [ "$status" -eq 1 ]
    stash="$(git -C "${VAULT}" stash list --format=%h)"
    [[ "$(warnings "$output")" == *"stash ${stash} holds them: new.md"* ]]
}

@test "pull names a conflicted file with spaces and accents, and so does the next pull" {
    make_conflicting_local_edit "notas año.md"

    run SYNC pull "${VAULT}"
    [[ "$(warnings "$output")" == *"holds them: notas año.md"* ]]
    run SYNC pull "${VAULT}"
    [ "$status" -eq 1 ]
    [[ "$(warnings "$output")" == *"unresolved conflicts in: notas año.md"* ]]
}

@test "pull on a branch without commits brings the remote files and exits 0" {
    make_vault_with_remote "${PEER}" "${REMOTE}"
    git clone --quiet --no-checkout --branch main "${REMOTE}" "${VAULT}"
    git -C "${VAULT}" update-ref -d refs/heads/main

    run SYNC pull "${VAULT}"
    [ "$status" -eq 0 ]
    [ -f "${VAULT}/seed.md" ]
}

@test "pull on a repo with no upstream exits 5 and changes nothing" {
    git_init "${VAULT}"
    echo "seed" > "${VAULT}/seed.md"
    git -C "${VAULT}" add seed.md
    git -C "${VAULT}" commit --quiet -m "init"
    before="$(git -C "${VAULT}" rev-parse HEAD)"

    run SYNC pull "${VAULT}"
    [ "$status" -eq 5 ]
    [ "$(git -C "${VAULT}" rev-parse HEAD)" = "${before}" ]
}

# --- push --------------------------------------------------------------------------------

@test "push commits the given paths and advances the remote" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    mkdir -p "${VAULT}/sessions"
    echo "notes" > "${VAULT}/sessions/today.md"

    run SYNC push "${VAULT}" -m "capture today" "${VAULT}/sessions/today.md"
    [ "$status" -eq 0 ]

    run git -C "${VAULT}" log --oneline -1
    [[ "$output" == *"docs(vault): capture today"* ]]

    # The remote must actually hold that commit — a local-only commit is exit 5, not exit 0.
    # The bare repo's own HEAD is unborn, so name the branch rather than relying on it.
    branch="$(git -C "${VAULT}" rev-parse --abbrev-ref HEAD)"
    [ "$(git -C "${REMOTE}" rev-parse "${branch}")" = "$(git -C "${VAULT}" rev-parse HEAD)" ]
}

@test "push with nothing to stage makes no empty commit" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    before="$(git -C "${VAULT}" rev-parse HEAD)"

    run SYNC push "${VAULT}"
    [ "$status" -eq 0 ]
    [ "$(git -C "${VAULT}" rev-parse HEAD)" = "${before}" ]
}

@test "push defaults to the vault dir when no paths are given" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    echo "notes" > "${VAULT}/new.md"

    run SYNC push "${VAULT}" -m "sweep"
    [ "$status" -eq 0 ]
    run git -C "${VAULT}" show --name-only --format= HEAD
    [[ "$output" == *"new.md"* ]]
}

@test "push on a repo with no remote exits 5 but the commit exists locally" {
    git_init "${VAULT}"
    echo "seed" > "${VAULT}/seed.md"
    git -C "${VAULT}" add seed.md
    git -C "${VAULT}" commit --quiet -m "init"
    echo "notes" > "${VAULT}/new.md"

    run SYNC push "${VAULT}" -m "offline"
    [ "$status" -eq 5 ]

    run git -C "${VAULT}" log --oneline -1
    [[ "$output" == *"docs(vault): offline"* ]]
}

@test "push never stages gitignored local-only mounts" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    printf 'memory/\nserena/\n' > "${VAULT}/.gitignore"
    mkdir -p "${VAULT}/memory" "${VAULT}/serena"
    echo "local only" > "${VAULT}/memory/parent.md"
    echo "local only" > "${VAULT}/serena/state.yml"
    echo "real" > "${VAULT}/keep.md"

    run SYNC push "${VAULT}" -m "sweep"
    [ "$status" -eq 0 ]

    run git -C "${VAULT}" show --name-only --format= HEAD
    [[ "$output" == *"keep.md"* ]]
    [[ "$output" != *"memory/parent.md"* ]]
    [[ "$output" != *"serena/state.yml"* ]]
}

@test "push does not sweep in a dirty parent directory" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    # A sibling vault under the same parent must not be dragged into this commit.
    mkdir -p "${TEST_HOME}/vault/othervault"
    echo "not mine" > "${TEST_HOME}/vault/othervault/stray.md"
    echo "mine" > "${VAULT}/mine.md"

    run SYNC push "${VAULT}" -m "sweep"
    [ "$status" -eq 0 ]
    run git -C "${VAULT}" show --name-only --format= HEAD
    [[ "$output" == *"mine.md"* ]]
    [[ "$output" != *"stray.md"* ]]
}

@test "push refuses while a file holds unresolved conflicts and publishes nothing" {
    make_conflicting_local_edit
    run SYNC pull "${VAULT}"
    echo "session" > "${VAULT}/session.md"
    before="$(git -C "${REMOTE}" rev-parse main)"

    run SYNC push "${VAULT}" -m "everything"
    [ "$status" -eq 1 ]
    [[ "$(warnings "$output")" == *"seed.md"* ]]
    run SYNC push "${VAULT}" -m "one path" "${VAULT}/session.md"
    [ "$status" -eq 1 ]

    [ "$(git -C "${REMOTE}" rev-parse main)" = "${before}" ]
    [ "$(git -C "${VAULT}" rev-parse HEAD)" = "${before}" ]
}

@test "push works again after the printed steps resolve the conflict" {
    make_conflicting_local_edit
    run SYNC pull "${VAULT}"
    [ "$status" -eq 1 ]

    echo "BOTH" > "${VAULT}/seed.md"
    git -C "${VAULT}" add seed.md

    run SYNC push "${VAULT}" -m "resolved" "${VAULT}/seed.md"
    [ "$status" -eq 0 ]
    [ "$(git -C "${REMOTE}" show main:seed.md)" = "BOTH" ]
}

@test "push commits only the given paths when other files are staged" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    echo "unfinished" > "${VAULT}/other.md"
    git -C "${VAULT}" add other.md
    echo "session" > "${VAULT}/session.md"

    run SYNC push "${VAULT}" -m "mine" "${VAULT}/session.md"
    [ "$status" -eq 0 ]
    [ "$(git -C "${VAULT}" show --name-only --format= HEAD)" = "session.md" ]
    [ "$(git -C "${VAULT}" diff --cached --name-only)" = "other.md" ]

    # Nothing new in the given path: the staged file must not become a commit of its own.
    before="$(git -C "${VAULT}" rev-parse HEAD)"
    run SYNC push "${VAULT}" -m "again" "${VAULT}/session.md"
    [ "$status" -eq 0 ]
    [ "$(git -C "${VAULT}" rev-parse HEAD)" = "${before}" ]
}

@test "push by path publishes a deletion and a file name with spaces and accents" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    commit_and_push "${VAULT}" old.md "old"
    rm "${VAULT}/old.md"
    echo "note" > "${VAULT}/notas año.md"

    run SYNC push "${VAULT}" -m "mine" "${VAULT}/old.md" "${VAULT}/notas año.md"
    [ "$status" -eq 0 ]
    [ "$(git -C "${REMOTE}" ls-tree --name-only -z main | tr '\0' ',')" = "notas año.md,seed.md," ]
}

@test "push by path publishes both sides of a git mv" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    git -C "${VAULT}" mv seed.md renamed.md

    run SYNC push "${VAULT}" -m "rename" "${VAULT}/seed.md" "${VAULT}/renamed.md"
    [ "$status" -eq 0 ]
    [ "$(git -C "${REMOTE}" ls-tree --name-only main)" = "renamed.md" ]
}

@test "push publishes the given file when another given path is an empty folder" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    mkdir "${VAULT}/empty"
    echo "note" > "${VAULT}/note.md"

    run SYNC push "${VAULT}" -m "mine" "${VAULT}/note.md" "${VAULT}/empty"
    [ "$status" -eq 0 ]
    git -C "${REMOTE}" cat-file -e main:note.md
}

# --- repo classification -----------------------------------------------------------------

@test "a vault dir that is not a git repo exits 3 and is not git-initialised" {
    mkdir -p "${VAULT}"
    run SYNC pull "${VAULT}"
    [ "$status" -eq 3 ]
    [ ! -d "${VAULT}/.git" ]

    run SYNC push "${VAULT}"
    [ "$status" -eq 3 ]
    [ ! -d "${VAULT}/.git" ]
}

@test "a missing vault dir exits 3" {
    run SYNC pull "${TEST_HOME}/nope"
    [ "$status" -eq 3 ]
}

@test "an in-repo vault exits 4 and stages nothing" {
    mkdir -p "${CODE_REPO}/vault"
    echo "in repo" > "${CODE_REPO}/vault/notes.md"

    run SYNC push "${CODE_REPO}/vault" -m "should not happen"
    [ "$status" -eq 4 ]

    run git -C "${CODE_REPO}" diff --cached --name-only
    [ -z "$output" ]
    run git -C "${CODE_REPO}" log --oneline -1
    [[ "$output" != *"should not happen"* ]]
}

@test "a standalone vault run from inside itself still commits, never exits 4" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    echo "session" > "${VAULT}/session.md"

    cd "${VAULT}"
    run SYNC push "${VAULT}" -m "from inside"
    [ "$status" -eq 0 ]
    run git -C "${VAULT}" log --oneline -1
    [[ "$output" == *"docs(vault): from inside"* ]]
}

@test "a standalone vault run from a code repo commits to the vault, not the code repo" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    echo "session" > "${VAULT}/session.md"

    cd "${CODE_REPO}"
    run SYNC push "${VAULT}" -m "from the code repo"
    [ "$status" -eq 0 ]
    run git -C "${VAULT}" log --oneline -1
    [[ "$output" == *"docs(vault): from the code repo"* ]]
    run git -C "${CODE_REPO}" log --oneline -1
    [[ "$output" == *"init"* ]]
}

@test "an in-repo vault exits 4 wherever the caller runs from" {
    mkdir -p "${CODE_REPO}/vault"
    echo "in repo" > "${CODE_REPO}/vault/notes.md"

    for from in "${CODE_REPO}" "${CODE_REPO}/vault" "${TEST_HOME}"; do
        cd "${from}"
        run SYNC push "${CODE_REPO}/vault" -m "should not happen"
        [ "$status" -eq 4 ]
        run SYNC pull "${CODE_REPO}/vault"
        [ "$status" -eq 4 ]
    done
    run git -C "${CODE_REPO}" log --oneline -1
    [[ "$output" != *"should not happen"* ]]
}

# --- dry run -----------------------------------------------------------------------------

@test "--dry-run prints the git commands and changes nothing" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    before="$(git -C "${VAULT}" rev-parse HEAD)"
    echo "notes" > "${VAULT}/new.md"

    run SYNC push "${VAULT}" --dry-run -m "nope"
    [ "$status" -eq 0 ]
    [[ "$output" == *"[dry-run]"* ]]
    [[ "$output" == *"commit"* ]]
    [[ "$output" == *"push"* ]]

    [ "$(git -C "${VAULT}" rev-parse HEAD)" = "${before}" ]
    run git -C "${VAULT}" status --porcelain
    [[ "$output" == *"new.md"* ]]
}

@test "--dry-run pull leaves the vault untouched" {
    make_vault_with_remote "${VAULT}" "${REMOTE}"
    make_peer "${PEER}" "${REMOTE}"
    echo "from elsewhere" > "${PEER}/peer.md"
    git -C "${PEER}" add peer.md
    git -C "${PEER}" commit --quiet -m "peer"
    git -C "${PEER}" push --quiet origin HEAD:main

    run SYNC pull "${VAULT}" --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"[dry-run]"* ]]
    [ ! -f "${VAULT}/peer.md" ]
}
