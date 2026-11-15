---
type: feature
project: vault
slug: session-delivery
status: in_progress
owners: []
tags: [feature, delivery, pull-requests]
---

# session-delivery

## Scope
A session in a repo that declares delivery targets starts on its own branch and, at close, pushes it and opens one pull request per target. Never merges a pull request. A repo without `pr_targets` keeps the old behaviour: no branch is cut and nothing is pushed.

## Contracts
| item | where | shape |
|------|-------|-------|
| delivery keys | repo `VAULT.md`, read from `origin/<origin HEAD>` | `pr_base`, `pr_targets: <target>=<pattern>, ...` with `{branch}`, `pr_protected`, `pr_setup_command`, `pr_drift_warn` |
| pins | session plan frontmatter | the same keys, written by `bin/deliver.sh <repo> --plan --record <plan>` at approval |
| token | `~/vault/_global/config.md` | `pr_token.<host>/<workspace>: <file under ~/.keys/>` |
| session branch | `bin/session-branch.sh <repo> <master>#<id>` | exits 0, 1 refused, 2 unreadable, 3 dependency conflict, 7 origin unreadable |
| delivery | `bin/deliver.sh <repo> --session <plan> [--continue <t> [--draft]]` | exits 0–7; last line `evidence: <sha>; branch: <name>; <target> <url>; ...` |
| where it landed | `bin/deliver.sh <repo> --where <master>#<id>` | `deployed: <target> yes\|no\|unknown` |
| key reader, merge classifier | `lib/pr-config.sh` | `pr_config_read`, `pr_targets_parse`, `pr_protected_check`, `pr_pin_line`, `pr_merge` |
| forge calls | `lib/forge-pr.sh` | `forge_pr_origin`, `forge_pr_token_check`, `forge_pr_find`, `forge_pr_open`, `forge_pr_state` |
| row readers | `lib/master-check.sh` | `master_row`, `evidence_field`, `master_repo_path` |

The step text that acts on the exits: `commands/v-work/steps/04-execute.md` §4.1 and `commands/v-work/steps/05-commit-capture.md` §5.1.

## Behaviors & rules
- origin sets no `pr_targets` → `deliver.sh` exits 0, pushes nothing, prints `evidence: <sha>`.
- pins absent or differing from origin → exit 1 before any push; spacing and order differences pass.
- a session branch or resolved name equal to base, a target or a `pr_protected` name → exit 1, zero pushes.
- an open pull request from the resolved name titled for another session → exit 1 before the first push.
- conflict → exit 3 with files; `--continue <target>` concludes the staged merge, opens that target, then the rest.
- `pre-merge-commit` refusal → merge aborted, exit 6; a refused commit under `--continue` → exit 6 keeping the index.
- Bitbucket token not a regular one-line file under a real `~/.keys/`, mode not 400/600, or holding a character outside `A-Za-z0-9._~+/=-` → exit 2 before any push.
- `--where`: ancestor of the target or pull request merged → `yes`; tip or forge unreadable → `unknown`.
- `session-branch.sh`: protected branch or detached HEAD → cut from `origin/<pr_base>`; only `done` rows in the same git repo are merged; a `branch:` value that is no branch name → exit 1.

## Coupling
- device-tests (M3) and digitally-core (M5) declare `pr_targets` on their default branch; until that merge lands, delivery there pushes nothing.

## Gotchas
- `git remote get-url` applies `insteadOf`; the forge is detected from the raw `remote.origin.url`.
- Git refuses a pathspec commit during a merge, and the staging hook refuses a commit without one, so both scripts conclude a resolved merge themselves.
- A plan-cell value passed to `git fetch` must be validated with `check-ref-format` and given as `refs/heads/<name>`, or a leading `-` becomes an option.
- Bitbucket's pull request list omits drafts unless the query names `draft`.

## Sessions
- [[../sessions/2026-11-15-1833-master-close-delivery-m2]]
