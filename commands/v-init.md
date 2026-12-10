---
description: Bootstrap a project vault for the current code repo. Creates the vault (global or in-repo), writes VAULT.md, scaffolds folders + indexes, wires CLAUDE.md. No submodule — the framework is read globally.
---

> **Framework root:** `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` whenever that reads as an absolute path (plugin install). Otherwise take it from the repo's `VAULT.md` `framework_path` key, then `~/vault/_global/config.md`, then the default `~/workspace/vault`. Every `$VAULT_FRAMEWORK_PATH/...` path below resolves under it.

> **Writing to the user:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/communication.md` first — it governs every user-facing line produced here (answer first, no jargon, options carry their consequences, report exceptions not normality).

> **Writing a document:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/document-standard.md` first — it governs every file written here (one file one question, current truth only, no process inside a contract document; `bin/doc-lint.sh` enforces it).

# /v-init — Initialize a project vault

Run this from inside a code repo to wire it into the vault framework. The framework is a single global
install (`$VAULT_FRAMEWORK_PATH`, default `~/workspace/vault`); it is **not** vendored into the vault.

## What it does

1. Resolves a project slug from the repo's directory name (override with `--slug`).
2. Resolves the vault path: global `~/vault/<slug>/` by default, or `<code-repo>/vault/` with `--in-repo`.
   Refuses to overwrite if it already exists.
3. Refuses (exit 3, nothing written) a vault that would have no remote: a global vault needs `--remote`
   or `--create-remote`; an in-repo vault needs a code repo that already has a remote.
4. Creates the vault. Global vaults are their own git repo (main branch); an in-repo vault is tracked by
   the code repo (no nested git repo).
5. Scaffolds folders: `sessions/`, `decisions/`, `features/`, `indications/`, `processes/`, `architecture/`.
   (`requirements/` — the `/v-pm` business-logic spec category — is **optional / on-demand**: `/v-pm`
   creates it + its `_index.md` on the first single-repo run, so existing vaults need no migration.)
6. Instantiates `_moc.md`, `_feature-index.md`, `decisions/_inventory.md`, `indications/_index.md`.
7. Copies `templates/vault.gitignore` to the vault's `.gitignore`.
8. Writes `<code-repo>/VAULT.md` (from `templates/VAULT.md`) recording `vault_path` + `slug`, unless absent
   is overridden by `--no-vault-md` or the file already exists.
9. Appends the slug to `~/vault/_global/coupled-groups.md`.
10. Appends a "Vault memory stack" snippet to the code repo's `CLAUDE.md` (pointing at the global framework).
11. Makes the initial commit and pushes it with upstream through `bin/vault-remote.sh attach` (global vaults
    only). A failed push exits 1, keeps the local commit and prints the `attach` command to rerun.

## How to invoke

**Ask the operator where the remote lives before running a global init.** `--create-remote` creates a
GitHub repository, which is outside this machine; offer `<gh user>/vault.<slug>` (private) as the
default, and pass `--remote <url>` instead when the operator names an existing repo.

```bash
cd ~/workspace/<your-repo>
~/workspace/vault/bin/vault-init.sh --create-remote karoldabro/vault.<slug>
# or an existing, empty repo:
~/workspace/vault/bin/vault-init.sh --remote git@github.com:<owner>/<repo>.git
```

`$VAULT_FRAMEWORK_PATH/bin/vault-remote.sh check` lists every `~/vault/<slug>/` that still lacks git or a
remote; `setup.sh --doctor` runs it. `vault-remote.sh attach <vault> --create <owner/name>` backs up one
of them, after the same question to the operator.

## Flags

| Flag | Effect |
|------|--------|
| `--slug NAME` | Override the slug derived from the code repo directory name. |
| `--in-repo` | Keep the vault inside the code repo at `<code-repo>/vault` (sets `vault_path: ./vault`). |
| `--framework-path PATH` | Override `$VAULT_FRAMEWORK_PATH` (the global framework install). |
| `--no-vault-md` | Don't write `<code-repo>/VAULT.md`. |
| `--no-claude-md` | Don't touch `<code-repo>/CLAUDE.md`. |
| `--remote URL` | Global vault: add `URL` as `origin` and push. |
| `--create-remote OWNER/NAME` | Global vault: create the private GitHub repo with `gh` and push. Ask the operator first. |
| `--yes`, `-y` | Non-interactive. |

## Reversal

To detach: remove the vault dir (`~/vault/<slug>/` or `<code-repo>/vault/`), delete `<code-repo>/VAULT.md`, remove the snippet from the code repo's `CLAUDE.md`, and remove the entry from `~/vault/_global/coupled-groups.md`. A dedicated `vault detach` command will land later (P1.2).

## Already on a submodule vault?

If this repo's vault was created the old way (framework as a `_process/` submodule), convert it with
`bin/vault-migrate.sh` instead of re-running `/v-init` (the `/v-migrate` command is archived —
`attic/` — but the script remains).
