#!/usr/bin/env bats
# Behaviour tests for bin/deliver.sh, lib/forge-pr.sh and lib/pr-config.sh against a local bare origin.
# Contract: the deliver, forge, token and pr-config rows of `## Decisions` in
# vault/plans/2026-11-15-1253-master-close-delivery.md; the cases are that plan's `.tests.md` dossier.
#
# Each case builds a bare origin with post-receive and pre-receive hooks that log and refuse pushes, and
# a clone whose origin URL reads as a forge URL mapped back to the bare repo with `insteadOf`. `gh`,
# `curl` and `qg` are stubs first on PATH; they log their arguments under $STUB and answer from files
# there, so a pull request a stub opened is found again on a rerun.

load "../helpers/setup.bash"

setup() {
    export VAULT_ROOT="${VAULT_ROOT:-/code}"
    D="${VAULT_ROOT}/bin/deliver.sh"
    T="$(mktemp -d)"
    export HOME="$T/home" XDG_STATE_HOME="$T/state" STUB="$T/stub" GIT_CONFIG_NOSYSTEM=1
    export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
    mkdir -p "$HOME" "$STUB/open" "$STUB/state" "$T/bin" "$T/qgbin"
    git config --global user.email t@t
    git config --global user.name t
    git config --global init.defaultBranch main
    git config --global advice.detachedHead false
    write_stubs
    export PATH="$T/bin:$PATH"
    O="$T/origin.git"; W="$T/work"; M="$T/v/plans/m.md"; P="$T/v/plans/p.md"
    mkdir -p "$T/v/plans"; git init -q "$T/v"
    printf -- '---\ntype: plan\nslug: S1\n---\n# p\n' > "$P"
    VM1=$'pr_base: main\npr_targets: develop=dev-{branch}\npr_protected: prod'
    VM3=$'pr_base: main\npr_targets: develop=dev-{branch}, staging=stg-{branch}, master=rel-{branch}\npr_protected: prod'
}

teardown() { rm -rf "$T"; }

write_stubs() {
    cat > "$T/bin/gh" <<'EOF'
#!/bin/bash
printf '%s\n' "$*" >> "$STUB/gh.log"
sub="$1 $2"
[ "$sub" != "auth status" ] || exit "${GH_AUTH_RC:-0}"
head="" base="" state="" title="" body=""
while [ $# -gt 0 ]; do
    case "$1" in --head) head=$2; shift ;; --base) base=$2; shift ;; --state) state=$2; shift ;;
        --title) title=$2; shift ;; --body-file) body=$2; shift ;; esac
    shift
done
key=$(printf '%s|%s' "$head" "$base" | md5sum | cut -c1-32)
case "$sub" in
    "pr list")
        [ ! -e "$STUB/fail-list-$base" ] || exit 1
        if [ "$state" = open ]; then [ ! -f "$STUB/open/$key" ] || cat "$STUB/open/$key"
        else [ ! -f "$STUB/state/$key" ] || cat "$STUB/state/$key"; fi ;;
    "pr create")
        [ ! -e "$STUB/fail-create" ] || exit 1
        n=$(( $(cat "$STUB/n" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$STUB/n"
        url="https://github.com/o/r/pull/$n"
        cp "$body" "$STUB/body.$n"; printf '%s' "$title" > "$STUB/title.$n"; printf '%s %s' "$head" "$base" > "$STUB/pr.$n"
        printf '%s\t%s\n' "$url" "$title" > "$STUB/open/$key"
        echo "$url" ;;
    *) exit 97 ;;
esac
exit 0
EOF
    cat > "$T/bin/curl" <<'EOF'
#!/bin/bash
n=$(( $(cat "$STUB/cn" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$STUB/cn"
printf '%s\n' "$@" > "$STUB/curl.args.$n"
cat > "$STUB/curl.stdin.$n"
# Real curl reads ~/.curlrc unless -q comes first; a trace-ascii line there would log the request.
if [ "${1:-}" != -q ] && [ -f "$HOME/.curlrc" ]; then
    tf=$(sed -n 's/^trace-ascii[ =]*//p' "$HOME/.curlrc")
    [ -z "$tf" ] || { printf '%s\n' "$*"; cat "$STUB/curl.stdin.$n"; } >> "$tf"
fi
[ ! -e "$STUB/bb-fail" ] || { printf '{"error":{}}\n500'; exit 0; }
post=0 data="" q="" prev=""
for a in "$@"; do
    case "$prev" in --data-binary) data=${a#@} ;; --data-urlencode) case "$a" in q=*) q=${a#q=} ;; esac ;; esac
    [ "$a" != POST ] || post=1
    prev=$a
done
touch "$STUB/bb-prs"
esc() { local v=${1//\\/\\\\}; printf '%s' "${v//\"/\\\"}"; }
if [ "$post" = 1 ]; then
    cp "$data" "$STUB/bb-body.$n"
    href="https://bitbucket.org/ws/repo/pull-requests/$n"
    jq -c --arg h "$href" '{title, state: "OPEN", draft, source, destination, links: {html: {href: $h}}}' "$data" >> "$STUB/bb-prs"
    printf '{"links":{"html":{"href":"%s"}}}\n201' "$href"; exit 0
fi
while IFS= read -r rec; do
    s=$(jq -r .source.branch.name <<<"$rec"); d=$(jq -r .destination.branch.name <<<"$rec")
    dr=$(jq -r '.draft // false' <<<"$rec"); st=$(jq -r .state <<<"$rec")
    pre="source.branch.name=\"$(esc "$s")\" AND destination.branch.name=\"$(esc "$d")\" AND draft=$dr"
    case "$q" in "$pre"|"$pre AND "*) ;; *) continue ;; esac
    case "$q" in *'state="OPEN"'*) [ "$st" = OPEN ] || continue ;; esac
    printf '{"values":[%s]}\n200' "$rec"; exit 0
done < "$STUB/bb-prs"
printf '{"values":[]}\n200'
EOF
    cat > "$T/qgbin/qg" <<'EOF'
#!/bin/bash
printf '%s|%s\n' "$PWD" "$*" >> "$STUB/qg.log"
exit "${QG_RC:-0}"
EOF
    chmod +x "$T/bin/gh" "$T/bin/curl" "$T/qgbin/qg"
}

# ---------------------------------------------------------------------------------------------- helpers

# absent <literal> <file> and lacks <literal> <text>: a bare `! grep` mid-test never fails it.
absent() { if grep -qF -- "$1" "$2"; then echo "unexpected text in $2: $1"; return 1; fi; }
lacks() { case "$2" in *"$1"*) echo "unexpected text: $1"; return 1 ;; esac; }
has() { case "$2" in *"$1"*) return 0 ;; esac; echo "missing text: $1"; echo "$2"; return 1; }
expect() { [ "$status" -eq "$1" ] || { echo "status $status, wanted $1"; echo "$output"; return 1; }; }
no_pushes() { [ ! -s "$STUB/pushes.log" ] || { echo "pushes:"; cat "$STUB/pushes.log"; return 1; }; }
no_qg_on() { if env PATH="$1" bash -c 'command -v qg' >/dev/null 2>&1; then echo "qg is on $1"; return 1; fi; }
pr_creates() { grep -c '^pr create' "$STUB/gh.log" 2>/dev/null || true; }
fkey() { printf '%s|%s' "$1" "$2" | md5sum | cut -c1-32; }
wt_of() { printf '%s/vault/deliver/work/%s/%s' "$XDG_STATE_HOME" "$1" "${2//\//__}"; }
last_line() { printf '%s' "${lines[${#lines[@]}-1]}"; }
sha12() { git -C "$W" rev-parse --short=12 "$1"; }

# mk_origin <VAULT.md text> <base> <origin url> <target>...: a bare origin holding a.txt and VAULT.md on
# <base> and on each target, and the clone $W on <base> whose origin reads as <origin url>.
mk_origin() {
    local vm=$1 base=$2 url=$3 t; shift 3
    rm -rf "$O" "$T/seed" "$W" "$XDG_STATE_HOME"
    git init -q --bare -b "$base" "$O"
    cat > "$O/hooks/post-receive" <<EOF
#!/bin/sh
cat >> "$STUB/pushes.log"
EOF
    cat > "$O/hooks/pre-receive" <<EOF
#!/bin/sh
while read -r o n r; do
    if [ -f "$STUB/refuse" ] && grep -qxF -e "\$r" -e ALL "$STUB/refuse"; then exit 1; fi
done
exit 0
EOF
    chmod +x "$O/hooks/post-receive" "$O/hooks/pre-receive"
    git clone -q "$O" "$T/seed" 2>/dev/null
    printf 'line1\nline2\n' > "$T/seed/a.txt"; printf '%s\n' "$vm" > "$T/seed/VAULT.md"
    git -C "$T/seed" add a.txt VAULT.md; git -C "$T/seed" commit -qm init
    git -C "$T/seed" push -q origin "HEAD:refs/heads/$base"
    for t in "$@"; do git -C "$T/seed" push -q origin "HEAD:refs/heads/$t"; done
    git clone -q "$O" "$W"
    git -C "$W" config url."$O".insteadOf "$url"
    git -C "$W" remote set-url origin "$url"
    : > "$STUB/pushes.log"; rm -f "$STUB/gh.log" "$STUB/n" "$STUB/cn" "$STUB"/refuse "$STUB"/fail-* "$STUB/bb-prs"
    rm -f "$STUB"/open/* "$STUB"/state/* "$STUB"/body.* "$STUB"/title.* "$STUB"/pr.* "$STUB"/curl.* "$STUB"/bb-body.*
}

# seed_commit <branch> <file> <text>: one commit on origin's <branch> that writes <file>.
seed_commit() {
    git -C "$T/seed" fetch -q origin
    git -C "$T/seed" checkout -q --detach "origin/$1"
    printf '%s\n' "$3" > "$T/seed/$2"; git -C "$T/seed" add "$2"; git -C "$T/seed" commit -qm "seed $1 $2"
    git -C "$T/seed" push -q origin "HEAD:refs/heads/$1"
    : > "$STUB/pushes.log"
}

# session <branch> [<file> <text>]: cut <branch> from $W's HEAD, commit b.txt (or <file>) on it, and pin
# the plan. Pinning fails on a malformed config, which the caller then asserts through deliver.sh.
session() {
    local f=${2:-b.txt} txt=${3:-b}
    git -C "$W" switch -q -c "$1"
    printf '%s\n' "$txt" > "$W/$f"; git -C "$W" add "$f"; git -C "$W" commit -qm "add b"
    "$D" "$W" --plan --record "$P" >/dev/null 2>&1 || true
}

deliver() { run "$D" "$W" --session "$P" "$@"; }

# bb_setup <token file text> [<config value>]: a Bitbucket token under ~/.keys and the config naming it.
bb_setup() {
    mkdir -p "$HOME/.keys" "$HOME/vault/_global"
    printf '%s\n' "${1:-tokGOOD123}" > "$HOME/.keys/bb"; chmod 600 "$HOME/.keys/bb"
    printf 'pr_token.bitbucket.org/ws: %s\n' "${2:-~/.keys/bb}" > "$HOME/vault/_global/config.md"
}

# three_targets: VM3 on origin with each target one commit ahead of main, and session S1-x on main.
three_targets() {
    mk_origin "$VM3" main https://github.com/o/r.git develop staging master
    seed_commit develop d.txt d; seed_commit staging s.txt s; seed_commit master m.txt m
    session S1-x
}

# ---------------------------------------------------------------------------------------------- tests

@test "MCD-T12: three targets get one branch each, cut from the target, the session merged in, three pushes and three pull requests" {
    three_targets
    tip=$(git -C "$W" rev-parse S1-x)
    deliver
    expect 0
    for pair in develop:dev-S1-x staging:stg-S1-x master:rel-S1-x; do
        t=${pair%%:*} n=${pair#*:}
        git -C "$O" merge-base --is-ancestor "refs/heads/$t" "refs/heads/$n"
        git -C "$O" merge-base --is-ancestor "$tip" "refs/heads/$n"
    done
    [ "$(git -C "$O" rev-parse refs/heads/S1-x)" = "$tip" ]
    [ "$(grep -c ' refs/heads/' "$STUB/pushes.log")" -eq 4 ]
    [ "$(pr_creates)" -eq 3 ]
    [ "$(cat "$STUB/pr.1")" = "dev-S1-x develop" ]
    [ "$(cat "$STUB/pr.2")" = "stg-S1-x staging" ]
    [ "$(cat "$STUB/pr.3")" = "rel-S1-x master" ]
    for i in 1 2 3; do grep -qF "Commit: $(sha12 S1-x)" "$STUB/body.$i"; done
    [ "$(cat "$STUB/title.2")" = "S1: add b (staging)" ]
    [ "$(last_line)" = "evidence: $(sha12 S1-x); branch: S1-x; develop https://github.com/o/r/pull/1; staging https://github.com/o/r/pull/2; master https://github.com/o/r/pull/3" ]
    [ -s "$STUB/gh.log" ]
    [ "$(grep -cvE '^(auth status|pr list|pr create) ' "$STUB/gh.log")" -eq 0 ]
}

@test "MCD-T13: the first parent of each delivered merge is the target tip and the second the session tip" {
    three_targets
    tip=$(git -C "$W" rev-parse S1-x)
    deliver
    expect 0
    for pair in develop:dev-S1-x staging:stg-S1-x master:rel-S1-x; do
        t=${pair%%:*} n=${pair#*:}
        [ "$(git -C "$O" rev-parse "refs/heads/$n^1")" = "$(git -C "$O" rev-parse "refs/heads/$t")" ]
        [ "$(git -C "$O" rev-parse "refs/heads/$n^2")" = "$tip" ]
    done
}

@test "MCD-T14: a name already on origin is merged into, and a leftover worktree of another branch or repo is refused" {
    mk_origin "$VM1" main https://github.com/o/r.git develop
    git -C "$T/seed" fetch -q origin
    git -C "$T/seed" checkout -q --detach origin/develop
    printf 'pre\n' > "$T/seed/pre.txt"; git -C "$T/seed" add pre.txt; git -C "$T/seed" commit -qm pre
    git -C "$T/seed" push -q origin HEAD:refs/heads/dev-S1-x
    old=$(git -C "$O" rev-parse refs/heads/dev-S1-x); : > "$STUB/pushes.log"
    session S1-x
    deliver
    expect 0
    [ "$(git -C "$O" rev-parse refs/heads/dev-S1-x^1)" = "$old" ]
    git -C "$O" merge-base --is-ancestor "$(git -C "$W" rev-parse S1-x)" refs/heads/dev-S1-x

    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    wt=$(wt_of develop dev-S1-x); mkdir -p "$(dirname "$wt")"
    git -C "$W" worktree add -q -b other "$wt" origin/develop
    deliver
    expect 1
    has "holds another repo or branch" "$output"
    [ "$(git -C "$wt" symbolic-ref --short HEAD)" = other ]

    git -C "$W" worktree remove --force "$wt"
    git clone -q "$O" "$wt"; git -C "$wt" switch -q -c dev-S1-x
    deliver
    expect 1
    has "holds another repo or branch" "$output"
}

@test "MCD-T15: an open pull request is found and reused, a rerun opens no second one, and Bitbucket finds a draft" {
    mk_origin $'pr_base: main\npr_targets: develop=dev-{branch}, staging=stg-{branch}' main https://github.com/o/r.git develop staging
    session S1-x
    printf 'https://github.com/o/r/pull/77\tS1: earlier\n' > "$STUB/open/$(fkey dev-S1-x develop)"
    deliver
    expect 0
    [ "$(pr_creates)" -eq 1 ]
    [ "$(cat "$STUB/pr.1")" = "stg-S1-x staging" ]
    first=$(last_line)
    [ "$first" = "evidence: $(sha12 S1-x); branch: S1-x; develop https://github.com/o/r/pull/77; staging https://github.com/o/r/pull/1" ]
    deliver
    expect 0
    [ "$(pr_creates)" -eq 1 ]
    [ "$(last_line)" = "$first" ]

    mk_origin "$VM1" main https://bitbucket.org/ws/repo.git develop
    bb_setup
    session S1-x
    printf '%s\n' '{"title":"S1: earlier","state":"OPEN","draft":true,"source":{"branch":{"name":"dev-S1-x"}},"destination":{"branch":{"name":"develop"}},"links":{"html":{"href":"https://bitbucket.org/ws/repo/pull-requests/9"}}}' > "$STUB/bb-prs"
    deliver
    expect 0
    [ -z "$(compgen -G "$STUB/bb-body.*" || true)" ]
    [ "$(last_line)" = "evidence: $(sha12 S1-x); branch: S1-x; develop https://bitbucket.org/ws/repo/pull-requests/9" ]
    cat "$STUB"/curl.args.* > "$T/all-args"
    grep -qF 'q=source.branch.name="dev-S1-x" AND destination.branch.name="develop" AND draft=false AND state="OPEN"' "$T/all-args"
    grep -qF 'q=source.branch.name="dev-S1-x" AND destination.branch.name="develop" AND draft=true AND state="OPEN"' "$T/all-args"
}

@test "MCD-T16: GitHub and Bitbucket get the title and description, and a GitLab origin is not supported" {
    printf -- '---\nslug: m\nhuman_plan: https://claude.ai/artifact/abc\n---\n# m\n\n## Sessions\n\n| id | repo | scope | command | status | depends | date | evidence |\n|----|------|-------|---------|--------|---------|------|----------|\n| S1 | work | deliver the thing | /v-work | doing | - | 2026-11-15 | - |\n' > "$M"
    printf -- '---\ntype: plan\nsession_of: %s#S1\n---\n# p\n' "$M" > "$P"
    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    deliver
    expect 0
    grep -qF -- "pr create --repo github.com/o/r --head dev-S1-x --base develop --title S1: add b (develop) --body-file" "$STUB/gh.log"
    [ "$(head -1 "$STUB/body.1")" = "deliver the thing" ]
    grep -qxF "Session plan: plans/p.md" "$STUB/body.1"
    grep -qxF "Commit: $(sha12 S1-x)" "$STUB/body.1"
    grep -qxF "Plan page: https://claude.ai/artifact/abc" "$STUB/body.1"
    absent "$T" "$STUB/body.1"

    mk_origin "$VM1" main https://bitbucket.org/ws/repo.git develop
    bb_setup
    session S1-x
    deliver
    expect 0
    body=$(compgen -G "$STUB/bb-body.*")
    [ "$(jq -r .title "$body")" = "S1: add b (develop)" ]
    [ "$(jq -r .source.branch.name "$body")" = dev-S1-x ]
    [ "$(jq -r .destination.branch.name "$body")" = develop ]
    [ "$(jq -r .draft "$body")" = false ]
    desc=$(jq -r .description "$body")
    grep -qxF "Session plan: plans/p.md" <<<"$desc"
    grep -qxF "deliver the thing" <<<"$desc"
    n=${body##*.}
    grep -qxF "https://api.bitbucket.org/2.0/repositories/ws/repo/pullrequests" "$STUB/curl.args.$n"
    grep -qxF 'header = "Authorization: Bearer tokGOOD123"' "$STUB/curl.stdin.$n"
    [ "$(last_line)" = "evidence: $(sha12 S1-x); branch: S1-x; develop https://bitbucket.org/ws/repo/pull-requests/$n" ]

    mk_origin "$VM1" main https://gitlab.com/g/r.git develop
    session S1-x
    deliver
    expect 1
    has "not supported" "$output"
    no_pushes
}

@test "MCD-T17: a conflict exits 3 naming file and worktree, --continue with an unmerged file exits 3 again, a refusing pre-commit exits 6 keeping the merge, and the last --continue lists all three pull requests" {
    mk_origin "$VM3" main https://github.com/o/r.git develop staging master
    seed_commit staging a.txt $'theirs\nline2'
    session S1-x a.txt $'ours\nline2'
    wt=$(wt_of staging stg-S1-x)
    deliver
    expect 3
    has "deliver: conflict staging $wt" "$output"
    has "deliver: conflict file a.txt" "$output"
    [ "$(pr_creates)" -eq 1 ]
    [ "$(cat "$STUB/pr.1")" = "dev-S1-x develop" ]

    deliver --continue staging
    expect 3
    has "deliver: conflict file a.txt" "$output"
    [ "$(pr_creates)" -eq 1 ]

    printf 'resolved\nline2\n' > "$wt/a.txt"; git -C "$wt" add a.txt
    printf '#!/bin/sh\nexit 1\n' > "$W/.git/hooks/pre-commit"; chmod +x "$W/.git/hooks/pre-commit"
    deliver --continue staging
    expect 6
    git -C "$wt" rev-parse -q --verify MERGE_HEAD
    [ -z "$(git -C "$wt" ls-files -u)" ]
    [ "$(git -C "$wt" show :a.txt)" = "$(printf 'resolved\nline2')" ]

    rm "$W/.git/hooks/pre-commit"
    deliver --continue staging
    expect 0
    [ "$(pr_creates)" -eq 3 ]
    [ "$(git -C "$O" show refs/heads/stg-S1-x:a.txt)" = "$(printf 'resolved\nline2')" ]
    git -C "$O" merge-base --is-ancestor "$(git -C "$W" rev-parse S1-x)" refs/heads/stg-S1-x
    [ "$(last_line)" = "evidence: $(sha12 S1-x); branch: S1-x; develop https://github.com/o/r/pull/1; staging https://github.com/o/r/pull/2; master https://github.com/o/r/pull/3" ]
}

@test "MCD-T17: --continue pushes without force, so a commit pushed to the derived branch meanwhile stays on origin and the push exits 4" {
    mk_origin "$VM1" main https://github.com/o/r.git develop
    seed_commit develop a.txt $'theirs\nline2'
    session S1-x a.txt $'ours\nline2'
    wt=$(wt_of develop dev-S1-x)
    deliver
    expect 3
    git -C "$T/seed" fetch -q origin; git -C "$T/seed" checkout -q --detach origin/develop
    printf 'other\n' > "$T/seed/o.txt"; git -C "$T/seed" add o.txt; git -C "$T/seed" commit -qm other
    git -C "$T/seed" push -q origin HEAD:refs/heads/dev-S1-x
    other=$(git -C "$T/seed" rev-parse HEAD)
    printf 'resolved\nline2\n' > "$wt/a.txt"; git -C "$wt" add a.txt
    deliver --continue develop
    expect 4
    has "push refused: dev-S1-x" "$output"
    [ "$(git -C "$O" rev-parse refs/heads/dev-S1-x)" = "$other" ]
}

@test "MCD-T17: --continue names a target or exits 1, and --continue <target> --draft opens only that target's pull request as a draft on GitHub and Bitbucket" {
    mk_origin "$VM3" main https://github.com/o/r.git develop staging master
    seed_commit staging a.txt $'theirs\nline2'
    session S1-x a.txt $'ours\nline2'
    wt=$(wt_of staging stg-S1-x)
    deliver
    expect 3
    : > "$STUB/pushes.log"
    deliver --continue nosuch
    expect 1
    has "--continue names nosuch, which is no target" "$output"
    no_pushes

    printf 'resolved\nline2\n' > "$wt/a.txt"; git -C "$wt" add a.txt
    deliver --continue staging --draft
    expect 0
    grep '^pr create' "$STUB/gh.log" > "$T/creates"
    [ "$(wc -l < "$T/creates")" -eq 3 ]
    [ "$(grep -c -- '--draft' "$T/creates")" -eq 1 ]
    grep -qE -- '--base staging .* --draft$' "$T/creates"

    mk_origin $'pr_base: main\npr_targets: develop=dev-{branch}, staging=stg-{branch}' main https://bitbucket.org/ws/repo.git develop staging
    bb_setup
    seed_commit staging a.txt $'theirs\nline2'
    session S1-x a.txt $'ours\nline2'
    wt=$(wt_of staging stg-S1-x)
    deliver
    expect 3
    printf 'resolved\nline2\n' > "$wt/a.txt"; git -C "$wt" add a.txt
    deliver --continue staging --draft
    expect 0
    drafts=$(for f in "$STUB"/bb-body.*; do printf '%s %s\n' "$(jq -r .destination.branch.name "$f")" "$(jq -r .draft "$f")"; done | sort)
    [ "$drafts" = $'develop false\nstaging true' ]
}

@test "MCD-T18: every config row of the dossier, and --plan without --record touches nothing" {
    # No pr_targets: the sha alone, no push.
    mk_origin $'pr_base: main' main https://github.com/o/r.git
    session S1-x
    deliver
    expect 0
    [ "$output" = "evidence: $(sha12 S1-x)" ]
    no_pushes

    # A pattern without {branch} is refused.
    mk_origin $'pr_base: main\npr_targets: develop=dev' main https://github.com/o/r.git develop
    session S1-x
    deliver
    expect 1
    has "pr_targets pattern 'dev' has no {branch}" "$output"
    no_pushes

    # A target absent on origin.
    mk_origin $'pr_base: main\npr_targets: develop=dev-{branch}, staging=stg-{branch}' main https://github.com/o/r.git develop
    session S1-x
    deliver
    expect 1
    has "target staging is not on origin" "$output"
    no_pushes

    # The session branch's VAULT.md lacks the keys origin's HEAD holds: origin's keys are used.
    mk_origin "$VM1" main https://github.com/o/r.git develop
    git -C "$W" switch -q -c S1-x
    printf 'dod_profile: code\n' > "$W/VAULT.md"; git -C "$W" commit -qam "drop keys"
    "$D" "$W" --plan --record "$P" >/dev/null
    deliver
    expect 0
    git -C "$O" merge-base --is-ancestor "$(git -C "$W" rev-parse S1-x)" refs/heads/dev-S1-x

    # Origin's pr_base differs from origin's HEAD.
    mk_origin $'pr_base: develop\npr_targets: staging=stg-{branch}' main https://github.com/o/r.git develop staging
    session S1-x
    deliver
    expect 1
    has "pr_base develop differs from origin's default branch main" "$output"
    no_pushes

    # A session-branch commit empties pr_protected on prod, a name only pr_protected guards: origin's keys still hold.
    mk_origin "$VM1" main https://github.com/o/r.git develop
    git -C "$W" switch -q -c prod
    printf 'pr_base: main\npr_targets: develop=dev-{branch}\npr_protected:\n' > "$W/VAULT.md"; git -C "$W" commit -qam "unprotect"
    "$D" "$W" --plan --record "$P" >/dev/null
    deliver
    expect 1
    has "the session branch prod is protected" "$output"
    no_pushes

    # A pinned pr_setup_command that differs from origin's is refused.
    mk_origin $'pr_base: main\npr_targets: develop=dev-{branch}\npr_setup_command: true' main https://github.com/o/r.git develop
    session S1-x
    seed_commit main VAULT.md $'pr_base: main\npr_targets: develop=dev-{branch}\npr_setup_command: make setup'
    deliver
    expect 1
    has "config: the session plan's pinned keys differ" "$output"
    no_pushes

    # A pinned copy that differs only in spacing is accepted; a real difference is refused.
    mk_origin $'pr_base: main\npr_targets: develop=dev-{branch}, staging=stg-{branch}\npr_protected: prod' main https://github.com/o/r.git develop staging
    session S1-x
    sed -i 's/^pr_protected: .*/pr_protected: prod, qa/' "$P"
    deliver
    expect 1
    has "config: the session plan's pinned keys differ" "$output"
    no_pushes
    sed -i -e 's/^pr_protected: .*/pr_protected:   prod/' -e 's/^pr_targets: .*/pr_targets: develop=dev-{branch} ,   staging=stg-{branch}/' "$P"
    deliver
    expect 0

    # A session plan with no pinned keys.
    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    printf -- '---\ntype: plan\nslug: S1\n---\n# p\n' > "$P"
    deliver
    expect 1
    has "config (unpinned)" "$output"
    no_pushes

    # A clone without refs/remotes/origin/HEAD reads the base through ls-remote.
    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    git -C "$W" remote set-head origin -d
    deliver
    expect 0
    git -C "$O" rev-parse -q --verify refs/heads/dev-S1-x

    # Origin unreachable.
    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    mv "$O" "$O.gone"
    deliver
    expect 7
    mv "$O.gone" "$O"

    # --plan without --record pins nothing and changes nothing.
    mk_origin "$VM1" main https://github.com/o/r.git develop
    git -C "$W" switch -q -c S1-x
    before=$(git -C "$W" for-each-ref; git -C "$W" status --porcelain; git -C "$O" for-each-ref; cksum < "$P")
    run "$D" "$W" --plan
    expect 0
    has "deliver: unpinned" "$output"
    has "Impact: the close pushes S1-x and opens pull requests into develop" "$output"
    [ "$(git -C "$W" for-each-ref; git -C "$W" status --porcelain; git -C "$O" for-each-ref; cksum < "$P")" = "$before" ]
    [ ! -e "$XDG_STATE_HOME" ]
    absent "pr " "$STUB/gh.log"
    no_pushes
}

@test "MCD-T19: a refused push or a refusing forge exits 4" {
    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    touch "$STUB/fail-list-develop"
    deliver
    expect 4
    has "could not be read for develop" "$output"
    no_pushes
    rm "$STUB/fail-list-develop"

    echo ALL > "$STUB/refuse"
    deliver
    expect 4
    has "push refused: S1-x" "$output"
    no_pushes
    rm "$STUB/refuse"

    touch "$STUB/fail-create"
    deliver
    expect 4
    has "the forge refused the pull request into develop" "$output"
}

@test "MCD-T20: every token refusal exits 2 with no request and no push, and a good token never reaches output or a curl trace" {
    mk_origin "$VM1" main https://bitbucket.org/ws/repo.git develop
    bb_setup
    session S1-x
    mkdir -p "$HOME/other" "$HOME/.keys2"
    printf 'tokOUT1\n' > "$HOME/other/bb"; chmod 600 "$HOME/other/bb"
    printf 'tokSIB2\n' > "$HOME/.keys2/bb"; chmod 600 "$HOME/.keys2/bb"
    refused() { # refused <secret> <env assignment>...
        local secret=$1; shift
        run env "$@" "$D" "$W" --session "$P"
        expect 2 || return 1
        lacks "$secret" "$output" || return 1
        [ ! -e "$STUB/cn" ] || { echo "curl was called"; return 1; }
        no_pushes
    }

    bb_setup tokGOOD123 "$HOME/other/bb";  refused tokOUT1
    bb_setup tokGOOD123 "~/.keys2/bb";     refused tokSIB2
    ln -s "$HOME/other/bb" "$HOME/.keys/link"
    bb_setup tokGOOD123 "~/.keys/link";    refused tokOUT1
    bb_setup tokGOOD123;                   refused tokGOOD123 HOME=
    refused tokGOOD123 HOME=/
    chmod 644 "$HOME/.keys/bb";            refused tokGOOD123
    bb_setup 'tok"bad';                    refused 'tok"bad'
    bb_setup 'tok\bad';                    refused 'tok\bad'
    bb_setup $'tokA\ntokB';                refused tokA

    bb_setup
    printf 'pr_token.git.acme.com/ws: ~/.keys/bb\n' >> "$HOME/vault/_global/config.md"
    git -C "$W" config --add url."$O".insteadOf https://git.acme.com/ws/repo.git
    git -C "$W" remote set-url origin https://git.acme.com/ws/repo.git
    refused tokGOOD123 VCR_HOST_MAP=git.acme.com=bitbucket-cloud
    git -C "$W" remote set-url origin https://bitbucket.org/ws/repo.git

    printf 'trace-ascii = %s\n' "$T/trace" > "$HOME/.curlrc"
    run bash -x "$D" "$W" --session "$P"
    expect 0
    lacks tokGOOD123 "$output"
    [ ! -e "$T/trace" ] || absent tokGOOD123 "$T/trace"
    grep -qF tokGOOD123 "$STUB/curl.stdin.1"

    rm -f "$HOME/.curlrc"; chmod 400 "$HOME/.keys/bb"
    deliver
    expect 0
}

@test "MCD-T24: a {branch} pattern pushes the session branch unchanged from another worktree, opens one pull request and leaves the caller's HEAD alone" {
    mk_origin $'pr_base: main\npr_targets: develop={branch}' main https://github.com/o/r.git develop
    git -C "$W" worktree add -q -b S1-x "$T/wt2" origin/main
    printf 'b\n' > "$T/wt2/b.txt"; git -C "$T/wt2" add b.txt; git -C "$T/wt2" commit -qm "add b"
    "$D" "$W" --plan --record "$P" >/dev/null
    head=$(git -C "$W" rev-parse HEAD)
    run "$D" "$W" S1-x --session "$P"
    expect 0
    [ "$(git -C "$O" rev-parse refs/heads/S1-x)" = "$(git -C "$W" rev-parse S1-x)" ]
    [ "$(pr_creates)" -eq 1 ]
    [ "$(cat "$STUB/pr.1")" = "S1-x develop" ]
    [ "$(grep -c ' refs/heads/' "$STUB/pushes.log")" -eq 1 ]
    [ "$(git -C "$W" symbolic-ref --short HEAD)" = main ]
    [ "$(git -C "$W" rev-parse HEAD)" = "$head" ]
    [ ! -e "$XDG_STATE_HOME/vault/deliver" ]
    [ "$(last_line)" = "evidence: $(sha12 S1-x); branch: S1-x; develop https://github.com/o/r/pull/1" ]
}

@test "MCD-T25: every protected and fixed-name case exits 1 with zero pushes, and main is an ordinary name where the base is trunk" {
    # The session branch is the base, with main={branch}.
    mk_origin $'pr_base: main\npr_targets: main={branch}' main https://github.com/o/r.git
    printf 'b\n' > "$W/b.txt"; git -C "$W" add b.txt; git -C "$W" commit -qm "add b"
    "$D" "$W" --plan --record "$P" >/dev/null
    deliver
    expect 1
    no_pushes

    # A pattern starting with + or holding :.
    for pat in '+{branch}' '{branch}:master'; do
        mk_origin "pr_base: main"$'\n'"pr_targets: develop=$pat" main https://github.com/o/r.git develop master
        session S1-x
        deliver
        expect 1
        no_pushes
    done

    # The session branch is named as a target.
    mk_origin "$VM1" main https://github.com/o/r.git develop
    session develop
    run "$D" "$W" develop --session "$P"
    expect 1
    no_pushes

    # A resolved name equals a target: staging=dev{branch} on branch elop is develop.
    mk_origin $'pr_base: main\npr_targets: develop={branch}, staging=dev{branch}' main https://github.com/o/r.git develop staging
    session elop
    deliver
    expect 1
    has "resolves to the protected name develop" "$output"
    no_pushes

    # No fixed names: base trunk, only target qa, pr_protected prod.
    mk_origin $'pr_base: trunk\npr_targets: qa=qa-{branch}\npr_protected: prod' trunk https://github.com/o/r.git qa
    printf 'b\n' > "$W/b.txt"; git -C "$W" add b.txt; git -C "$W" commit -qm "add b"
    "$D" "$W" --plan --record "$P" >/dev/null
    run "$D" "$W" trunk --session "$P"
    expect 1
    no_pushes
    for name in qa prod; do
        git -C "$W" switch -q -c "$name" origin/trunk
        printf '%s\n' "$name" > "$W/c.txt"; git -C "$W" add c.txt; git -C "$W" commit -qm "add c"
        run "$D" "$W" "$name" --session "$P"
        expect 1
        has "is protected" "$output"
        no_pushes
    done
    git -C "$W" switch -q -c main origin/trunk
    printf 'm\n' > "$W/c.txt"; git -C "$W" add c.txt; git -C "$W" commit -qm "add c"
    run "$D" "$W" main --session "$P"
    expect 0
    [ "$(git -C "$O" rev-parse refs/heads/main)" = "$(git -C "$W" rev-parse main)" ]
    git -C "$O" merge-base --is-ancestor "$(git -C "$W" rev-parse main)" refs/heads/qa-main
}

@test "MCD-T26: a vault-guard pre-push runs qg per branch or exits 5 without it, a refusing pre-merge-commit exits 6 with the merge aborted, and an untracked file blocking the merge exits 6 naming it" {
    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    printf '#!/bin/sh\n# vault-guard-start\nexit 0\n' > "$W/.git/hooks/pre-push"; chmod +x "$W/.git/hooks/pre-push"
    run env PATH="$T/qgbin:$PATH" "$D" "$W" --session "$P"
    expect 0
    grep -qF "run push --ref refs/heads/S1-x" "$STUB/qg.log"
    grep -qF "run push --ref refs/heads/dev-S1-x" "$STUB/qg.log"
    [ "$(wc -l < "$STUB/qg.log")" -eq 2 ]

    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    printf '#!/bin/sh\n# vault-guard-start\nexit 0\n' > "$W/.git/hooks/pre-push"; chmod +x "$W/.git/hooks/pre-push"
    run env PATH="$T/qgbin:$PATH" QG_RC=1 "$D" "$W" --session "$P"
    expect 4
    has "qg run push refused S1-x" "$output"
    no_pushes

    # The bare PATH still finds git and jq but cannot hold a host qg.
    env PATH="$T/bin:/usr/bin:/bin" bash -c 'command -v git && command -v jq' >/dev/null
    no_qg_on "$T/bin:/usr/bin:/bin"
    run env PATH="$T/bin:/usr/bin:/bin" "$D" "$W" --session "$P"
    expect 5
    has "qg run push --ref refs/heads/S1-x" "$output"
    no_pushes

    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    printf '#!/bin/sh\nexit 1\n' > "$W/.git/hooks/pre-merge-commit"; chmod +x "$W/.git/hooks/pre-merge-commit"
    deliver
    expect 6
    has "a merge hook refused the merge" "$output"
    wt=$(wt_of develop dev-S1-x)
    run git -C "$wt" rev-parse -q --verify MERGE_HEAD
    [ "$status" -ne 0 ]
    [ -z "$(git -C "$wt" ls-files -u)" ]

    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    mkdir -p "$(dirname "$wt")"
    git -C "$W" worktree add -q -b dev-S1-x "$wt" origin/develop
    printf 'other\n' > "$wt/b.txt"
    deliver
    expect 6
    has "b.txt" "$output"
    [ "$(cat "$wt/b.txt")" = other ]
}

@test "MCD-T26: pr_setup_command runs in the worktree before the merge when a pre-merge-commit hook exists, and not without one" {
    vm=$'pr_base: main\npr_targets: develop=dev-{branch}\npr_setup_command: touch .setup-ran'
    mk_origin "$vm" main https://github.com/o/r.git develop
    session S1-x
    printf '#!/bin/sh\nif [ -e .setup-ran ]; then echo yes; else echo no; fi >> "%s"\nexit 0\n' "$STUB/hook.log" > "$W/.git/hooks/pre-merge-commit"
    chmod +x "$W/.git/hooks/pre-merge-commit"
    deliver
    expect 0
    [ "$(cat "$STUB/hook.log")" = yes ]
    git -C "$O" merge-base --is-ancestor "$(git -C "$W" rev-parse S1-x)" refs/heads/dev-S1-x

    # Without the hook: the push of the derived branch is refused, so its worktree stays to be read.
    mk_origin "$vm" main https://github.com/o/r.git develop
    session S1-x
    echo refs/heads/dev-S1-x > "$STUB/refuse"
    deliver
    expect 4
    wt=$(wt_of develop dev-S1-x)
    git -C "$wt" merge-base --is-ancestor "$(git -C "$W" rev-parse S1-x)" HEAD
    [ ! -e "$wt/.setup-ran" ]
}

@test "MCD-T27: a target 30 commits behind the base with pr_drift_warn 20 gets the drift line printed and in its description" {
    mk_origin $'pr_base: main\npr_targets: develop=dev-{branch}, staging=stg-{branch}\npr_drift_warn: 20' main https://github.com/o/r.git develop staging
    git -C "$T/seed" fetch -q origin; git -C "$T/seed" checkout -q --detach origin/main
    for i in $(seq 1 30); do printf '%s\n' "$i" > "$T/seed/n.txt"; git -C "$T/seed" add n.txt; git -C "$T/seed" commit -qm "n $i"; done
    git -C "$T/seed" push -q origin HEAD:refs/heads/main HEAD:refs/heads/staging
    : > "$STUB/pushes.log"
    git -C "$W" pull -q --ff-only
    session S1-x
    deliver
    expect 0
    has "deliver: develop carries 30 commits from main" "$output"
    has "deliver: staging carries 0 commits from main" "$output"
    [ "$(cat "$STUB/pr.1")" = "dev-S1-x develop" ]
    grep -qxF "This pull request carries 30 commits from main." "$STUB/body.1"
    absent "carries" "$STUB/body.2"

    # Exactly pr_drift_warn commits behind: printed, but no line in the description.
    mk_origin $'pr_base: main\npr_targets: develop=dev-{branch}\npr_drift_warn: 20' main https://github.com/o/r.git develop
    git -C "$T/seed" fetch -q origin; git -C "$T/seed" checkout -q --detach origin/main
    for i in $(seq 1 20); do printf '%s\n' "$i" > "$T/seed/n.txt"; git -C "$T/seed" add n.txt; git -C "$T/seed" commit -qm "n $i"; done
    git -C "$T/seed" push -q origin HEAD:refs/heads/main
    git -C "$W" pull -q --ff-only
    session S1-x
    deliver
    expect 0
    has "deliver: develop carries 20 commits from main" "$output"
    absent "carries" "$STUB/body.1"
}

@test "MCD-T28: an empty or / HOME or XDG_STATE_HOME is refused before any push, and a delivered worktree is removed by git worktree remove" {
    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    for e in HOME= HOME=/ XDG_STATE_HOME=/; do
        run env "$e" "$D" "$W" --session "$P"
        expect 1
        no_pushes
    done
    has "XDG_STATE_HOME is /" "$output"

    deliver
    expect 0
    wt=$(wt_of develop dev-S1-x)
    [ ! -e "$wt" ]
    [ -d "$(dirname "$wt")" ]
    [ "$(git -C "$W" worktree list --porcelain | grep -c '^worktree ')" -eq 1 ]
}

@test "MCD-T30: --where reads landing from git and the forge, prints unknown when the forge is unreadable, and pushes nothing" {
    mk_origin "$VM3" main https://github.com/o/r.git develop staging master
    session S1-x
    git -C "$W" push -q origin S1-x
    git -C "$T/seed" fetch -q origin
    git -C "$T/seed" checkout -q --detach origin/develop
    git -C "$T/seed" merge -q --no-ff --no-edit origin/S1-x; git -C "$T/seed" push -q origin HEAD:refs/heads/develop
    git -C "$T/seed" checkout -q --detach origin/staging
    git -C "$T/seed" merge -q --squash origin/S1-x; git -C "$T/seed" commit -qm squash; git -C "$T/seed" push -q origin HEAD:refs/heads/staging
    touch "$STUB/fail-list-master"
    printf -- '---\nslug: m\n---\n# m\n\n## Sessions\n\n| id | repo | scope | command | status | depends | date | evidence |\n|----|------|-------|---------|--------|---------|------|----------|\n| S1 | work | x | /v-work | done | - | 2026-11-15 | evidence: %s; branch: S1-x; develop https://github.com/o/r/pull/1 |\n' "$(sha12 S1-x)" > "$M"
    : > "$STUB/pushes.log"

    run "$D" "$W" --where "$M#S1"
    expect 0
    [ "$output" = $'deployed: develop yes\ndeployed: staging no\ndeployed: master unknown' ]
    printf 'MERGED\n' > "$STUB/state/$(fkey stg-S1-x staging)"
    run "$D" "$W" --where "$M#S1"
    expect 0
    [ "$output" = $'deployed: develop yes\ndeployed: staging yes\ndeployed: master unknown' ]
    no_pushes

    # An evidence sha the repo does not hold: unknown for every target, never no.
    rm -f "$STUB/fail-list-master" "$STUB/state/$(fkey stg-S1-x staging)"
    sed -i 's/evidence: [0-9a-f]*;/evidence: 000000000000;/' "$M"
    run "$D" "$W" --where "$M#S1"
    expect 0
    [ "$output" = $'deployed: develop unknown\ndeployed: staging unknown\ndeployed: master unknown' ]
    no_pushes

    mk_origin $'dod_profile: code' main https://github.com/o/r.git
    printf 'c\n' > "$W/c.txt"; git -C "$W" add c.txt; git -C "$W" commit -qm c; git -C "$W" push -q origin main
    printf -- '---\nslug: m\n---\n# m\n\n## Sessions\n\n| id | repo | scope | command | status | depends | date | evidence |\n|----|------|-------|---------|--------|---------|------|----------|\n| S1 | work | x | /v-work | done | - | 2026-11-15 | evidence: %s |\n' "$(sha12 main)" > "$M"
    : > "$STUB/pushes.log"
    run "$D" "$W" --where "$M#S1"
    expect 0
    [ "$output" = "deployed: main yes" ]
    no_pushes
}

@test "MCD-T32: reruns realign a leftover branch from origin, repeat the conflict list, prefer origin's branch over a stale local one, and never exit 128 or 255" {
    # After exit 4: the local branch is left and absent on origin.
    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    echo refs/heads/dev-S1-x > "$STUB/refuse"
    deliver
    expect 4
    git -C "$W" rev-parse -q --verify refs/heads/dev-S1-x
    run git -C "$O" rev-parse -q --verify refs/heads/dev-S1-x
    [ "$status" -ne 0 ]
    wt=$(wt_of develop dev-S1-x)
    printf 'stray\n' > "$wt/stray.txt"; git -C "$wt" add stray.txt; git -C "$wt" commit -qm stray
    stray=$(git -C "$wt" rev-parse HEAD)
    git -C "$W" worktree remove --force "$wt"
    rm "$STUB/refuse"
    deliver
    expect 0
    git -C "$O" merge-base --is-ancestor "$(git -C "$W" rev-parse S1-x)" refs/heads/dev-S1-x
    run git -C "$O" cat-file -e "$stray^{commit}"
    [ "$status" -ne 0 ]

    # After exit 3 without --continue: exit 3 with the same file list.
    mk_origin "$VM1" main https://github.com/o/r.git develop
    seed_commit develop a.txt $'theirs\nline2'
    session S1-x a.txt $'ours\nline2'
    deliver
    expect 3
    files1=$(grep 'conflict' <<<"$output")
    deliver
    expect 3
    [ "$(grep 'conflict' <<<"$output")" = "$files1" ]
    has "deliver: conflict file a.txt" "$files1"

    # A stale local branch behind origin: origin's branch is used.
    mk_origin "$VM1" main https://github.com/o/r.git develop
    git -C "$T/seed" fetch -q origin; git -C "$T/seed" checkout -q --detach origin/develop
    printf 'x\n' > "$T/seed/x.txt"; git -C "$T/seed" add x.txt; git -C "$T/seed" commit -qm x
    git -C "$T/seed" push -q origin HEAD:refs/heads/dev-S1-x
    x=$(git -C "$T/seed" rev-parse HEAD); : > "$STUB/pushes.log"
    git -C "$W" fetch -q origin
    git -C "$W" branch dev-S1-x origin/develop
    session S1-x
    deliver
    expect 0
    [ "$(git -C "$O" rev-parse refs/heads/dev-S1-x^1)" = "$x" ]
    git -C "$O" merge-base --is-ancestor "$(git -C "$W" rev-parse S1-x)" refs/heads/dev-S1-x
}

@test "MCD-T33: a refusing merge hook exits 6 and a conflict exits 3, and --continue concludes the merge with both parents" {
    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    printf '#!/bin/sh\nexit 1\n' > "$W/.git/hooks/pre-merge-commit"; chmod +x "$W/.git/hooks/pre-merge-commit"
    deliver
    expect 6
    lacks "conflict" "$output"

    mk_origin "$VM1" main https://github.com/o/r.git develop
    seed_commit develop a.txt $'theirs\nline2'
    session S1-x a.txt $'ours\nline2'
    wt=$(wt_of develop dev-S1-x)
    deliver
    expect 3
    has "deliver: conflict develop $wt" "$output"
    lacks "hook" "$output"
    printf 'resolved\nline2\n' > "$wt/a.txt"; git -C "$wt" add a.txt
    deliver --continue develop
    expect 0
    [ "$(git -C "$O" rev-parse refs/heads/dev-S1-x^1)" = "$(git -C "$O" rev-parse refs/heads/develop)" ]
    [ "$(git -C "$O" rev-parse refs/heads/dev-S1-x^2)" = "$(git -C "$W" rev-parse S1-x)" ]
    [ "$(git -C "$O" show refs/heads/dev-S1-x:a.txt)" = "$(printf 'resolved\nline2')" ]
}

@test "MCD-T34: pr_config_read takes the base from origin's HEAD or ls-remote, refuses a differing pr_base with 1 and an unreachable origin with 7, and pinned keys compare parsed" {
    mk_origin "$VM1" main https://github.com/o/r.git develop
    git -C "$T/seed" fetch -q origin; git -C "$T/seed" checkout -q --detach origin/main
    printf 'pr_base: trunk\npr_targets: qa=qa-{branch}\n' > "$T/seed/VAULT.md"; git -C "$T/seed" commit -qam trunk
    git -C "$T/seed" push -q origin HEAD:refs/heads/trunk
    git -C "$W" switch -q -c feature
    printf 'pr_base: feature\npr_targets: x=x-{branch}\n' > "$W/VAULT.md"; git -C "$W" commit -qam local
    read_cfg() {
        run bash -c '. "$1/bin/gate.sh"; rc=0; pr_config_read "$2" || rc=$?; echo "rc=$rc head=${PR_HEAD:-} base=$PR_BASE targets=$PR_TARGETS"' _ "$VAULT_ROOT" "$W"
    }
    read_cfg
    [ "${lines[${#lines[@]}-1]}" = "rc=0 head=main base=main targets=develop=dev-{branch}" ]
    git -C "$O" symbolic-ref HEAD refs/heads/trunk
    git -C "$W" remote set-head origin -d
    read_cfg
    [ "${lines[${#lines[@]}-1]}" = "rc=0 head=trunk base=trunk targets=qa=qa-{branch}" ]

    git -C "$T/seed" fetch -q origin; git -C "$T/seed" checkout -q --detach origin/trunk
    printf 'pr_base: main\npr_targets: qa=qa-{branch}\n' > "$T/seed/VAULT.md"; git -C "$T/seed" commit -qam differ
    git -C "$T/seed" push -q origin HEAD:refs/heads/trunk
    read_cfg
    [[ "${lines[${#lines[@]}-1]}" == "rc=1 "* ]]

    mv "$O" "$O.gone"
    read_cfg
    [[ "${lines[${#lines[@]}-1]}" == "rc=7 "* ]]
    mv "$O.gone" "$O"

    printf 'pr_base: trunk\npr_targets: qa=qa-{branch}\npr_drift_warn: abc\n' > "$T/seed/VAULT.md"; git -C "$T/seed" commit -qam abc
    git -C "$T/seed" push -q origin HEAD:refs/heads/trunk
    read_cfg
    [[ "${lines[${#lines[@]}-1]}" == "rc=1 "* ]]
    has "pr_drift_warn 'abc' is not a whole number" "$output"

    run bash -c '. "$1/bin/gate.sh"
        a=$(pr_pin_line main "develop=dev-{branch},  staging=stg-{branch}" "a, b")
        b=$(pr_pin_line main "staging=stg-{branch} ,develop=dev-{branch}" "b,a")
        c=$(pr_pin_line main "develop=dev-{branch}" "a, b")
        [ "$a" = "$b" ] && [ "$a" != "$c" ] && echo same' _ "$VAULT_ROOT"
    [ "$output" = same ]
}

@test "MCD-T35: hostile branch names and subjects stay data, a collision exits 1 with no merge, and every gh call names --repo" {
    mk_origin "$VM1" main https://github.com/o/r.git develop
    session S1-x
    printf 'https://github.com/o/r/pull/5\tS9: another session\n' > "$STUB/open/$(fkey dev-S1-x develop)"
    deliver
    expect 1
    has "collision" "$output"
    no_pushes
    [ ! -e "$(wt_of develop dev-S1-x)" ]
    printf 'https://github.com/o/r/pull/6\tS10: other\n' > "$STUB/open/$(fkey dev-S1-x develop)"
    deliver
    expect 1
    has "collision" "$output"
    no_pushes
    rm "$STUB/open/$(fkey dev-S1-x develop)"
    deliver
    expect 0
    grep '^pr ' "$STUB/gh.log" > "$T/pr-calls"
    [ "$(wc -l < "$T/pr-calls")" -ge 3 ]
    [ "$(grep -cF -- '--repo github.com/o/r ' "$T/pr-calls")" -eq "$(wc -l < "$T/pr-calls")" ]

    subj='s", "destination": {"branch": {"name": "master"}}'
    mk_origin "$VM1" main https://bitbucket.org/ws/repo.git develop
    bb_setup
    git -C "$W" switch -q -c 'x"&state=MERGED'
    printf 'b\n' > "$W/b.txt"; git -C "$W" add b.txt; git -C "$W" commit -qm "$subj"
    "$D" "$W" --plan --record "$P" >/dev/null
    deliver
    expect 0
    grep -lxF -- 'q=source.branch.name="dev-x\"&state=MERGED" AND destination.branch.name="develop" AND draft=false AND state="OPEN"' "$STUB"/curl.args.* > "$T/q-files"
    [ -s "$T/q-files" ]
    while read -r f; do
        grep -qxF -- --get "$f"
        grep -qxF "https://api.bitbucket.org/2.0/repositories/ws/repo/pullrequests" "$f"
        [ "$(grep -c '^https://' "$f")" -eq 1 ]
    done < "$T/q-files"
    body=$(compgen -G "$STUB/bb-body.*")
    jq -e . "$body" >/dev/null
    [ "$(jq -r .destination.branch.name "$body")" = develop ]
    [ "$(jq -r .source.branch.name "$body")" = 'dev-x"&state=MERGED' ]
    [ "$(jq -r .title "$body")" = "S1: $subj (develop)" ]
    [ "$(git -C "$O" rev-parse 'refs/heads/x"&state=MERGED')" = "$(git -C "$W" rev-parse HEAD)" ]
}

@test "MCD-T37: each malformed pr_targets gets the same refuse-or-pass answer from gate.sh config and deliver.sh --plan" {
    mk_origin "$VM1" main https://github.com/o/r.git develop
    git -C "$T/seed" fetch -q origin; git -C "$T/seed" checkout -q --detach origin/main
    while IFS='|' read -r want value; do
        printf 'dod_profile: code\ntest_command: true\nlint_command: true\ndelivery_command: true\npr_base: main\npr_targets: %s\n' "$value" > "$T/seed/VAULT.md"
        git -C "$T/seed" commit -qam "targets $value" --allow-empty
        git -C "$T/seed" push -q origin HEAD:refs/heads/main
        git -C "$W" pull -q --ff-only
        g=0; "$VAULT_ROOT/bin/gate.sh" config "$W" >/dev/null 2>&1 || g=$?
        d=0; "$D" "$W" --plan >/dev/null 2>&1 || d=$?
        [ "$g" = "$want" ] && [ "$d" = "$want" ] || { echo "pr_targets '$value': gate $g, deliver $d, wanted $want"; return 1; }
    done <<'EOF'
0|develop=dev-{branch}
0|develop={branch}
0|develop=dev-{branch}, staging=stg-{branch}
1|
1|develop
1|develop=dev
1|develop=+{branch}
1|develop={branch}:x
1|develop=a-{branch}, develop=b-{branch}
1|dev..elop=x-{branch}
1|develop=a..{branch}
1|develop=a b-{branch}
EOF
}
