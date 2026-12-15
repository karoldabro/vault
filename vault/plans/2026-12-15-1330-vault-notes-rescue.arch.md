---
type: arch-spec
profile: harness
plan: 2026-12-15-1330-vault-notes-rescue
tags: [arch-spec]
---

# Vault notes rescue — architecture spec

Structure for `2026-12-15-1330-vault-notes-rescue.md` in this repo. The agent-control change is W9–W11 of the plan. `commands/_shared/architecture-spec.md` owns the rules.

## File tree

```text
bin/vault-unmerged.sh                                 new, the check
scripts/staging-hook.sh                               existing, refuses removal on a failed check
tests/unit/vault-unmerged.bats                        new
tests/unit/staging-hook.bats                          existing, removal cases
commands/v-capture.md                                 existing, Step 5 runs the check
commands/v-work/steps/05-commit-capture.md            existing, §5.1 runs the check
commands/v-team.md                                    existing, Step 6 names the check
checks/vault-notes-rescue-SC-1.sh                     new
checks/vault-notes-rescue-SC-2.sh                     new
checks/vault-notes-rescue-SC-3.sh                     new
checks/vault-notes-rescue-SC-4.sh                     new
checks/vault-notes-rescue-SC-5.sh                     new
checks/vault-notes-rescue-inventory.py                new, lists at-risk vault files
```

## Files

| path | new | purpose | loaded |
|------|-----|---------|--------|
| bin/vault-unmerged.sh | yes | lists vault files not on a base branch | on-demand |
| scripts/staging-hook.sh | no | PreToolUse Bash guard | always |
| tests/unit/vault-unmerged.bats | yes | tests for vault-unmerged.sh | on-demand |
| tests/unit/staging-hook.bats | no | tests for staging-hook.sh | on-demand |
| commands/v-capture.md | no | the /v-capture command | on-demand |
| commands/v-work/steps/05-commit-capture.md | no | /v-work commit step | on-demand |
| commands/v-team.md | no | the /v-team command | on-demand |
| checks/vault-notes-rescue-SC-1.sh | yes | decides SC-1 | on-demand |
| checks/vault-notes-rescue-SC-2.sh | yes | decides SC-2 | on-demand |
| checks/vault-notes-rescue-SC-3.sh | yes | decides SC-3 | on-demand |
| checks/vault-notes-rescue-SC-4.sh | yes | decides SC-4 | on-demand |
| checks/vault-notes-rescue-SC-5.sh | yes | decides SC-5 | on-demand |
| checks/vault-notes-rescue-inventory.py | yes | inventory used by SC-5 | on-demand |

## Data flow

```mermaid
flowchart LR
    A["Bash tool call"] -->|"command, cwd"| B["staging-hook.sh"]
    B -->|"worktree path"| C["vault-unmerged.sh"]
    C -->|"exit code, file list"| B
    D["/v-capture Step 5"] -->|"worktree, --pushed"| C
    E["agent-control vault_rescue.py"] -->|"worktree"| C
```

## Interfaces

| interface | input | output |
|-----------|-------|--------|
| `bin/vault-unmerged.sh [--pushed] <worktree>` | a worktree path | exit 0 clean · 1 unmerged, one `uncommitted <path>` or `unmerged <path>` line each on stdout · 2 usage |
