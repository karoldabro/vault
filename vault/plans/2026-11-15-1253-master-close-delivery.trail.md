---
type: trail
project: vault
plan: 2026-11-15-1253-master-close-delivery
tags: [trail, record]
---

# 2026-11-15-1253-master-close-delivery — process record

Record class. Its contract document is `plans/2026-11-15-1253-master-close-delivery.md`.

## Decisions & trade-offs

| decision | alternative rejected | why it lost |
|---|---|---|
| Per-target branch cut from the target with the session merged in | merge locally into main and leave pushing to the operator | the operator directed three pull requests per session, cut per environment |
| Merge the whole session branch into `dev-`/`stg-` branches, with a drift line | cherry-pick only the session's own commits | the operator's direction names a merge; cherry-picking is offered as the alternative in `## Open & deferred` row 1 |
| `pr_targets` read from `origin/<pr_base>:VAULT.md` and pinned at approval | read from the session's working tree | a worktree cut before the key landed delivers silently nothing; a repo commit could change targets after approval |
| Token path in `~/vault/_global/config.md`, under `~/.keys/`, mode 600 | `pr_token_file` in `VAULT.md` | a tracked repo file could point the token read at any operator-readable file |
| `{branch}` pattern pushes the session branch as it is | cut and merge for every pattern | the session branch is already checked out; a forced cut would drop its commits |
| Separate `bin/render-master.sh` sharing `HUMAN_AWK_LIB` | extend `templates/human-plan-sections.tsv` | waves, briefs and results need logic the section list cannot express |
| Five sessions, digitally-core onboarded in its own session M5 | one Digitally session | M5 runs in another repo; its three targets are the operator's main case |

## Findings & dispositions

### Round 1

Reviewers: harness architect, consumer, security and skeptic, goal fit. Persona pack: none resolved for this repo; fallback seating.

| finding | severity | grounding | disposition |
|---|---|---|---|
| sessions never cut a branch (`04-execute.md:16-17`) | BLOCKER | confirmed | applied: M2-W3, `pr_base`, T29, G-8 |
| `main={branch}` with a session on `main` pushes onto shared `main` | BLOCKER | confirmed | applied: protected-name refusal, explicit refspec, T25, G-9 |
| `{branch}` pattern collides with the session worktree | BLOCKER | confirmed | applied: push as is, T24 |
| digitally-core three targets never exercised by the goal | BLOCKER | confirmed | applied: M5, C8, G-13 |
| digitally-core has no `VAULT.md` | MAJOR | confirmed | applied: M5-W1 through `vault-init.sh` |
| token path steerable from a tracked `VAULT.md` | MAJOR | confirmed | applied: global config, `~/.keys/` realpath, mode check, fixed API host |
| develop lacks 110 master commits; merges carry them | MAJOR | confirmed | applied as an operator decision row plus drift line; not resolved by the plan |
| worktree path shared across sessions | MAJOR | confirmed | applied: keyed by branch, HEAD check, `git worktree remove`, T28 |
| gate order given two homes | MAJOR | confirmed | applied: M1-W4 edits `human-plan.md` |
| goal proxies pass without a real publish or pull request | MAJOR | confirmed | applied: G-11 requires an artifact URL; G-14 owned by operator |
| worktree sessions read a `VAULT.md` without the key | MAJOR | confirmed | applied: read from `origin/<pr_base>` |
| conflict tests cannot run in a fresh worktree | MAJOR | confirmed | applied: `pr_setup_command`, draft fallback |
| device-sync-tests limit cannot hold the full tier | MAJOR | confirmed | applied as operator row; C6 cites plan.md:75-79 |
| C7 named S7a, approved before targets existed | MAJOR | advisory | applied: first session approved on `1.19.0` |
| republish from a new path may get a new link | MAJOR | advisory | applied: publish by `url`; M3 checks the returned URL |
| gated pre-push and merge hooks | MINOR | confirmed | applied: `qg run push`, exits 5 and 6, T26 |
| token in xtrace or curl verbose | MINOR | advisory | applied: xtrace off, fixed error text, `bash -x` in T20 |
| 4 unpushed local-main commits ride along | MINOR | confirmed | applied: M3-W2 catch-up pull request |
| pull request title and body unspecified | MINOR | confirmed | applied: Decisions row, T16 |
| `--plan` signature mismatch; `mst-` matches nothing on origin | MINOR | confirmed | applied: optional branch; `{branch}-master` from observed names |
| `vault_key` location wrong in the reuse map | MINOR | confirmed | applied |
| `human_plan` rule had no master template home | MINOR | confirmed | applied: M1-W8 |
| section letters out of execution order | NIT | confirmed | applied: delivery ends §5.1, republish is §5.1b |
| report 1400 closing condition differs from C6 | MINOR | confirmed | applied: C6 checks the reconcile approval block |

### Round 2

Reviewer: one combined verifier of the round-1 fixes.

| finding | severity | grounding | disposition |
|---|---|---|---|
| dependent sessions cut from `origin/<pr_base>` lack their predecessors' unmerged work | BLOCKER | confirmed | applied: merge each `done` dependency's session branch; `deliver.sh` pushes the session branch |
| `vault-init.sh` refuses in digitally-core; keys unreadable on origin until merged | BLOCKER | confirmed | applied: M5-W1 by hand; operator merge row for `vault-pr-config` |
| `deliver.sh` cannot find the session plan | MAJOR | confirmed | applied: `--session` |
| operator-made worktrees would be switched to a fresh branch | MAJOR | confirmed | applied: keep a feature branch containing base; refuse a dirty worktree |
| `/v-pm` approval has no session plan; `/v-team` propose step missing | MINOR | confirmed | applied: M2-W7 |
| stale `pr_token_file` and section names in the spec | MINOR | confirmed | applied |

Round cap reached; no confirmed finding left open.

## Metrics

| round | confirmed BLOCKER/MAJOR | advisory | applied |
|---|---|---|---|
| 1 | 13 | 2 | 24 of 24 |
| 2 | 4 | 0 | 6 of 6 |

## Advisory test hints

Folded into the Test backlog as T24–T29.

## Rejected / deferred

- Online research for the delivery pattern relied on known prior art not fetched this session: per-target backport branches (https://github.com/sorenlouv/backport) and the Bitbucket Cloud pull request API (https://developer.atlassian.com/cloud/bitbucket/rest/api-group-pullrequests/).
