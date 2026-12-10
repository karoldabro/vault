---
type: plan
project: vault
slug: 2026-12-10-1117-vault-repo-backup
repos: [vault, vault-quality-gates, ~/vault/mistflare]
status: approved
process_record:
arch_spec: 2026-12-10-1117-vault-repo-backup.arch.md
human_plan: https://claude.ai/artifact/YR2drUd6kUL8my9hKRUtuE
session_of:
session:
tags: [plan]
---

# 2026-12-10-1117-vault-repo-backup — plan

## Task

Every project vault under `~/vault/` must have git history and a remote: `bin/vault-init.sh` refuses to
create a vault it cannot back up, `bin/vault-remote.sh check` lists every vault that lacks either, and
`~/vault/mistflare` gets a repository and a remote. The guard-bash hook lets a repo whose root sits
directly under `~/vault/` push to `master`, while every code repo stays blocked.

Keywords: vault-init, vault-remote, git remote, guard_bash, DEPLOY_BRANCHES, notes_repo, mistflare.

## Open & deferred

- needs the operator: merge https://github.com/karoldabro/vault-quality-gates/pull/5, then switch `/home/kdabrow/workspace/vault-quality-gates` (on the merged `docs/php-coverage-suite-speed`) to `main` and pull. Then run `checks/vault-repo-backup-SC-4.sh`; SC-4 stays open until it exits 0.
- deferred: 7 framework unit tests fail at `71379f8` before this change: `tests/unit/document-standard.bats`, `plan-probes.bats`, `research-clarify.bats`, `sandbox-probe.bats`, `test-hooks-tools-rename.bats`.
- accepted: an agent that clones a code repo directly under `~/vault/` can push its `master`. The operator chose the path rule over a committed config key knowing this.
- needs the operator: 12 other entries under `~/vault/` lack git or a remote (list in Verified current state). This plan reports them and fixes none.
- deferred: `/vault-onboard` exists on no disk path; `~/.claude/CLAUDE.md` still lists it. The refusal lands in `bin/vault-init.sh`, the one onboarding script that exists.
- deferred: `/home/kdabrow/workspace/vivi/shared` is 6 commits ahead of `origin/main`. Mistflare's decisions and features live there through symlinks, so that backlog is mistflare knowledge that has not left the machine.

## Open questions

| id | question | blocks | searched | status | answer |
|----|----------|--------|----------|--------|--------|
|    |          |        |          |        |        |

## Success criteria

| id | criterion | kind | how | check | expect | verdict | evidence |
|----|-----------|------|-----|-------|--------|---------|----------|
| SC-1 | WHEN `tests/integration/vault-remote.bats` and `tests/integration/vault-init.bats` run THE SYSTEM SHALL pass: `vault-remote.sh check` lists a vault with no git and one with no remote and exits 1, exits 0 when all have both, and `vault-init.sh` without `--remote` or `--create-remote` refuses a global vault and creates nothing | behaviour | command | `checks/vault-repo-backup-SC-1.sh` | 0 | MET | `checks/vault-repo-backup-SC-1.sh` exited 0: `vault-remote.bats` 12/12, `vault-init.bats` 21/21 |
| SC-2 | WHEN `tests/unit/guard-claude-hooks.bats` runs in `/home/kdabrow/workspace/vault-quality-gates` THE SYSTEM SHALL pass: a gated repo directly under `$HOME/vault/` may push `master`, a gated repo elsewhere or nested deeper is still denied, a symlink under `$HOME/vault/` into a code repo is still denied, and force pushes stay denied in all | behaviour | command | `checks/vault-repo-backup-SC-2.sh` | 0 | MET | `checks/vault-repo-backup-SC-2.sh` exited 0 with `QG_ROOT=/home/kdabrow/workspace/vault-quality-gates-notes-push`; the allow case fails on the old hook |
| SC-3 | WHEN `bin/vault-remote.sh check` runs on the real `~/vault` THE SYSTEM SHALL not list `mistflare`, and `~/vault/mistflare` HEAD SHALL equal its upstream on GitHub | delivery | command | `checks/vault-repo-backup-SC-3.sh` | 0 | MET | `checks/vault-repo-backup-SC-3.sh` exited 0: `git@github.com:karoldabro/vault.mistflare.git`, commit `1211170`, 67 files, PRIVATE |
| SC-4 | WHEN guard-bash judges `git push origin master` THE SYSTEM SHALL allow it in `/home/kdabrow/vault/givore` and deny it in `/home/kdabrow/workspace/agent-control` | delivery | command | `checks/vault-repo-backup-SC-4.sh` | 0 | | `checks/vault-repo-backup-SC-4.sh` exits 1 on the live hook (givore denied) and 0 with `QG_ROOT=/home/kdabrow/workspace/vault-quality-gates-notes-push`; due after W12 |

## Definition of done

| id | line | state | evidence |
|----|------|-------|----------|
| D1 | tests: `./tests/run.sh tests/unit` in this repo | met | 1184/1191 pass; the 7 failures (`document-standard`, `plan-probes`, `research-clarify`, `sandbox-probe`, `test-hooks-tools-rename`) also fail at `71379f8`; integration 84/84 |
| D2 | tests: `./tests/run.sh tests/unit` in `/home/kdabrow/workspace/vault-quality-gates-notes-push` | met | 1021/1021 pass; commit `7db7c78`, PR https://github.com/karoldabro/vault-quality-gates/pull/5 |
| D3 | lint: `./bin/doc-lint.sh --changed` | met | `bin/vault-check.sh static` printed no finding; `shellcheck` absent on this machine |

## Verified current state

- `~/vault/givore` is gated on purpose: `.git/hooks/pre-commit` and `pre-push` carry `# vault-guard-start`, and `quality/checks.tsv` holds three commit rows (doc-lint, conflict markers, gate-config) and no push row · `gated.py`, `head quality/checks.tsv` · 2026-12-10.
- guard-bash denies `git push origin master` there through `DEPLOY_BRANCHES` in `check_push`, a rule that binds in every gated repo · `templates/claude-hooks/guard_bash.py:26,177` · 2026-12-10.
- `bin/vault-sync.sh push ~/vault/givore` already passes the hook: guard-bash reads the Bash command line, not the git commands a script runs · `guard_bash.py` `scan`; dry run printed `git push` · 2026-12-10.
- `~/vault/mistflare` is not a git repository; `company/` is 28K, the vault 652K; `decisions`, `features`, `research`, `runbooks`, `contracts`, `migration` are symlinks into `/home/kdabrow/workspace/vivi/shared`, a repo on `mistflare-studio/shared` · `ls -la`, `git -C` · 2026-12-10.
- No git: `api.givore.com`, `givore (sub: dashboard)`, `givore_app`, `_templates`, `mistflare`, `social-planner`, `vivi`. Git, no remote: `creativevlc.com.old`, `digitally-ocr`, `kdabrow.pre-move-2026-09-15`, `magic`, `studio`, `terraform-scripts` · loop over `~/vault/*/` · 2026-12-10.
- `gh` is logged in as `karoldabro`; `karoldabro/vault.mistflare` does not exist · `gh auth status`, `gh repo view` · 2026-12-10.

## Decisions

| decision | reason | record |
|----------|--------|--------|
| The exemption is the repo root's real path having `realpath(~/vault)` as its parent | the operator's choice: no manual step per vault; a symlinked in-repo vault resolves to its code repo and stays blocked | local |
| Only the deploy-branch rule is exempt | force, delete, mirror, hotfix and commit-gate rules keep binding in a notes repo | local |
| `vault-init.sh` refuses before it creates anything | a refusal after scaffolding leaves a half-made vault that a rerun refuses to overwrite | local |
| `~/vault/_global` is skipped by the check | the machine layer is local-only by design | local |
| A symlinked or in-repo vault is judged by the repo that holds its files | that repo's remote is the vault's backup | local |

## Scope & non-goals

Covers: `bin/vault-remote.sh`, the refusal in `bin/vault-init.sh`, `commands/v-init.md`, the doctor row,
the guard-bash key, and mistflare's repository. Does not create repositories for the 12 other entries,
and does not push `vivi/shared`.

## Artifact lifecycles

| artifact | what requires it | who writes it | who reads it | missing or wrong |
|---|---|---|---|---|
| `vault-remote.sh check` output, one `<slug>\t<reason>` line per vault | `doctor` in `lib/installers.sh`, run by `setup.sh --doctor` | `bin/vault-remote.sh` | the operator; `doctor` reads only the exit code | exit 1 lists each vault; exit 2 on a missing vault home |
| `--remote <url>` / `--create-remote <owner/name>` flags | the refusal at the top of `bin/vault-init.sh` | `/v-init` (`commands/v-init.md`), after the operator names the remote | `bin/vault-init.sh`, then `bin/vault-remote.sh attach` | neither flag on a global vault: exit 3, nothing created; a failed push: exit 1, the vault stays committed locally and the message names the `attach` command to rerun |
| repo root location `~/vault/<slug>` | `check_push` in `templates/claude-hooks/guard_bash.py` | `bin/vault-init.sh` and the operator, by placing the repo | `notes_repo()` in `guard_bash.py` | a repo elsewhere, nested deeper, or reached through a symlink into another tree keeps the deploy-branch rule |

## Work items

| id | file (exact path) | action | tool | constraint | covers | verification | status |
|----|-------------------|--------|------|------------|--------|--------------|--------|
| W1 | `/home/kdabrow/workspace/vault/bin/vault-remote.sh` | create: `check` and `attach` subcommands | Write | `attach` stages only the vault dir and refuses an in-repo vault (exit 4) | SC-1, SC-3 | `tests/integration/vault-remote.bats` | DONE |
| W2 | `/home/kdabrow/workspace/vault/bin/vault-init.sh` | add `--remote` / `--create-remote`; refuse before scaffolding when a global vault has neither, or an in-repo vault's code repo has no remote; call `vault-remote.sh attach` after the initial commit | Edit | in-repo vault: no nested repo | SC-1 | `tests/integration/vault-remote.bats` | DONE |
| W3 | `/home/kdabrow/workspace/vault/tests/integration/vault-remote.bats` | create: check listing, exit codes, init refusal, attach to a bare file remote | Write | runs in Docker via `tests/run.sh` | SC-1 | `checks/vault-repo-backup-SC-1.sh` | DONE |
| W3b | `/home/kdabrow/workspace/vault/tests/integration/vault-init.bats` | setup adds a bare remote and passes `--remote`; five refusal and push cases | Edit | — | SC-1 | `checks/vault-repo-backup-SC-1.sh` | DONE |
| W4 | `/home/kdabrow/workspace/vault/tests/unit/probe.bats` | T-43 fixture gains an `origin` remote so the in-repo refusal does not fire | Edit | no assertion changes | SC-1 | `./tests/run.sh tests/unit/probe.bats` | DONE |
| W5 | `/home/kdabrow/workspace/vault/commands/v-init.md` | document the flags; ask the operator before `--create-remote` | Edit | — | SC-1 | `./bin/doc-lint.sh --changed` | DONE |
| W6 | `/home/kdabrow/workspace/vault/lib/installers.sh` | `doctor` gains a non-required row running `vault-remote.sh check` | Edit | never changes the doctor exit code | SC-1 | `setup.sh --doctor` prints the row | DONE |
| W6b | `/home/kdabrow/workspace/vault/commands/_shared/vault-sync.md` | exit 3 and 5 rows offer `vault-remote.sh attach` | Edit | never run unasked | SC-1 | `./tests/run.sh tests/unit/vault-sync.bats` | DONE |
| W6c | `/home/kdabrow/workspace/vault/setup.sh` | onboarding hint passes `--create-remote` | Edit | — | SC-1 | `./tests/run.sh tests/integration/setup.bats` | DONE |
| W7 | `/home/kdabrow/workspace/vault-quality-gates/templates/claude-hooks/guard_bash.py` | `notes_repo(repo)`: the real path of the repo root has `realpath(~/vault)` as parent; `check_push` skips the deploy-branch rule for it | Edit | reads no environment variable but `HOME`; every other push rule unchanged | SC-2, SC-4 | `tests/unit/guard-claude-hooks.bats` | DONE |
| W8 | `/home/kdabrow/workspace/vault-quality-gates/tests/unit/guard-claude-hooks.bats` | cases: vault repo allows, nested and outside deny, symlink into a code repo denies, force still denied | Edit | — | SC-2 | `checks/vault-repo-backup-SC-2.sh` | DONE |
| W10 | `/home/kdabrow/workspace/vault-quality-gates/vault/architecture/guard-agent-hooks.md` | document the exemption beside the deploy-branch rule | Edit | — | SC-2 | doc-lint | DONE |
| W11 | `/home/kdabrow/vault/mistflare` | `vault-remote.sh attach --create karoldabro/vault.mistflare`: git init, `.gitignore` from `templates/vault.gitignore`, commit, create the private repo, push | Bash | private repo | SC-3 | `checks/vault-repo-backup-SC-3.sh` | DONE |
| W12 | `/home/kdabrow/workspace/vault-quality-gates` | operator merges https://github.com/karoldabro/vault-quality-gates/pull/5, then switches this checkout from `docs/php-coverage-suite-speed` to `main` and pulls | operator | the live hook runs from this working tree | SC-4 | `checks/vault-repo-backup-SC-4.sh` exits 0 | TODO |

## Sequencing & dependencies

W1 before W2 and W11. W7, W8 and W10 land on a feature branch in `vault-quality-gates` and reach the live
hook only after the operator merges it, because `~/.claude/settings.json` runs the hook from that checkout.
SC-4 passes only after that merge.

## Rollback

- Framework: `git revert` the commit; `bin/vault-remote.sh` is new and nothing else calls it.
- Hook: `git revert` in `vault-quality-gates`; every gated repo is blocked on `master` again.
- Mistflare: `rm -rf ~/vault/mistflare/.git` undoes the init; `gh repo delete` undoes the remote. Both lose only history made after this session.

## Test plan

- `tests/integration/vault-remote.bats` (bats, Docker): fixture `VAULT_HOME` with one vault per state (no git, git without remote, git with remote, symlink into a repo with a remote, `_global`).
- `vault-quality-gates/tests/unit/guard-claude-hooks.bats`: fixture gated repos built by the existing helpers, one under `$HOME/vault/`, one nested deeper, one symlinked there from outside.
- Real runs: SC-3 and SC-4 scripts against `~/vault` and the live hook.

## Test backlog

| id | source | kind | target (exact path) | intent | priority | disposition |
|----|--------|------|---------------------|--------|----------|-------------|
| T1 | SC-1 | unit | `tests/integration/vault-remote.bats` | check lists no-git and no-remote, exit 1 | high | |
| T2 | SC-1 | unit | `tests/integration/vault-remote.bats` | check skips `_global`, follows a symlink to its repo | med | |
| T3 | SC-1 | unit | `tests/integration/vault-remote.bats` | init without a remote flag exits 3 and creates no vault dir | high | |
| T4 | SC-1 | unit | `tests/integration/vault-remote.bats` | init with `--remote <bare>` pushes and sets upstream | high | |
| T5 | SC-2 | unit | `vault-quality-gates/tests/unit/guard-claude-hooks.bats` | repo at `$HOME/vault/notes` may `git push origin master` | high | |
| T6 | SC-2 | unit | `vault-quality-gates/tests/unit/guard-claude-hooks.bats` | nested repo and symlink into a code repo still deny | high | |
| T7 | SC-2 | unit | `vault-quality-gates/tests/unit/guard-claude-hooks.bats` | force push in the vault repo still denied | high | |

## Refs

- `bin/vault-sync.sh` — pushes an existing vault; exit 3 and 5 are the states the new check lists.
- `commands/_shared/vault-sync.md` — when the lifecycle pushes a vault.
- `/home/kdabrow/workspace/vault-quality-gates/vault/architecture/guard-agent-hooks.md` — the hook contract the exemption extends.
- `2026-12-10-1117-vault-repo-backup.arch.md` — file tree, interfaces and config points.
