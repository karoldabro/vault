---
type: plan
project: vault
slug: 2026-12-26-1748-vault-sync-unapplied-edits
repos: [vault]
status: executed
process_record:
arch_spec: 2026-12-26-1748-vault-sync-unapplied-edits.arch.md
human_plan: file:2026-12-26-1748-vault-sync-unapplied-edits.human.html
session_of:
answers: none
answers_key:
session:
tags: [plan]
---

# 2026-12-26-1748-vault-sync-unapplied-edits — plan

## Task

`bin/vault-sync.sh` reports local edits that a pull could not put back and never publishes conflict
markers.

Keywords: vault-sync, autostash, stash, unmerged, conflict markers.

## Open & deferred

- needs the operator: merge the branch and update the plugin. Until then every session runs plugin 1.22.0, which still hides the failure.
## Open questions

| id | question | blocks | searched | status | answer |
|----|----------|--------|----------|--------|--------|
| Q-1 | Does the failed-autostash case get its own exit code? | no | `commands/_shared/vault-sync.md`; `vault/decisions/ADR-022-vault-git-autosync.md` | defaulted | No. It stays exit 1, which every caller already handles. The message carries the files and the stash id |

## Success criteria

| id | criterion | kind | how | check | expect | answers | verdict | evidence |
|----|-----------|------|-----|-------|--------|---------|---------|----------|
| SC-1 | WHEN `tests/integration/vault-sync.bats` runs THE SYSTEM SHALL pass every case, including the seven this plan adds | behaviour | command | `checks/vault-sync-unapplied-SC-1.sh` | exit 0 | | MET | `checks/vault-sync-unapplied-SC-1.sh` exited 0 · 34 cases pass in tests/integration/vault-sync.bats |
| SC-2 | WHEN a pull cannot put a local edit back THE SYSTEM SHALL exit 1 with a warning that names the file and the stash id and keep the stash, and the next push SHALL exit 1 and leave the remote unchanged | delivery | command | `checks/vault-sync-unapplied-SC-2.sh` | exit 0 | | MET | `checks/vault-sync-unapplied-SC-2.sh` exited 0 · pull exited 1 naming note.md and stash ab20e90; push exited 1 and the remote is unchanged |

## Definition of done

| id | line | state | evidence |
|----|------|-------|----------|
| D1 | tests: `./tests/run.sh tests/unit` and `./tests/run.sh tests/integration/vault-sync.bats` | met | integration: 34 of 34 pass. Unit, run in a plain clone: 7 cases fail, and the same 7 fail on `origin/main` c55e4e4. They are `document-standard` 33 and 41, `plan-probes` 7, `research-clarify` 11, `sandbox-probe` 2 and 3, `test-hooks-tools-rename` 2. `plan-probes` 4 fails at random on both (4 of 25 runs on main) |
| D2 | lint: `./bin/doc-lint.sh --changed` | met | exit 0; `shellcheck` is not installed, so the script had no shell lint |
| D3 | no unrelated file in the commit | met | `git diff --cached --stat` lists the files of W-1 to W-8, the two checks and this plan |

## Verified current state

- `git pull --rebase --autostash` exits 0 when the autostash conflicts. It leaves the file `UU`, stages the clean files of the stash and keeps a stash entry · scratch clones, git 2.43.0 · 2026-12-26
- When a stashed file changes during the pull, the stash does not apply at all. Git exits 0 with no unmerged file, and every local edit is missing · scratch clones, `post-merge` hook · 2026-12-26
- After a conflict, `vault-sync.sh push <vault>` without paths commits the conflict markers and pushes them with `[ok]` · scratch clones · 2026-12-26
- `vault-sync.sh push <vault> <path>` commits every staged file, not only `<path>` (`bin/vault-sync.sh:169`) · scratch clones · 2026-12-26
- A file stays unmerged until `git add` runs on it; removing the markers is not enough · scratch clones · 2026-12-26
- The first parent of an autostash is the HEAD from before the pull, on the fast-forward and the rebase path · scratch clones · 2026-12-26
## Decisions

| decision | reason | record |
|----------|--------|--------|
| A new stash entry named `autostash` whose first parent is the HEAD from before the pull means the pull left edits behind | git gives no exit code, its message is translated, and worktrees share one stash list | local |
| The warning lists the files of that stash, and separately the files with conflict markers | a stash that does not apply at all leaves no conflicted file to name | local |
| A vault with an unresolved conflict refuses pull and push, and the warning prints the steps that end it | a push would publish the markers, and other sessions share the vault | local |
| Push commits only its given paths | a failed autostash leaves other sessions' files staged | local |
| The script leaves the conflicted files and the stash as git left them | the operator resolves conflicts, per `vault/indications/vault-git-never-raw.md` | local |
| Work in a new worktree `/home/kdabrow/workspace/vault-sync-unapplied` on branch `fix/vault-sync-unapplied-edits` from `origin/main` | the main checkout holds another session's uncommitted edits on `feat/gate-produced`, 9 commits behind | local |
## Scope & non-goals

Covers the sync script, its contract and three callers. Does not resolve conflicts automatically. The
repair of the vault that the silent failure hit is recorded in that private vault.

## Artifact lifecycles

| artifact | what requires it | who writes it | who reads it | missing or wrong |
|---|---|---|---|---|
| pull warning with file names and stash id | exit 1 row of `commands/_shared/vault-sync.md` | `bin/vault-sync.sh` pull | the command that pulled, which tells the operator and skips writes to the named files | without it the command prints only that the sync failed; the stash still holds the edits |
| conflict warning with files and closing steps | exit 1 row of `commands/_shared/vault-sync.md` | `bin/vault-sync.sh` pull and push | the operator, who runs the steps | without the steps every session's sync exits 1 until someone finds `git add` |
## Work items

| id | file (exact path) | action | tool | constraint | covers | verification | status |
|----|-------------------|--------|------|------------|--------|--------------|--------|
| W-1 | `/home/kdabrow/workspace/vault-sync-unapplied` | create the worktree and branch from `origin/main`; move this plan, its `.arch.md` and `.human.html` and the two checks there | Bash | leaves every other file of `/home/kdabrow/workspace/vault` alone | SC-1, SC-2 | `git -C /home/kdabrow/workspace/vault status --short` lists none of the moved files | DONE |
| W-2 | `tests/integration/vault-sync.bats` | add the seven cases T-1 to T-7 | Edit | names exactly as in `checks/vault-sync-unapplied-SC-1.sh`; file names and stash ids are matched on `[warn]` lines only | SC-1 | `./tests/run.sh tests/integration/vault-sync.bats`; T-1, T-2, T-5 and T-7 fail before W-3 | DONE |
| W-3 | `bin/vault-sync.sh` | add `assert_no_unresolved_conflict` (pull and push) and `report_unapplied_edits` (after every pull); commit with `-- <paths>` and limit the nothing-staged test to the same paths; update the exit 1 header text | Edit | never drops a stash, never resets a file; the dry run stays silent | SC-1, SC-2 | `checks/vault-sync-unapplied-SC-2.sh` | DONE |
| W-4 | `commands/_shared/vault-sync.md` | exit 1 row and rule 4: both cases (conflicted files; stash not applied at all), what to tell the operator, never drop the stash, skip writes to a named file, the steps that end the refusal | Edit | stays under 80 lines | SC-2 | `./bin/doc-lint.sh --changed` | DONE |
| W-5 | `commands/v-work/steps/05-commit-capture.md`, `commands/v-capture.md`, `commands/_shared/human-plan.md` | one sentence after each pull: when the pull names a file you are about to write, skip that write and report it as not done | Edit | points at `commands/_shared/vault-sync.md` | SC-2 | `./tests/run.sh tests/unit` | DONE |
| W-6 | `vault-guide.md` | exit 1 wording under `### Vault git sync — out-of-repo vaults` | Edit | one sentence | SC-2 | `./bin/doc-lint.sh --changed` | DONE |
| W-7 | `vault/features/vault-git-sync.md` | behaviour lines, gotcha, exit 1 row | Edit | current truth only | SC-1 | `./bin/doc-lint.sh --changed` | DONE |
| W-8 | `.claude-plugin/plugin.json` | version 1.23.0 | Edit | next minor after 1.22.0 | SC-2 | `./tests/run.sh tests/unit` | DONE |
## Rollback

- Script: revert the commit, or stay on plugin 1.22.0.
## Test plan

Integration tests in Docker against real git repos, in `tests/integration/vault-sync.bats`. SC-2 repeats
the failure on the host with the script itself.

## Test backlog

| id | source | kind | target (exact path) | intent | priority | disposition |
|----|--------|------|---------------------|--------|----------|-------------|
| T-1 | the report | integration | `tests/integration/vault-sync.bats` | a conflicting autostash exits 1, the warning names the file and the stash id, the stash stays | high | implement |
| T-2 | stash not applied at all | integration | `tests/integration/vault-sync.bats` | a `post-merge` hook writes a stashed file: exit 1, the warning names every stashed file | high | implement |
| T-3 | false alarm on a normal pull | integration | `tests/integration/vault-sync.bats` | a local edit to another file survives the pull, exit 0, no stash left | high | implement |
| T-4 | false alarm from another worktree | integration | `tests/integration/vault-sync.bats` | a side worktree at another commit stashes during the pull: exit 0 | medium | implement |
| T-5 | markers published by push | integration | `tests/integration/vault-sync.bats` | with an unresolved conflict, push exits 1 without paths and with a path, and the remote commit does not move | high | implement |
| T-6 | refusal that never ends | integration | `tests/integration/vault-sync.bats` | after the edit and `git add`, push exits 0 and the remote holds the resolved text | high | implement |
| T-7 | other sessions' staged files | integration | `tests/integration/vault-sync.bats` | push with one path leaves another staged file staged and out of the commit | high | implement |
| T-8 | false alarm from an older stash | integration | `tests/integration/vault-sync.bats` | a stash made before the pull is not reported, in a dry run and a real pull | high | implement |
| T-9 | aborted rebase | integration | `tests/integration/vault-sync.bats` | an aborted pull that also leaves edits behind names them | high | implement |
| T-10 | file names with spaces and accents | integration | `tests/integration/vault-sync.bats` | the warnings print the real name, and push by path publishes the file and a deletion | medium | implement |
| T-11 | branch without commits | integration | `tests/integration/vault-sync.bats` | pull brings the remote files and exits 0 | medium | implement |
| T-12 | file renamed with `git mv` | integration | `tests/integration/vault-sync.bats` | push with both paths publishes the rename | high | implement |
| T-13 | given path without files | integration | `tests/integration/vault-sync.bats` | an empty folder among the paths does not stop the other files | high | implement |

## Refs

- `vault/decisions/ADR-022-vault-git-autosync.md` — why one script owns vault git, and why no exit code stops a session.
- `vault/features/vault-git-sync.md` — the feature this changes.