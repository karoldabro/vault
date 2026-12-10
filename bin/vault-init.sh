#!/usr/bin/env bash
# vault-init — bootstrap a project vault for the code repo at $PWD.
#
# The framework is a single global install (read from $VAULT_FRAMEWORK_PATH). It is NOT vendored
# into the vault as a submodule. The vault lives either globally ($VAULT_HOME/$slug) or inside the
# code repo (--in-repo → <code-repo>/vault); a VAULT.md at the repo root records the choice so every
# vault command resolves the same location.
#
# What it does:
#   1. Resolve slug (arg or PWD basename) + vault path (global or --in-repo).
#   2. Refuse if the vault dir already exists, or if the vault would have no remote: a global vault
#      needs --remote or --create-remote, an in-repo vault needs a code repo with a remote. Both
#      refusals exit 3 before anything is written.
#   3. Create vault repo, git init.
#   4. Scaffold folders + index files + .gitignore + _moc.md (incl. indications/).
#   5. Write <code-repo>/VAULT.md (vault_path + slug) if absent.
#   6. Append entry to $VAULT_HOME/_global/coupled-groups.md.
#   7. Append memory-stack snippet to <code-repo>/CLAUDE.md (idempotent).
#   8. Initial commit, then bin/vault-remote.sh attach adds origin and pushes (global vaults).
#      A failed push exits 1 with the vault committed locally and the attach command to rerun.
#
# Environment overrides:
#   VAULT_HOME              default: $HOME/vault
#   VAULT_FRAMEWORK_PATH    default: this framework install (parent of bin/)
#   VAULT_INIT_GIT_FLAGS    extra git flags (tests use: -c protocol.file.allow=always)
#
# Flags:
#   --slug NAME             override derived slug
#   --in-repo               keep the vault inside the code repo at <code-repo>/vault
#   --framework-path PATH   override VAULT_FRAMEWORK_PATH
#   --no-vault-md           do not write <code-repo>/VAULT.md
#   --no-claude-md          do not touch <code-repo>/CLAUDE.md
#   --remote URL            global vault: add URL as origin and push to it
#   --create-remote O/NAME  global vault: create the private GitHub repo O/NAME with gh and push to it
#   --yes                   non-interactive (currently informational)
#   -h, --help              show usage

set -euo pipefail

VAULT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VAULT_HOME="${VAULT_HOME:-${HOME}/vault}"
VAULT_FRAMEWORK_PATH="${VAULT_FRAMEWORK_PATH:-${VAULT_ROOT}}"
VAULT_INIT_GIT_FLAGS="${VAULT_INIT_GIT_FLAGS:-}"

slug=""
in_repo=0
no_vault_md=0
no_claude_md=0
remote_url=""
create_remote=""

usage() {
    sed -n '2,/^set -euo/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
    case "$1" in
        --slug)            slug="$2"; shift 2 ;;
        --in-repo)         in_repo=1; shift ;;
        --framework-path)  VAULT_FRAMEWORK_PATH="$2"; shift 2 ;;
        --no-vault-md)     no_vault_md=1; shift ;;
        --no-claude-md)    no_claude_md=1; shift ;;
        --remote)          remote_url="$2"; shift 2 ;;
        --create-remote)   create_remote="$2"; shift 2 ;;
        --yes|-y)          shift ;;
        -h|--help)         usage; exit 0 ;;
        *) echo "Unknown flag: $1" >&2; usage >&2; exit 2 ;;
    esac
done

#------------------------------------------------------------------------------
# Resolve code repo + slug
#------------------------------------------------------------------------------
code_repo="$(pwd)"
if ! git -C "${code_repo}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "ERROR: $(pwd) is not a git repo. vault-init operates on a code repo." >&2
    echo "       (Mode B — empty-vault bootstrap — is not yet implemented.)" >&2
    exit 1
fi
code_repo="$(git -C "${code_repo}" rev-parse --show-toplevel)"

if [ -z "${slug}" ]; then
    slug="$(basename "${code_repo}")"
fi

# The slug reaches a sed replacement below and, once plugins are registered, a plugin's init point.
# A directory named with a shell metacharacter or a slash breaks the first and is handed unquoted to
# the second, so it is refused here rather than at either use.
case "${slug}" in
    *[!A-Za-z0-9._-]*|'')
        echo "ERROR: slug '${slug}' is not [A-Za-z0-9._-]+. Pass --slug with a plain name." >&2
        exit 1
        ;;
esac

# Resolve vault dir + the vault_path value recorded in VAULT.md.
if [ "${in_repo}" -eq 1 ]; then
    vault_dir="${code_repo}/vault"
    vault_path_value="./vault"
else
    vault_dir="${VAULT_HOME}/${slug}"
    # Record with a leading ~ when under $HOME so VAULT.md stays portable.
    vault_path_value="${vault_dir/#${HOME}/\~}"
fi

if [ -e "${vault_dir}" ]; then
    echo "ERROR: ${vault_dir} already exists. Refusing to overwrite." >&2
    echo "       Pick a different --slug or remove the existing vault." >&2
    exit 1
fi

# A vault with no remote has no copy off this machine. Refuse here, before anything is written, so a
# refusal never leaves a half-made vault that the existence check above would then refuse to redo.
if [ "${in_repo}" -eq 1 ]; then
    if [ -n "${remote_url}${create_remote}" ]; then
        echo "ERROR: --remote and --create-remote apply to a global vault; an in-repo vault rides ${code_repo}." >&2
        exit 2
    fi
    if [ -z "$(git -C "${code_repo}" remote)" ]; then
        echo "REFUSED: ${code_repo} has no remote, so an in-repo vault would have no backup." >&2
        echo "         Add one first: git -C ${code_repo} remote add origin <url>" >&2
        exit 3
    fi
elif [ -n "${remote_url}" ] && [ -n "${create_remote}" ]; then
    echo "ERROR: pass --remote or --create-remote, not both." >&2
    exit 2
elif [ -z "${remote_url}${create_remote}" ]; then
    echo "REFUSED: ${vault_dir} would have no remote, so nothing would back it up." >&2
    echo "         Rerun with --remote <url> or --create-remote <owner>/vault.${slug}." >&2
    exit 3
fi

echo "Initializing vault for: ${code_repo}"
echo "  slug:           ${slug}"
echo "  vault dir:      ${vault_dir}"
echo "  framework path: ${VAULT_FRAMEWORK_PATH}"

#------------------------------------------------------------------------------
# Create vault repo
#------------------------------------------------------------------------------
# Global vaults are their own git repo. In-repo vaults are tracked by the code
# repo itself — no nested git repo (which git would treat as an embedded repo).
mkdir -p "${vault_dir}"
if [ "${in_repo}" -eq 0 ]; then
    # shellcheck disable=SC2086
    git ${VAULT_INIT_GIT_FLAGS} -C "${vault_dir}" init --quiet --initial-branch=main 2>/dev/null \
        || git ${VAULT_INIT_GIT_FLAGS} -C "${vault_dir}" init --quiet
fi

#------------------------------------------------------------------------------
# Scaffold folders + placeholders
#------------------------------------------------------------------------------
# handoffs and reports are not optional the way plans/ is: /v-work reads both on every context load,
# so a folder the lifecycle reads unconditionally has to exist unconditionally.
for sub in sessions decisions features indications processes architecture handoffs reports; do
    mkdir -p "${vault_dir}/${sub}"
    # .gitkeep so empty dirs survive initial commit
    : > "${vault_dir}/${sub}/.gitkeep"
done

# .gitignore from template
cp "${VAULT_ROOT}/templates/vault.gitignore" "${vault_dir}/.gitignore"

# _moc.md from template (substitute project name)
sed "s/{{project}}/${slug}/g" "${VAULT_ROOT}/templates/project-moc.md" \
    > "${vault_dir}/_moc.md"

# Add a Start Here pointer to the framework guide (global install, not vendored here).
# Use the literal $VAULT_FRAMEWORK_PATH reference (not the resolved path) so a committed
# vault stays portable — each user resolves it from their env / ~/vault/_global/config.md.
cat >> "${vault_dir}/_moc.md" <<EOF

## Start Here
- Process docs: \`\$VAULT_FRAMEWORK_PATH/vault-guide.md\` (global framework install)
EOF

# Feature index stub
cat > "${vault_dir}/_feature-index.md" <<EOF
---
type: index
project: ${slug}
tags: [index]
---

# ${slug} — Feature index

| Feature | Status | Last touched | Notes |
|---------|--------|--------------|-------|
EOF

# Decisions inventory stub
cat > "${vault_dir}/decisions/_inventory.md" <<EOF
---
type: index
project: ${slug}
tags: [index, decisions]
---

# ${slug} — Decisions inventory

| ID | Title | Date | Status |
|----|-------|------|--------|
EOF

# Indications index stub
cat > "${vault_dir}/indications/_index.md" <<EOF
---
type: index
project: ${slug}
tags: [index, indications]
---

# ${slug} — Indications (working rules, patterns, standards)

| Slug | Rule | Applies-to |
|------|------|------------|
EOF

#------------------------------------------------------------------------------
# coupled-groups.md entry
#------------------------------------------------------------------------------
mkdir -p "${VAULT_HOME}/_global"
coupled="${VAULT_HOME}/_global/coupled-groups.md"
if [ ! -f "${coupled}" ]; then
    cat > "${coupled}" <<'EOF'
# Coupled project groups

Projects listed in the same group share memory recall.

EOF
fi
if ! grep -qE "^- ${slug}$" "${coupled}" 2>/dev/null; then
    {
        echo ""
        echo "## ${slug}"
        echo "- ${slug}"
    } >> "${coupled}"
fi


#------------------------------------------------------------------------------
# Definition-of-done commands for the new VAULT.md.
#
# `bin/gate.sh config` refuses at the FIRST step of a session when one of these keys is omitted, so
# every key is always written. A command this cannot resolve is written `absent: <reason>` — never
# left out. An omitted key is what makes the next session believe a question was settled when
# nothing decided it.
#
# delivery_command is deliberately never guessed: which command runs the real system end to end is
# the one thing only the operator knows, and a wrong guess here would be believed.
#------------------------------------------------------------------------------
detect_dod_commands() {
    local repo="$1"
    dod_profile="code"
    test_command=""; lint_command=""; delivery_command=""

    if   [ -x "${repo}/tests/run.sh" ];               then test_command="./tests/run.sh"
    elif [ -f "${repo}/composer.json" ];              then test_command="vendor/bin/phpunit"
    elif [ -f "${repo}/pubspec.yaml" ];               then test_command="flutter test"
    elif [ -f "${repo}/pyproject.toml" ] || [ -f "${repo}/requirements.txt" ]; then test_command="pytest"
    elif [ -f "${repo}/package.json" ];               then test_command="npm test"
    elif grep -qE '^test:' "${repo}/Makefile" 2>/dev/null; then test_command="make test"
    else test_command="absent: no test runner found in this repo"
    fi

    if   ls "${repo}"/.eslintrc* "${repo}"/eslint.config.* >/dev/null 2>&1; then lint_command="npx eslint ."
    elif [ -f "${repo}/pint.json" ];                  then lint_command="vendor/bin/pint --test"
    elif [ -f "${repo}/ruff.toml" ] || grep -q 'ruff' "${repo}/pyproject.toml" 2>/dev/null; then lint_command="ruff check ."
    elif [ -f "${repo}/analysis_options.yaml" ];      then lint_command="flutter analyze"
    else lint_command="absent: no linter configured in this repo"
    fi

    delivery_command="absent: name the command that runs the real system end to end"
}

# Which probes/registry.tsv stack ids this repo looks like it has, from the same marker files as
# `commands/v-work/steps/01-analyze.md` §1.3's stack table. Empty when none are recognized, so the
# written key falls back to every row's own `detect` cell (never a guessed "absent: ..." sentence,
# which would read as a deliberate zero-stacks declaration instead of an unrecognized repo).
detect_stack_packs() {
    local repo="$1" packs=""
    if [ -f "${repo}/composer.json" ] && grep -q '"laravel/framework"' "${repo}/composer.json" 2>/dev/null; then
        packs="${packs:+${packs}, }laravel"
    fi
    if ls "${repo}"/nuxt.config.* >/dev/null 2>&1; then
        packs="${packs:+${packs}, }nuxt"
    fi
    if [ -f "${repo}/pubspec.yaml" ]; then
        packs="${packs:+${packs}, }flutter"
    fi
    if [ -f "${repo}/pyproject.toml" ] || [ -f "${repo}/requirements.txt" ]; then
        packs="${packs:+${packs}, }python"
    fi
    if { find "${repo}/database" "${repo}/migrations" "${repo}/db" "${repo}/schema" -name '*.sql' 2>/dev/null || true; ls "${repo}/schema.sql" 2>/dev/null || true; } | grep -q .; then
        packs="${packs:+${packs}, }sql"
    fi
    stack_packs="${packs}"
}

#------------------------------------------------------------------------------
# VAULT.md in code repo (records where the vault lives + per-repo config)
#------------------------------------------------------------------------------
if [ "${no_vault_md}" -eq 0 ]; then
    vault_md="${code_repo}/VAULT.md"
    if [ -f "${vault_md}" ]; then
        echo "  VAULT.md already present — leaving it untouched."
    else
        detect_dod_commands "${code_repo}"
        detect_stack_packs "${code_repo}"
        sed -e "s|{{slug}}|${slug}|g" \
            -e "s|^vault_path: ./vault|vault_path: ${vault_path_value}|" \
            -e "s|{{dod_profile}}|${dod_profile}|" \
            -e "s|{{test_command}}|${test_command}|" \
            -e "s|{{lint_command}}|${lint_command}|" \
            -e "s|{{delivery_command}}|${delivery_command}|" \
            -e "s|{{stack_packs}}|${stack_packs}|" \
            "${VAULT_ROOT}/templates/VAULT.md" > "${vault_md}"
        echo "  VAULT.md definition-of-done, confirm or edit these:"
        printf '    %-18s %s\n' "test_command" "${test_command}" \
                                 "lint_command" "${lint_command}" \
                                 "delivery_command" "${delivery_command}" \
                                 "stack_packs" "${stack_packs:-(none detected)}"
    fi
fi

#------------------------------------------------------------------------------
# Plugin init points
#------------------------------------------------------------------------------
# Contract: vault/architecture/plugin-extension-contract.md. A registered plugin scaffolds its own
# per-repo files here, once VAULT.md exists for it to read and merge into.
#
# Every call is status-guarded. This script runs under `set -e`, and gate.sh exits 1 on a repo that
# refuses — an unguarded call would abort onboarding after the vault directory exists and before the
# CLAUDE.md snippet, and the re-run is then refused because that directory is already there.
#
# gate.sh runs twice: a repo that already refused before any plugin ran is not the plugin's doing,
# and blaming it would send the operator to the wrong file.
if [ -r "${VAULT_ROOT}/lib/plugin-registry.sh" ]; then
    # shellcheck source=../lib/plugin-registry.sh
    . "${VAULT_ROOT}/lib/plugin-registry.sh"

    plugin_rows=""
    plugin_rows=$(vault_plugin_list) || plugin_rows=""

    if [ -n "${plugin_rows}" ]; then
        if [ ! -f "${code_repo}/VAULT.md" ]; then
            echo "  plugins: skipped — ${code_repo}/VAULT.md does not exist"
        else
            config_was_clean=0
            if "${VAULT_ROOT}/bin/gate.sh" config "${code_repo}" >/dev/null 2>&1; then
                config_was_clean=1
            fi

            vault_plugin_run_point init "${code_repo}" "${vault_dir}" "${slug}" || true

            if [ "${config_was_clean}" -eq 1 ]; then
                config_out=""
                if ! config_out=$("${VAULT_ROOT}/bin/gate.sh" config "${code_repo}" 2>&1); then
                    echo "  WARNING: a plugin left ${code_repo}/VAULT.md refusing gate.sh config:" >&2
                    printf '%s\n' "${config_out}" >&2
                fi
            fi
        fi
    fi
fi

#------------------------------------------------------------------------------
# CLAUDE.md snippet in code repo
#------------------------------------------------------------------------------
if [ "${no_claude_md}" -eq 0 ]; then
    claude_md="${code_repo}/CLAUDE.md"
    marker="Vault memory stack"
    if [ -f "${claude_md}" ] && grep -q "${marker}" "${claude_md}"; then
        :
    else
        # $VAULT_FRAMEWORK_PATH is written literally (resolved per-user from the env /
        # ~/vault/_global/config.md), so this committed file is portable across machines.
        cat >> "${claude_md}" <<EOF

## ${marker}

This project is wired into the vault knowledge framework.

- Per-project vault: \`${vault_dir}\` (also recorded in \`VAULT.md\`)
- Process docs: \`\$VAULT_FRAMEWORK_PATH/vault-guide.md\` (global framework install)
- Map of contents: \`${vault_dir}/_moc.md\`

Use \`/v-work\` for development, \`/v-capture\` to save the session.
EOF
    fi
fi

#------------------------------------------------------------------------------
# Initial commit (global vaults only — in-repo vaults commit via the code repo)
#------------------------------------------------------------------------------
if [ "${in_repo}" -eq 0 ]; then
    # shellcheck disable=SC2086
    git ${VAULT_INIT_GIT_FLAGS} -C "${vault_dir}" add -A
    # Configure committer identity if absent (tests run with no global config).
    if ! git -C "${vault_dir}" config user.email >/dev/null 2>&1; then
        git -C "${vault_dir}" config user.email "vault-init@localhost"
        git -C "${vault_dir}" config user.name  "vault-init"
    fi
    # shellcheck disable=SC2086
    git ${VAULT_INIT_GIT_FLAGS} -C "${vault_dir}" commit --quiet \
        -m "chore(vault): initialize project vault for ${slug}"

    if [ -n "${remote_url}" ]; then attach_args=(--url "${remote_url}"); else attach_args=(--create "${create_remote}"); fi
    if ! "${VAULT_ROOT}/bin/vault-remote.sh" attach "${vault_dir}" "${attach_args[@]}"; then
        echo "ERROR: ${vault_dir} is committed locally but not pushed. Fix the cause above, then run:" >&2
        echo "       ${VAULT_ROOT}/bin/vault-remote.sh attach ${vault_dir} ${attach_args[*]}" >&2
        exit 1
    fi
fi

echo ""
echo "Vault initialized at ${vault_dir}"
echo "Next:"
if [ "${in_repo}" -eq 1 ]; then
    echo "  - The vault lives inside this repo (vault/) — commit it with your code."
fi
echo "  - Run /v-work in this code repo to start a vault-aware session."
