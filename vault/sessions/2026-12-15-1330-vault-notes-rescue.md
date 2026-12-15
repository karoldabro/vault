---
type: session
project: vault
date: 2026-12-15
topic: vault-notes-rescue
files_touched: [bin/vault-unmerged.sh, scripts/staging-hook.sh, tests/unit/vault-unmerged.bats, tests/unit/staging-hook.bats, commands/v-capture.md, commands/v-work/steps/05-commit-capture.md, commands/v-team.md, checks/vault-notes-rescue-SC-1.sh, checks/vault-notes-rescue-SC-5.sh, checks/vault-notes-rescue-inventory.py]
decisions: []
tags: [session]
---

# vault-notes-rescue

## Goal

Rescue every in-repo vault note that was on no base branch into a pull request per repo, and stop a worktree removal or branch deletion from losing such notes again.

## Did

- Ran `checks/vault-notes-rescue-inventory.py` over the 13 clones with `vault_path: ./vault`: 422 rows, 260 uncommitted and 162 on unmerged branches.
- Excluded 126 files, listed with reasons in `vault/plans/2026-12-15-1330-vault-notes-rescue.excluded.tsv`: raw caption downloads, a regenerable narration render, pytest calibration logs, a hook-probe review record, and a base64 audio page.
- Opened rescue PRs on `docs/vault-rescue-2026-12-15` in 9 repos. The animation-studio branch (138 files) is committed at `/home/kdabrow/workspace/animation-studio-vault-rescue` and not pushed.
- Added `bin/vault-unmerged.sh` and the removal refusal in `scripts/staging-hook.sh`, and made `/v-capture`, `/v-work` and `/v-team` run `--pushed` at the close (PR https://github.com/karoldabro/vault/pull/5).
- Added `agent_control/vault_rescue.py` in agent-control, called before every factory worktree removal and release-branch deletion.

## Learned

- A note squash-merged into the base has a different commit, so `bin/vault-unmerged.sh` compares file content with each base branch, not commit ancestry.
- animation-studio's pre-push hook runs `make check`, which `origin/main` already fails, so no push to that repo passes its hook today.
- animation-studio's `vault/open-items.json` must equal what the committed database rebuilds; unfiled items went to `vault/reports/2026-12-15-open-items-not-in-studio-db.md` instead.
- The bats suite fails in a git worktree because Docker mounts a `.git` file that points outside the container; run it from a plain clone.

## Behaviors & rules

- an uncommitted file under `vault/` → `bin/vault-unmerged.sh` exits 1 and prints `uncommitted <path>`; edge: a file identical to a base branch's copy passes.
- a committed vault file whose content no base branch holds → exit 1, `unmerged <path>`; edge: the same content on `origin/main` after a squash merge → exit 0.
- `--pushed` → committed notes pass only when a remote branch holds HEAD and `gh pr list` finds an open pull request; uncommitted notes always fail.
- `git worktree remove`, `git branch -D` or `rm -r` of a worktree, or of a folder holding one, with notes at risk → `scripts/staging-hook.sh` exits 2 naming the files and the fix.
- a factory removal of a worktree with notes at risk → the notes go to origin `vault-rescue/<branch>-<stamp>` and the removal goes on.
- a worktree whose `.git` points into another repository → `vault_rescue.rescue` logs it and pushes nothing.

## Next

- The animation-studio rescue branch needs a push: `make check` on `origin/main` fails, so the pre-push hook refuses it.
- 67 existing vault files edited on unmerged branches were outside this rescue; `bin/vault-unmerged.sh` keeps refusing those branches' deletion.

## Refs

- [[../plans/2026-12-15-1330-vault-notes-rescue]] — the plan, with criteria evidence and the open items.
