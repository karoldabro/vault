#!/usr/bin/env bats
# Tests for bin/vault-remote.sh — lists vaults without git or a remote, and gives one both.

load "../helpers/setup.bash"

# make_repo <dir> [remote-path] — a repo with one commit, and origin when a path is given.
make_repo() {
    mkdir -p "$1"
    git -C "$1" init --quiet --initial-branch=main
    echo note > "$1/note.md"
    git -C "$1" add note.md
    git -C "$1" commit --quiet -m init
    if [ -n "${2:-}" ]; then git -C "$1" remote add origin "$2"; fi
}

setup() {
    make_test_home
    export VAULT_HOME="${TEST_HOME}/vault"
    export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@local GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@local
    mkdir -p "${VAULT_HOME}/_global" "${TEST_HOME}/remotes"
    SCRIPT="${VAULT_ROOT}/bin/vault-remote.sh"
}

teardown() {
    cleanup_test_home
}

@test "check lists a vault with no git and one with no remote, and exits 1" {
    mkdir -p "${VAULT_HOME}/loose"
    make_repo "${VAULT_HOME}/local-only"
    make_repo "${VAULT_HOME}/backed" "${TEST_HOME}/remotes/backed.git"
    run "${SCRIPT}" check
    [ "$status" -eq 1 ]
    [[ "$output" == *$'loose\tno git'* ]]
    [[ "$output" == *$'local-only\tno remote\t'"${VAULT_HOME}/local-only"* ]]
    [[ "$output" != *backed* ]]
}

@test "check exits 0 and prints nothing when every vault has both" {
    make_repo "${VAULT_HOME}/backed" "${TEST_HOME}/remotes/backed.git"
    run "${SCRIPT}" check
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "check skips _global, the local-only machine layer" {
    run "${SCRIPT}" check
    [ "$status" -eq 0 ]
    [[ "$output" != *_global* ]]
}

@test "check judges a symlinked in-repo vault by the code repo that holds it" {
    make_repo "${TEST_HOME}/work/code" "${TEST_HOME}/remotes/code.git"
    mkdir -p "${TEST_HOME}/work/code/vault"
    ln -s "${TEST_HOME}/work/code/vault" "${VAULT_HOME}/code"
    make_repo "${TEST_HOME}/work/bare-code"
    mkdir -p "${TEST_HOME}/work/bare-code/vault"
    ln -s "${TEST_HOME}/work/bare-code/vault" "${VAULT_HOME}/bare-code"
    run "${SCRIPT}" check
    [ "$status" -eq 1 ]
    [[ $'\n'"$output" != *$'\ncode\t'* ]]
    [[ "$output" == *$'bare-code\tno remote\t'"${TEST_HOME}/work/bare-code"* ]]
}

@test "check refuses a vault home that does not exist" {
    run "${SCRIPT}" check --vault-home "${TEST_HOME}/nowhere"
    [ "$status" -eq 2 ]
}

@test "attach gives a plain folder git, a .gitignore, a commit and a pushed upstream" {
    mkdir -p "${VAULT_HOME}/notes/company"
    echo plan > "${VAULT_HOME}/notes/company/company.md"
    git init --quiet --bare "${TEST_HOME}/remotes/notes.git"
    run "${SCRIPT}" attach "${VAULT_HOME}/notes" --url "${TEST_HOME}/remotes/notes.git"
    [ "$status" -eq 0 ]
    [ -f "${VAULT_HOME}/notes/.gitignore" ]
    git -C "${VAULT_HOME}/notes" ls-files --error-unmatch company/company.md
    [ "$(git -C "${VAULT_HOME}/notes" rev-parse HEAD)" = "$(git -C "${TEST_HOME}/remotes/notes.git" rev-parse main)" ]
    run "${SCRIPT}" check
    [ "$status" -eq 0 ]
}

@test "attach keeps an existing .gitignore" {
    mkdir -p "${VAULT_HOME}/notes"
    echo 'mine' > "${VAULT_HOME}/notes/.gitignore"
    git init --quiet --bare "${TEST_HOME}/remotes/notes.git"
    run "${SCRIPT}" attach "${VAULT_HOME}/notes" --url "${TEST_HOME}/remotes/notes.git"
    [ "$status" -eq 0 ]
    [ "$(cat "${VAULT_HOME}/notes/.gitignore")" = mine ]
}

@test "attach refuses a vault inside another repo with exit 4" {
    make_repo "${TEST_HOME}/work/code"
    mkdir -p "${TEST_HOME}/work/code/vault"
    run "${SCRIPT}" attach "${TEST_HOME}/work/code/vault" --url "${TEST_HOME}/remotes/x.git"
    [ "$status" -eq 4 ]
}

@test "attach refuses to replace an origin that points elsewhere" {
    make_repo "${VAULT_HOME}/notes" "${TEST_HOME}/remotes/old.git"
    run "${SCRIPT}" attach "${VAULT_HOME}/notes" --url "${TEST_HOME}/remotes/new.git"
    [ "$status" -eq 1 ]
    [[ "$output" == *"already has origin"* ]]
    [ "$(git -C "${VAULT_HOME}/notes" remote get-url origin)" = "${TEST_HOME}/remotes/old.git" ]
}

@test "attach exits 1 and keeps the commit when the push fails" {
    mkdir -p "${VAULT_HOME}/notes"; echo x > "${VAULT_HOME}/notes/a.md"
    run "${SCRIPT}" attach "${VAULT_HOME}/notes" --url "${TEST_HOME}/remotes/missing.git"
    [ "$status" -eq 1 ]
    git -C "${VAULT_HOME}/notes" rev-parse -q --verify HEAD
}

@test "attach needs exactly one of --url or --create" {
    mkdir -p "${VAULT_HOME}/notes"
    run "${SCRIPT}" attach "${VAULT_HOME}/notes"
    [ "$status" -eq 2 ]
    run "${SCRIPT}" attach "${VAULT_HOME}/notes" --url a --create b/c
    [ "$status" -eq 2 ]
}

@test "attach --dry-run prints the git commands and changes nothing" {
    mkdir -p "${VAULT_HOME}/notes"; echo x > "${VAULT_HOME}/notes/a.md"
    run "${SCRIPT}" attach "${VAULT_HOME}/notes" --create me/vault.notes --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"[dry-run] git -C ${VAULT_HOME}/notes init"* ]]
    [[ "$output" == *"[dry-run] gh repo create me/vault.notes --private"* ]]
    [ ! -e "${VAULT_HOME}/notes/.git" ]
}
