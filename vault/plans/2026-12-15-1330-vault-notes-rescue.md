---
type: plan
project: vault
slug: 2026-12-15-1330-vault-notes-rescue
repos: [vault, agent-control, animation-studio, api.mistflare.studio, mistflare.studio, channels, creativevlc.com, episode-desk, kdabrow, social-lab, social-planner, vault-quality-gates]
status: executed
process_record:
arch_spec: 2026-12-15-1330-vault-notes-rescue.arch.md
human_plan: https://claude.ai/artifact/WdzJpy4wSLKx5Q6FfEom1u
session_of:
session:
tags: [plan]
---

# 2026-12-15-1330-vault-notes-rescue — plan

## Task

Every in-repo vault note that sits on no base branch reaches a pull request to its repo's integration
branch, and three guards stop the loss from recurring: `bin/vault-unmerged.sh`, a refusal in
`scripts/staging-hook.sh`, and a rescue push in agent-control before any job worktree removal.

Keywords: vault-unmerged, worktree remove, branch -D, rescue branch, in-repo vault, staging-hook.

## Open & deferred

- needs the operator: animation-studio's 138-file rescue branch `docs/vault-rescue-2026-12-15` is committed in `/home/kdabrow/workspace/animation-studio-vault-rescue` and not pushed. Its pre-push hook runs `make check`, which `origin/main` already fails (`test_picture_pace`, `test_treatment_mix`, two `test_a_guard_writes_down_what_it_refused` cases, `make architecture`). Push it with `--no-verify`, or fix main first. SC-5 fails until it is on origin.
- needs the operator: the rescued `vault/checks/hk-shorts-render-all.sh` names a channel and adds one `check-layer` refusal to `make architecture` in animation-studio.
- needs the operator: merge the 11 rescue PRs and https://github.com/karoldabro/vault/pull/5; the hook refuses removals only after PR 5 merges into `/home/kdabrow/workspace/vault`.
- open: 67 existing vault files edited on unmerged branches (118 branch-file pairs, list at `/tmp/claude-1000/s/665687850613/scratchpad/edited.tsv`) are outside this rescue, which covered added files. `bin/vault-unmerged.sh` lists them, so deleting those branches stays refused until the edits merge or the branch is dropped by hand.

## Open questions

| id | question | blocks | searched | status | answer |
|----|----------|--------|----------|--------|--------|
| Q1 | Does a pushed branch with an open PR pass the removal guard? | no | task text Part 2.1 and 2.5 | defaulted | No: the removal guard passes only after merge; `--pushed` mode accepts a pushed branch with an open PR, and `/v-capture` uses that mode |

## Success criteria

| id | criterion | kind | how | check | expect | verdict | evidence |
|----|-----------|------|-----|-------|--------|---------|----------|
| SC-1 | WHEN `tests/unit/vault-unmerged.bats` runs THE SYSTEM SHALL pass: exit 1 listing an uncommitted vault file, exit 1 listing a committed vault file on no base branch, exit 0 after the commit reaches `origin/main`, exit 0 for a repo with no `vault/` | behaviour | command | `checks/vault-notes-rescue-SC-1.sh` | MET | `checks/vault-notes-rescue-SC-1.sh` exited 0 · ok 14 a path that is not a git worktree is a usage error |
| SC-2 | WHEN `tests/unit/staging-hook.bats` runs THE SYSTEM SHALL pass: `git worktree remove`, `git branch -D` and `rm -rf <worktree>` exit 2 naming the file and the fix while a vault note is unmerged, and exit 0 once it is merged | behaviour | command | `checks/vault-notes-rescue-SC-2.sh` | MET | `checks/vault-notes-rescue-SC-2.sh` exited 0 · ok 27 allows removal once the vault note is merged |
| SC-3 | WHEN the real `scripts/staging-hook.sh` judges `git worktree remove` of a scratch worktree holding an uncommitted `vault/` note THE SYSTEM SHALL exit 2, and SHALL exit 0 after the note is committed and pushed to the scratch remote's `main` | delivery | command | `checks/vault-notes-rescue-SC-3.sh` | MET | `checks/vault-notes-rescue-SC-3.sh` exited 0 ·   OK    passed after merge, and the worktree was removed |
| SC-4 | WHEN agent-control removes a job worktree holding an unmerged `vault/` note THE SYSTEM SHALL push the note to `vault-rescue/<branch>` on the remote, log the ref, and only then remove the folder | delivery | command | `checks/vault-notes-rescue-SC-4.sh` | MET | `AGENT_CONTROL_TREE=/home/kdabrow/workspace/agent-control-vault-guard checks/vault-notes-rescue-SC-4.sh` · Ran 9 tests OK; full suite exit 0 |
| SC-5 | WHEN the inventory script reruns after the rescue PRs exist THE SYSTEM SHALL list no vault file that is absent from both its rescue branch and the excluded list | delivery | command | `checks/vault-notes-rescue-SC-5.sh` | FAILED | `checks/vault-notes-rescue-SC-5.sh` exit 1 · every repo complete except animation-studio: 212 rows LOST until its branch is pushed |

## Definition of done

| id | line | state | evidence |
|----|------|-------|----------|
| D1 | tests: `./tests/run.sh tests/unit` in this repo | met | 1211 run; the same 7 fail on `59dab6d` main (295, 303, 616, 818, 869, 870, 954/960) |
| D2 | tests: `bin/test-safe.sh` (whole suite) in `/home/kdabrow/workspace/agent-control-vault-guard` | met | exit 0, leftovers 0 |
| D3 | lint: `./bin/doc-lint.sh --changed` | met | exit 0 |

## Enforcement states

| id | ruling | state | mechanism |
|----|--------|-------|-----------|
| E1 | a worktree or branch holding unmerged vault notes is not removed by an agent | HALF-BUILT: live after PR 5 merges | `scripts/staging-hook.sh` calls `bin/vault-unmerged.sh` |
| E2 | the factory never deletes unmerged vault notes | HALF-BUILT: live after agent-control main is pushed | agent-control `vault_rescue.py` called before each removal |
| E3 | a capture ends with its notes pushed on a branch with an open PR | PROSE | `commands/v-capture.md` Step 5 runs `bin/vault-unmerged.sh --pushed` |

## Verified current state

- 13 clones keep `vault_path: ./vault`; `animation-studio-amm3d-s2` and `social-lab-silent` are local clones of `animation-studio` and `social-lab` · `git remote get-url origin` · 2026-12-15
- 422 inventory rows: 260 uncommitted, 162 branch-only · `/tmp/claude-1000/s/665687850613/scratchpad/inventory.py` · 2026-12-15
- `~/.claude/hooks/staging-hook.sh` links to `/home/kdabrow/workspace/vault/scripts/staging-hook.sh` · `ls -la` · 2026-12-15
- `d5a2f9f` in api.mistflare.studio changes only `quality/baseline.tsv`; the nightly baseline `15fca86` (2026-12-14) replaced that file on `origin/main` and `origin/development`; `origin/fix/meta-read-insights-optional` already holds `d5a2f9f` · `git branch -a --contains` · 2026-12-15
- agent-control removes worktrees in `delivery.remove_worktree_folder`, `cleanup_guard.act`, `unblocker/classify.py`, `env_deploy.py`, `env_merge.py`, `mobile_release/gh.py`, and deletes a branch in `mobile_release/ship.py` · grep · 2026-12-15

## Decisions

| decision | reason | record |
|----------|--------|--------|
| The factory rescues and continues; it never blocks a removal | a guard that stops a legitimate factory run is the defect | local |
| A rescue is a commit built with a temporary index on top of `HEAD`, kept as `refs/vault-rescue/<branch>` locally and pushed to `vault-rescue/<branch>` | the worktree, its index and its branch stay untouched, and the local ref survives a failed push | local |
| Base branches are `origin/development`, `origin/main`, `origin/master` | the task names them | local |

## Scope & non-goals

Covers the 13 clones listed above. Does not merge any rescue PR, delete any worktree, branch, stash or
file, or touch vaults under `~/vault/`.

## Artifact lifecycles

| artifact | what requires it | who writes it | who reads it | missing or wrong |
|---|---|---|---|---|
| `bin/vault-unmerged.sh` exit code and file list | `scripts/staging-hook.sh`, `commands/v-capture.md` Step 5, agent-control `vault_rescue.py` | `bin/vault-unmerged.sh` | the hook, the capture step, the factory | missing script: hook passes and prints nothing; exit 2 on a usage error |
| `vault-rescue/<branch>` remote branch | the operator recovering a removed worktree's notes | agent-control `vault_rescue.py` | the operator | push failure: the local `refs/vault-rescue/<branch>` holds the commit and the log line says so |
| `docs/vault-rescue-2026-12-15` PR per repo | the operator's merge | this session | the operator | a repo without a PR keeps its notes only on this machine |

## Work items

| id | file (exact path) | action | tool | constraint | covers | verification | status |
|----|-------------------|--------|------|------------|--------|--------------|--------|
| W1 | `/home/kdabrow/workspace/vault-unmerged-guard/bin/vault-unmerged.sh` | create | Write | read-only git; exit 0 clean, 1 unmerged, 2 usage | SC-1 | `tests/unit/vault-unmerged.bats` | DONE |
| W2 | `/home/kdabrow/workspace/vault-unmerged-guard/tests/unit/vault-unmerged.bats` | create | Write | Docker via `tests/run.sh` | SC-1 | `checks/vault-notes-rescue-SC-1.sh` | DONE |
| W3 | `/home/kdabrow/workspace/vault-unmerged-guard/scripts/staging-hook.sh` | refuse `git worktree remove`, `git branch -D`, `rm -rf` of a worktree when W1 exits 1 | Edit | missing W1 → pass | SC-2, SC-3 | `tests/unit/staging-hook.bats` | DONE |
| W4 | `/home/kdabrow/workspace/vault-unmerged-guard/tests/unit/staging-hook.bats` | add cases | Edit | | SC-2 | `checks/vault-notes-rescue-SC-2.sh` | DONE |
| W5 | `/home/kdabrow/workspace/vault-unmerged-guard/commands/v-capture.md` | Step 5: run `bin/vault-unmerged.sh --pushed` | Edit | | SC-5 | doc-lint | DONE |
| W6 | `/home/kdabrow/workspace/vault-unmerged-guard/commands/v-work/steps/05-commit-capture.md` | §5.1: run `bin/vault-unmerged.sh --pushed` after delivery | Edit | `/v-team` Step 6 reads this file | SC-5 | doc-lint | DONE |
| W7 | `/home/kdabrow/workspace/vault-unmerged-guard/commands/v-team.md` | Step 6 addendum names the check | Edit | | SC-5 | doc-lint | DONE |
| W8 | `/home/kdabrow/workspace/vault-unmerged-guard/checks/vault-notes-rescue-SC-1.sh` … `SC-5.sh` | create | Write | | SC-1..SC-5 | `bin/gate.sh verdict --run` | DONE |
| W9 | `<agent-control worktree>/agent_control/vault_rescue.py` | create: `rescue(path, log)` | Write | never raises into the caller | SC-4 | `tests/test_vault_rescue.py` | DONE |
| W10 | `<agent-control worktree>/agent_control/delivery.py`, `cleanup_guard.py`, `unblocker/classify.py`, `env_deploy.py`, `env_merge.py`, `mobile_release/gh.py`, `mobile_release/ship.py` | call W9 before each removal | Edit | | SC-4 | `tests/test_vault_rescue.py` | DONE |
| W11 | `<agent-control worktree>/tests/test_vault_rescue.py` | create | Write | real git in a temp dir | SC-4 | `bin/test-safe.sh tests.test_vault_rescue` | DONE |
| W12 | one worktree per repo at `/home/kdabrow/workspace/<repo>-vault-rescue` on `docs/vault-rescue-2026-12-15` | copy, merge by hand, commit, push, PR | Bash | read every file; exclude secrets and scratch output | SC-5 | `gh pr view` | BLOCKED: animation-studio not pushed |

## Rollback

Close a rescue PR and delete its branch to undo it; the source files stay where they were. Revert the
framework and agent-control commits to remove the guards.

## Test plan

Bats in Docker for W1 and W3, with real git repositories and a bare remote under `$BATS_TEST_TMPDIR`.
Python unittest with real git for W9.

## Test backlog

| id | source | kind | target (exact path) | intent | priority | disposition |
|----|--------|------|---------------------|--------|----------|-------------|
| T1 | SC-1 | unit | `tests/unit/vault-unmerged.bats` | uncommitted, committed-unmerged, merged, no vault | high | |
| T2 | SC-2 | unit | `tests/unit/staging-hook.bats` | three verbs refused, merged passes | high | |
| T3 | SC-4 | unit | `tests/test_vault_rescue.py` | rescue ref pushed, worktree untouched, push failure keeps local ref | high | |

## Refs

- `scripts/staging-hook.sh` — the Bash guard this plan extends.
- `commands/v-capture.md` — the capture step that must end with pushed notes.
