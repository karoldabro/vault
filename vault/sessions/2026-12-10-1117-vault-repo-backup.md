---
type: session
project: vault
date: 2026-12-10
topic: vault-repo-backup
files_touched: [bin/vault-remote.sh, bin/vault-init.sh, lib/installers.sh, setup.sh, commands/v-init.md, commands/_shared/vault-sync.md, tests/integration/vault-remote.bats, tests/integration/vault-init.bats, tests/unit/probe.bats, checks/vault-repo-backup-SC-1.sh, checks/vault-repo-backup-SC-2.sh, checks/vault-repo-backup-SC-3.sh, checks/vault-repo-backup-SC-4.sh]
decisions: []
tags: [session]
---

# vault-repo-backup

## Goal

Every `~/vault/<slug>/` has git history and a remote, and a notes vault such as `~/vault/givore` can push `master` past guard-bash while code repos stay blocked.

## Did

- Created `bin/vault-remote.sh`: `check` lists vaults with no git or no remote (exit 1); `attach` runs git init, seeds `.gitignore`, commits, adds origin (`--url` or `--create` via `gh`) and pushes with upstream.
- `bin/vault-init.sh` refuses with exit 3 before writing anything: a global vault without `--remote`/`--create-remote`, or an in-repo vault whose code repo has no remote. After the initial commit it calls `vault-remote.sh attach`.
- `setup.sh --doctor` shows a non-fatal row "every vault has git and a remote" (`lib/installers.sh`).
- `~/vault/mistflare` is on `git@github.com:karoldabro/vault.mistflare.git` (private, commit `1211170`, 67 files). Its `.gitignore` adds `memory/api`, `serena-admin`, `serena-api`.
- Hook: `notes_repo()` in `vault-quality-gates` `templates/claude-hooks/guard_bash.py` exempts a repo whose real root sits directly under `~/vault` from the deploy-branch rule. Commit `7db7c78` on `fix/notes-repo-push`, PR https://github.com/karoldabro/vault-quality-gates/pull/5.
- Framework commit `0bb251c`. Plan: `vault/plans/2026-12-10-1117-vault-repo-backup.md`.

## Learned

- `~/vault/givore` is gated on purpose: it carries vault-guard hooks and a doc-lint commit gate. The block was the deploy-branch rule `DEPLOY_BRANCHES` in `check_push`, which binds in every gated repo.
- guard-bash reads only the Bash command line, so `bin/vault-sync.sh push` already got past it. Only a raw `git push origin master` was refused.
- The live hook runs from the working tree of `/home/kdabrow/workspace/vault-quality-gates`. That checkout sits on the merged branch `docs/php-coverage-suite-speed`, so a merged PR changes nothing live until the checkout moves to `main`.
- `/vault-onboard`, listed in `~/.claude/CLAUDE.md`, exists on no disk path.
- Mistflare's `decisions/`, `features/`, `research/`, `runbooks/` are symlinks into `/home/kdabrow/workspace/vivi/shared`, its own repo on `mistflare-studio/shared`.

## Behaviors & rules

- global `vault-init.sh` with neither `--remote` nor `--create-remote` → exit 3, no vault dir and no `VAULT.md` written.
- `vault-init.sh --in-repo` in a code repo with no remote → exit 3; edge: `--remote` with `--in-repo` → exit 2.
- `vault-init.sh` whose push fails → exit 1, local commit kept, message names the `vault-remote.sh attach` command to rerun.
- `vault-remote.sh check` → skips `_global`; judges a symlinked vault by the repo that holds its target.
- `vault-remote.sh attach` on a folder inside another repo → exit 4; on an origin that differs → exit 1, origin untouched.
- guard-bash, gated repo whose real root's parent is `realpath(~/vault)` → `git push origin master` allowed; edge: force, `+`, `--delete`, `--all` still denied.
- guard-bash, a symlink under `~/vault` into a code repo, or a repo nested deeper → `git push origin master` denied.

## Next

- Operator: merge PR 5, then switch `/home/kdabrow/workspace/vault-quality-gates` to `main` and pull. Then `checks/vault-repo-backup-SC-4.sh` must exit 0; SC-4 is NOT MET until then.
- Operator: 12 more entries lack git or a remote. Run `bin/vault-remote.sh check` for the list.
- `/home/kdabrow/workspace/vivi/shared` is 6 commits ahead of `origin/main`.
- 7 framework unit tests already failed at `71379f8`: `document-standard`, `plan-probes`, `research-clarify`, `sandbox-probe`, `test-hooks-tools-rename`.
- Remove the stale `/vault-onboard` line from `~/.claude/CLAUDE.md`.

## Refs

- `vault/plans/2026-12-10-1117-vault-repo-backup.md` — the plan, criteria and verdicts.
- `commands/_shared/vault-sync.md` — exit 3 and 5 now offer `vault-remote.sh attach`.
- `/home/kdabrow/workspace/vault-quality-gates/vault/architecture/guard-agent-hooks.md` — deploy-branch rule and the `notes_repo` exemption (on the PR branch).
