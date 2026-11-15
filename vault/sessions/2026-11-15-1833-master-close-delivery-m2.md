---
type: session
project: vault
date: 2026-11-15
topic: master-close-delivery M2 — session branch, per-target pull requests, close wiring
continues: [[2026-11-15-1730-master-close-delivery-m1]]
files_touched: [bin/deliver.sh, bin/session-branch.sh, lib/pr-config.sh, lib/forge-pr.sh, lib/master-check.sh, bin/gate.sh, bin/pm-plan.sh, commands/v-work/steps/04-execute.md, commands/v-work/steps/05-commit-capture.md, commands/_shared/feature-pickup.md, commands/v-team.md, commands/v-team/steps/03-propose-loop.md, commands/v-work/steps/03-propose.md, commands/v-pm.md, templates/VAULT.md, vault-guide.md, lib/shared-module-rules.tsv, vault/check-budget.md, checks/master-close-delivery-C3.sh, checks/master-close-delivery-C4.sh, checks/master-close-delivery-tests.sh, checks/master-close-delivery-goal.sh, tests/unit/deliver.bats, tests/unit/session-branch.bats, tests/unit/master-close-checks.bats, tests/fixtures/delivery/git.bash]
decisions: []
tags: [session, v-team, delivery, pull-requests, master-plan]
---

# master-close-delivery M2 — session branch, per-target pull requests, close wiring

## Goal
Build session M2 of `vault/plans/2026-11-15-1253-master-close-delivery.md`: a session starts on its own branch and its close opens one pull request per target the repo declares, with no operator prompt after approval.

## Did
- `lib/pr-config.sh` reads `pr_base`, `pr_targets`, `pr_protected`, `pr_setup_command`, `pr_drift_warn` from `origin/<origin HEAD>:VAULT.md` (fallback `ls-remote --symref`); `pr_targets_parse` is shared with `gate.sh config`; `pr_merge` classifies a failed merge (0, 3 conflict, 6 refused).
- `bin/session-branch.sh` keeps or cuts the session branch and merges `done` same-repo dependencies; §4.1 is its one home.
- `bin/deliver.sh` checks pins and collisions, then pushes the session branch. Per target it cuts a branch, merges in a state-dir worktree, pushes without force and finds or opens the pull request. Modes: `--continue`, `--draft`, `--plan --record`, `--where`. Its last line is `evidence: <sha>; branch: <name>; <target> <url>; ...`.
- `lib/forge-pr.sh`: `gh --repo` on GitHub; Bitbucket Cloud via `curl -q --config -` with the token streamed from `~/.keys`, `jq --arg` bodies, `--data-urlencode` queries over both draft states.
- `pm-plan.sh set` refuses a newline; `master_row`, `evidence_field`, `master_repo_path` in `lib/master-check.sh`.
- Close §5.1 runs delivery in the background with one action per exit; approval Impact lines come from `deliver.sh --plan`; push rule renamed. Plugin 1.19.0.
- 27 backlog tests (MCD-T12..T38), each failing against a seeded break; C1–C4 MET. Commits `e308cef`, `adda9fd`, `ad31204`.

## Learned
- `pm-plan.sh set` used to keep only the first line of a newline value while every gate passed.
- `git remote get-url` applies `insteadOf`; read `remote.origin.url` raw to detect the forge.
- Git refuses `git commit -- <path>` during a merge, and the staging hook refuses a commit without a pathspec, so a script must conclude a resolved merge itself.
- A refusing `pre-merge-commit` hook and a conflict both make `git merge` exit 1; `git ls-files -u` tells them apart.
- Bash 5.2 `patsub_replacement` expands an unquoted `&` in `${v//pat/rep}`.
- A `git fetch origin "$value"` with a value from a plan cell runs `--upload-pack`; validate with `check-ref-format` and pass `refs/heads/<name>`.
- Bitbucket Cloud's pull request list omits drafts unless the query names `draft`.
- `gate.sh all --phase close` refuses criteria owned by later sessions of a shared master (missing check scripts), so a master that is its own session plan cannot pass it until the last session.
- `checks/plan-probe-SC-4.sh:51` pipes into `grep -qx` under pipefail and fails about one run in three, on the host too.

## Behaviors & rules
- origin's `VAULT.md` sets no `pr_targets` → `deliver.sh` exits 0, pushes nothing, prints `evidence: <sha>`.
- session plan without pinned keys, or pins differing from origin (spacing and order ignored) → exit 1 before any push.
- session branch or resolved name equals base, a target or `pr_protected` → exit 1, zero pushes.
- an open pull request from the resolved name titled for another session → exit 1 before the first push.
- conflict → exit 3 listing files; `--continue <target>` after staging concludes the merge, opens that target, then the rest; a refused commit there exits 6 keeping the index.
- `pre-merge-commit` refusal → `merge --abort`, exit 6; untracked files blocking the merge → exit 6 naming them.
- Bitbucket token outside `~/.keys/`, symlinked root, not a regular file, mode other than 400/600, more than one line, or a character outside `A-Za-z0-9._~+/=-` → exit 2 before any push.
- `--where`: tip ancestor of `origin/<target>` or pull request `merged` → `yes`; tip or forge unreadable → `unknown`.
- `session-branch.sh`: protected or detached HEAD → cut `<brief name>` from `origin/<pr_base>`; MERGE_HEAD on a protected branch → exit 1; a dependency `repo` cell that is no git repo → exit 2.

## Next
- M3 (device-tests targets and page) and M5 (digitally-core onboarding) are runnable once 1.19.0 is installed and the operator's Bitbucket token row exists; M4 waits on the runtime-limit row.
- Out of scope, offered as reports: the close gate's handling of later sessions' criteria; the `plan-probe-SC-4.sh` pipe.

## Refs
- [[2026-11-15-1730-master-close-delivery-m1]]
- [[../plans/2026-11-15-1253-master-close-delivery]]
- [[../features/v-pm]]
