---
type: arch-spec
profile: harness
plan: 2026-12-10-1117-vault-repo-backup
tags: [arch-spec]
---

# Vault repo backup — architecture spec

Structure for `2026-12-10-1117-vault-repo-backup.md` in this repo. The hook change in `/home/kdabrow/workspace/vault-quality-gates` is W7–W10 of the plan. `commands/_shared/architecture-spec.md` owns the rules.

## File tree

```text
bin/vault-remote.sh                                   new, check and attach
bin/vault-init.sh                                     existing, refuses without a remote, calls attach
lib/installers.sh                                     existing, doctor row
commands/v-init.md                                    existing, flags and the operator question
tests/integration/vault-remote.bats                   new
tests/integration/vault-init.bats                     existing, refusal cases
commands/_shared/vault-sync.md                        existing, exit 3 and 5 rows
setup.sh                                              existing, onboarding hint
checks/vault-repo-backup-SC-1.sh                      new
checks/vault-repo-backup-SC-2.sh                      new
checks/vault-repo-backup-SC-3.sh                      new
checks/vault-repo-backup-SC-4.sh                      new
```

## Files

| path | new | purpose | loaded |
|------|-----|---------|--------|
| bin/vault-remote.sh | yes | lists vaults without git or a remote; gives one a repo and a remote | on-demand |
| bin/vault-init.sh | no | creates a project vault | on-demand |
| lib/installers.sh | no | setup and doctor helpers | on-demand |
| commands/v-init.md | no | the /v-init command | on-demand |
| tests/integration/vault-remote.bats | yes | tests for vault-remote.sh | on-demand |
| tests/integration/vault-init.bats | no | tests for vault-init.sh | on-demand |
| commands/_shared/vault-sync.md | no | vault sync contract | on-demand |
| setup.sh | no | installer | on-demand |
| checks/vault-repo-backup-SC-1.sh | yes | decides SC-1 | on-demand |
| checks/vault-repo-backup-SC-2.sh | yes | decides SC-2 | on-demand |
| checks/vault-repo-backup-SC-3.sh | yes | decides SC-3 | on-demand |
| checks/vault-repo-backup-SC-4.sh | yes | decides SC-4 | on-demand |

## Data flow

```mermaid
flowchart LR
    A["/v-init"] -->|"--remote url | --create-remote owner/name"| B["vault-init.sh"]
    B -->|"vault dir, remote"| C["vault-remote.sh attach"]
    C -->|"exit code"| B
    D["setup.sh --doctor"] -->|"VAULT_HOME"| E["vault-remote.sh check"]
    E -->|"slug and reason lines, exit code"| D
    F["Bash tool call"] -->|"command, cwd"| G["guard_bash.py check_push"]
    G -->|"repo"| H["deploy_branches()"]
    H -->|"set of branch names"| G
```

## Interfaces

| interface | method | params | returns | throws | layer |
|-----------|--------|--------|---------|--------|-------|
| vault-remote.sh | check | vault_home: path | exit 0 all backed up, 1 some not, 2 usage | - | cli |
| vault-remote.sh | attach | vault: path, remote: string | exit 0 pushed, 1 git or gh failed, 2 usage, 4 in-repo vault | - | cli |
| vault-init.sh | main | remote: string, create_remote: string | exit 0 created and pushed, 1 push failed, 3 refused | - | cli |
| guard_bash.py | deploy_branches | repo: path | set of branch names | - | hook |

## Load order

| trigger | loads | tokens-max |
|---------|-------|------------|
| every Bash tool call | guard_bash.py | 0 |
| /v-init | commands/v-init.md | 1500 |

## Reuse map

| need | existing symbol | decision | reason |
|------|-----------------|----------|--------|
| logging and dry run | lib/installers.sh run, info, warn, ok | reuse | vault-sync.sh uses the same seam |
| in-repo detection | vault-sync.sh vault_toplevel | new | vault-sync.sh is a script with a main, not a library |
| reading the committed file | gated.py push_unguarded | extend | same HEAD-only rule, a second file |

## Size budgets

| path | max lines |
|------|-----------|
| bin/vault-remote.sh | 200 |
| bin/vault-init.sh | 440 |

## Config points

| key | file | default |
|-----|------|---------|
| VAULT_HOME | environment | ~/vault |
