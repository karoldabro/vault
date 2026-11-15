# Git fixtures for the delivery tests: a local bare origin and clones whose origin URL looks like a
# forge. bin/deliver.sh and bin/session-branch.sh read the raw remote.origin.url, so a clone keeps the
# forge URL and git maps it to the bare repo through url.<bare>.insteadOf.
#
# Callers set $W to a fresh temporary directory first. Every repo lives under it.

export GIT_CONFIG_NOSYSTEM=1

# git_id <dir>: give a repo an author, so commits never depend on the machine.
git_id() { git -C "$1" config user.email t@example.invalid; git -C "$1" config user.name t; }

# mk_origin <VAULT.md text>: $W/origin.git with `main` holding a.txt and VAULT.md, and $W/seed, a plain
# clone that pushes further commits into it.
mk_origin() {
    git init -q --bare -b main "$W/origin.git"
    git clone -q "$W/origin.git" "$W/seed" 2>/dev/null
    git_id "$W/seed"
    printf 'one\ntwo\nthree\n' > "$W/seed/a.txt"
    printf '%s\n' "$1" > "$W/seed/VAULT.md"
    git -C "$W/seed" add a.txt VAULT.md
    git -C "$W/seed" commit -qm init
    git -C "$W/seed" push -q origin main
}

# seed_commit <branch> <file> <text> <subject>: commit <text> as <file> on <branch> of the seed, cut from
# main when the branch is new, and push it to origin.
seed_commit() {
    if git -C "$W/seed" rev-parse -q --verify "refs/heads/$1" >/dev/null; then
        git -C "$W/seed" switch -q "$1"
    else
        git -C "$W/seed" switch -q -c "$1" main
    fi
    printf '%s\n' "$3" > "$W/seed/$2"
    git -C "$W/seed" add "$2"
    git -C "$W/seed" commit -qm "$4"
    git -C "$W/seed" push -q origin "refs/heads/$1:refs/heads/$1"
    git -C "$W/seed" switch -q main
}

# mk_clone <name> [<forge url>]: $W/<name>, a clone of origin whose origin URL is the forge URL.
mk_clone() {
    local url=${2:-https://github.com/o/r.git}
    git clone -q "$W/origin.git" "$W/$1" 2>/dev/null
    git_id "$W/$1"
    git -C "$W/$1" config "url.$W/origin.git.insteadOf" "$url"
    git -C "$W/$1" remote set-url origin "$url"
}
