---
type: arch-spec
profile: harness
plan: 2026-12-26-1748-vault-sync-unapplied-edits
tags: [arch-spec]
---

# 2026-12-26-1748-vault-sync-unapplied-edits — architecture spec

## File tree

```text
bin/vault-sync.sh                             existing, pull reports edits it could not put back; pull and push refuse an unresolved conflict; push commits only its paths
commands/_shared/vault-sync.md                existing, names both new exit 1 cases and what to do
commands/v-work/steps/05-commit-capture.md    existing, one sentence after the pull
commands/v-capture.md                         existing, one sentence after the pull
commands/_shared/human-plan.md                existing, one sentence after the pull
vault-guide.md                                existing, exit 1 wording
tests/integration/vault-sync.bats             existing, seven new cases
vault/features/vault-git-sync.md              existing, behaviour and gotcha
.claude-plugin/plugin.json                    existing, version 1.23.0
checks/vault-sync-unapplied-SC-1.sh           new
checks/vault-sync-unapplied-SC-2.sh           new```

## Files

| path | new | purpose | loaded |
|------|-----|---------|--------|
| bin/vault-sync.sh | no | pulls and pushes an out-of-repo vault and reports the result as an exit code | on-demand |
| commands/_shared/vault-sync.md | no | tells every command what to do with each exit code | on-demand |
| commands/v-work/steps/05-commit-capture.md | no | commits the work and closes the session | on-demand |
| commands/v-capture.md | no | writes the session note and the indexes | on-demand |
| commands/_shared/human-plan.md | no | publishes the page of a plan | on-demand |
| vault-guide.md | no | describes the framework, including vault sync | on-demand |
| tests/integration/vault-sync.bats | no | proves the script against real git repos | never-by-agent |
| vault/features/vault-git-sync.md | no | feature dossier of vault sync | on-demand |
| .claude-plugin/plugin.json | no | plugin manifest; the version decides what an update installs | never-by-agent |
| checks/vault-sync-unapplied-SC-1.sh | yes | decides SC-1 | never-by-agent |
| checks/vault-sync-unapplied-SC-2.sh | yes | decides SC-2 | never-by-agent |
## Data flow

```mermaid
flowchart TD
    A["vault-sync.sh pull"] -->|"unresolved conflict already there"| R["exit 1: files and closing steps"]
    A -->|"HEAD and stash ids before"| B["git pull --rebase --autostash"]
    B -->|"stash ids after"| C{"new stash made from the old HEAD?"}
    C -->|"no"| D["exit 0"]
    C -->|"yes"| E["exit 1: stashed files, conflicted files, stash id"]
    E --> F["command tells the operator and skips writes to those files"]
    G["vault-sync.sh push"] -->|"unresolved conflict"| R
    G -->|"no conflict"| H["commit only the given paths, then push"]
```

## Interfaces

| interface | method | params | returns | throws | layer |
|-----------|--------|--------|---------|--------|-------|
| vault-sync.sh | pull | vault: path | exit code; 1 also when local edits stayed in a stash | - | cli |
| vault-sync.sh | push | vault: path, subject: string, paths: path[] | exit code; 1 also when a file holds an unresolved conflict | - | cli |
| vault-sync.sh | assert_no_unresolved_conflict | top: path | 0, or 1 after a warning with the files and the closing steps | - | function |
| vault-sync.sh | report_unapplied_edits | top: path, head_before: string, stashes_before: string | 0, or 1 after a warning with the stashed files, the conflicted files and the stash id | - | function |

## Load order

| trigger | loads | tokens-max |
|---------|-------|------------|
| a command pulls or pushes a vault | commands/_shared/vault-sync.md | 1800 |

## Reuse map

| need | existing symbol | decision | reason |
|------|-----------------|----------|--------|
| refuse to sync a vault caught mid-operation | bin/vault-sync.sh assert_no_operation_in_progress | extend | the conflict check is called at the same two places |
| print a warning | lib/installers.sh warn | reuse | prints to stderr in the script's format |
| build two clones in a test | tests/integration/vault-sync.bats make_vault_with_remote, make_peer | reuse | already build a vault, a remote and a second clone |
| detect a failed autostash | - | new | searched `bin/`, `lib/` and `scripts/` for autostash and stash; only the pull line uses it |

## Size budgets

| path | max lines |
|------|-----------|
| bin/vault-sync.sh | 310 |
| commands/_shared/vault-sync.md | 80 |
| tests/integration/vault-sync.bats | 560 |

## Config points

n/a: the check always runs; `vault_autosync: false` already turns all vault sync off
