---
type: session
project: vault
date: 2026-12-26
topic: vault-sync-unapplied-edits
files_touched: [bin/vault-sync.sh, tests/integration/vault-sync.bats, commands/_shared/vault-sync.md, commands/_shared/human-plan.md, commands/v-capture.md, commands/v-work/steps/05-commit-capture.md, vault-guide.md, vault/features/vault-git-sync.md, .claude-plugin/plugin.json, checks/vault-sync-unapplied-SC-1.sh, checks/vault-sync-unapplied-SC-2.sh]
decisions: []
tags: [session]
---

# vault-sync-unapplied-edits

## Goal

Make `bin/vault-sync.sh` report local edits that a pull could not put back.

## Did

- Changed `bin/vault-sync.sh`: `pull` exits 1 and names the files and the stash; `pull` and `push` refuse a vault with unresolved conflicts; `push` commits only its given paths. Plugin version 1.23.0.
- Repaired the vault that the silent failure hit. The record is in that private vault.
- Filed `vault/reports/2026-12-26-1930-plan-probe-check-fails-at-random.md`.

## Learned

- `git pull --rebase --autostash` exits 0 when the stash does not go back. After a conflict it leaves conflict markers. When a stashed file changed during the pull, it applies nothing and leaves no conflicted file.
- Git names that stash `autostash` in every language, while the message about it is translated.
- `git commit -- <path>` fails for a path that holds no file git knows, such as an empty folder. `git add` accepts the same path.
- `git add` refuses the old name of a file renamed with `git mv`.
- `git diff --name-only` hides the old name of a rename unless `--no-renames` is given.
- A commit that a vault's check refuses leaves the file staged in the shared folder. Another session's plain `git commit` would then publish it.
- The unit tests that use git fail inside a git worktree, because the test container cannot reach the worktree's git data. Run them in a plain clone.
- `checks/plan-probe-SC-4.sh` fails at random: `grep -q` closes the pipe early and `pipefail` counts that as a failure. It failed 4 of 25 runs on `origin/main`.

## Behaviors & rules

- a pull cannot put the stashed local edits back → exit 1, and the warning names the files and the stash id. Edge: a stash that another worktree makes meanwhile is not reported.
- a file has an unresolved conflict → `pull` and `push` exit 1 and publish nothing; edge: after the edit and `git add`, both work again.
- `push` with paths → commits only the staged files under those paths; edge: files that another session staged stay staged.
- `push` with the old and the new path of a `git mv` → publishes the rename.
- `push` with an empty folder among its paths → publishes the other paths.

## Next

- Merge `fix/vault-sync-unapplied-edits` and update the plugin. Until then sessions run 1.22.0, which hides the failure.
- `commands/_shared/vault-sync.md` tells a session to skip writes to a file the warning names. No test covers that a command does it.
## Refs

- [[../plans/2026-12-26-1748-vault-sync-unapplied-edits]]
- [[../features/vault-git-sync]]
- [[../decisions/ADR-022-vault-git-autosync]]
