#!/usr/bin/env bats
# Behaviour tests for bin/vault-unmerged.sh: which in-repo vault notes a removal would lose.

load "../helpers/setup.bash"

setup() {
    export VAULT_ROOT="${VAULT_ROOT:-/code}"
    BIN="${VAULT_ROOT}/bin/vault-unmerged.sh"
    unset VAULT_UNMERGED_BASES
    T="$BATS_TEST_TMPDIR"
    export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
    git init -q --bare -b main "$T/origin.git"
    git clone -q "$T/origin.git" "$T/repo" 2>/dev/null
    mkdir -p "$T/repo/vault" && echo base > "$T/repo/vault/_moc.md"
    git -C "$T/repo" add vault/_moc.md && git -C "$T/repo" commit -qm base && git -C "$T/repo" push -q origin main
    git -C "$T/repo" worktree add -q -b work "$T/wt"
}

@test "a clean worktree passes" {
    run "$BIN" "$T/wt"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "an uncommitted note is listed and fails" {
    echo note > "$T/wt/vault/note.md"
    run "$BIN" "$T/wt"
    [ "$status" -eq 1 ]
    [ "$output" = "uncommitted vault/note.md" ]
}

@test "an uncommitted edit to a tracked note fails" {
    echo changed > "$T/wt/vault/_moc.md"
    run "$BIN" "$T/wt"
    [ "$status" -eq 1 ]
    [[ "$output" == *"uncommitted vault/_moc.md"* ]]
}

@test "a file outside vault/ is not its business" {
    echo x > "$T/wt/code.py"
    run "$BIN" "$T/wt"
    [ "$status" -eq 0 ]
}

@test "a committed note on no base branch fails" {
    echo note > "$T/wt/vault/note.md"
    git -C "$T/wt" add vault/note.md && git -C "$T/wt" commit -qm note
    run "$BIN" "$T/wt"
    [ "$status" -eq 1 ]
    [ "$output" = "unmerged vault/note.md" ]
}

@test "a note merged into origin/main passes" {
    echo note > "$T/wt/vault/note.md"
    git -C "$T/wt" add vault/note.md && git -C "$T/wt" commit -qm note
    git -C "$T/wt" push -q origin work:main && git -C "$T/repo" fetch -q origin
    run "$BIN" "$T/wt"
    [ "$status" -eq 0 ]
}

@test "a squash-merged note passes because the content is on the base" {
    echo note > "$T/wt/vault/note.md"
    git -C "$T/wt" add vault/note.md && git -C "$T/wt" commit -qm note
    git -C "$T/repo" checkout -q main && cp "$T/wt/vault/note.md" "$T/repo/vault/note.md"
    git -C "$T/repo" add vault/note.md && git -C "$T/repo" commit -qm squash && git -C "$T/repo" push -q origin main
    run "$BIN" "$T/wt"
    [ "$status" -eq 0 ]
}

@test "--ref checks a branch that has no worktree" {
    echo note > "$T/wt/vault/note.md"
    git -C "$T/wt" add vault/note.md && git -C "$T/wt" commit -qm note
    run "$BIN" --ref work "$T/repo"
    [ "$status" -eq 1 ]
    [ "$output" = "unmerged vault/note.md" ]
}

@test "--pushed without a remote branch still fails and says why" {
    echo note > "$T/wt/vault/note.md"
    git -C "$T/wt" add vault/note.md && git -C "$T/wt" commit -qm note
    run "$BIN" --pushed "$T/wt"
    [ "$status" -eq 1 ]
    [[ "$output" == *"not-pushed: no remote branch holds"* ]]
}

@test "--pushed passes a pushed branch with an open pull request" {
    echo note > "$T/wt/vault/note.md"
    git -C "$T/wt" add vault/note.md && git -C "$T/wt" commit -qm note
    git -C "$T/wt" push -q -u origin work
    mkdir -p "$T/bin" && printf '#!/bin/sh\necho 1\n' > "$T/bin/gh" && chmod +x "$T/bin/gh"
    PATH="$T/bin:$PATH" run "$BIN" --pushed "$T/wt"
    [ "$status" -eq 0 ]
}

@test "--pushed with no open pull request fails" {
    echo note > "$T/wt/vault/note.md"
    git -C "$T/wt" add vault/note.md && git -C "$T/wt" commit -qm note
    git -C "$T/wt" push -q -u origin work
    mkdir -p "$T/bin" && printf '#!/bin/sh\necho 0\n' > "$T/bin/gh" && chmod +x "$T/bin/gh"
    PATH="$T/bin:$PATH" run "$BIN" --pushed "$T/wt"
    [ "$status" -eq 1 ]
    [[ "$output" == *"has no open pull request"* ]]
}

@test "--pushed never excuses an uncommitted note" {
    echo note > "$T/wt/vault/note.md"
    mkdir -p "$T/bin" && printf '#!/bin/sh\necho 1\n' > "$T/bin/gh" && chmod +x "$T/bin/gh"
    PATH="$T/bin:$PATH" run "$BIN" --pushed "$T/wt"
    [ "$status" -eq 1 ]
}

@test "a repo with no vault/ passes" {
    rm -rf "$T/wt/vault"
    git -C "$T/wt" rm -rq --cached vault && git -C "$T/wt" commit -qm drop
    run "$BIN" "$T/wt"
    [ "$status" -eq 0 ]
}

@test "a path that is not a git worktree is a usage error" {
    run "$BIN" "$T"
    [ "$status" -eq 2 ]
}
