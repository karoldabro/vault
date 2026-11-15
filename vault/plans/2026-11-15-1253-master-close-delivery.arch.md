---
type: arch-spec
profile: harness
plan: 2026-11-15-1253-master-close-delivery
tags: [arch-spec]
---

# 2026-11-15-1253-master-close-delivery — architecture spec

## File tree

```text
commands/_shared/master-page.md                 new, M1 contract for the master page
commands/_shared/human-plan.md                  existing, M1 gate order for master pages
lib/master-render.sh                            new, M1 renderer functions
bin/render-master.sh                            new, M1 CLI
templates/master-page.html                      new, M1 page skeleton
lib/human-check.sh                              existing, M1 stale check for master pages
commands/v-work/steps/05-commit-capture.md      existing, M2 delivery at the end of §5.1, M1 §5.1b republish
commands/v-pm/steps/05-capture.md               existing, M1 first publish
commands/v-team/steps/03-propose-loop.md        existing, M1 links the publish routine
commands/v-team.md                              existing, M1 links the publish routine
vault/decisions/ADR-033-v-pm-planning-loop.md   existing, M1 the one write outside the vault
templates/feature-plan.md                       existing, M1 human_plan key
templates/master-plan.md                        existing, M1 human_plan rule line
commands/v-work/steps/04-execute.md             existing, M2 session branch from pr_base
commands/_shared/feature-pickup.md              existing, M2 session branch at claim
vault-guide.md                                  existing, M2 pr_token global key
bin/deliver.sh                                  new, M2 per-target branches and pull requests
bin/session-branch.sh                           new, M2 session branch before the first edit
lib/pr-config.sh                                new, M2 one reader of the delivery keys
lib/forge-pr.sh                                 new, M2 forge calls
templates/VAULT.md                              existing, M2 pr_base, pr_targets, pr_setup_command, pr_drift_warn
bin/gate.sh                                     existing, M2 config check of pr_targets
commands/v-team.md                              existing, M2 Impact line
commands/v-work/steps/03-propose.md             existing, M2 Impact line
commands/v-pm.md                                existing, M2 Impact line
lib/shared-module-rules.tsv                     existing, M2 push rule
vault/check-budget.md                           existing, M2 push rule row
vault/architecture/session-gates.md             existing, M1 human row
tests/fixtures/master-page/plan.md              new, M1
tests/fixtures/master-page/briefs/S1-a.md       new, M1
tests/fixtures/master-page/briefs/S2-b.md       new, M1
tests/fixtures/master-page/expected.html        new, M1 host golden page
tests/unit/master-page.bats                     new, M1
tests/unit/deliver.bats                         new, M2
tests/unit/session-branch.bats                  new, M2
tests/unit/master-close-checks.bats             new, M2
tests/unit/v-work.bats                          existing
tests/unit/v-pm.bats                            existing
tests/unit/v-team.bats                          existing
tests/unit/gate.bats                            existing
checks/master-close-delivery-goal.sh            new, M1
checks/master-close-delivery-C1.sh              new, M1
checks/master-close-delivery-tests.sh           new, M1; M2 fails a not-ok line
checks/master-close-delivery-C2.sh              new, M1
checks/master-close-delivery-C3.sh              new, M2
checks/master-close-delivery-C4.sh              new, M2
checks/master-close-delivery-C5.sh              new, M3
checks/master-close-delivery-C6.sh              new, M4
checks/master-close-delivery-C8.sh              new, M5
.claude-plugin/plugin.json                      existing, 1.18.0 then 1.19.0
```

## Files

| path | new | purpose | loaded |
|------|-----|---------|--------|
| commands/_shared/master-page.md | yes | owns the master page structure and determinism; links to the gate order in human-plan.md | on-demand |
| lib/master-render.sh | yes | renders a master plan and its briefs to HTML | never-by-agent |
| bin/render-master.sh | yes | writes plan.human.html beside a master plan | never-by-agent |
| templates/master-page.html | yes | the master page skeleton with its styles | never-by-agent |
| commands/_shared/human-plan.md | no | owns the gate order, now including master pages, and the one publish routine | on-demand |
| lib/human-check.sh | no | refuses a stale or unlinked page | never-by-agent |
| commands/v-work/steps/05-commit-capture.md | no | runs delivery and republishes the master page at close | on-demand |
| commands/v-pm/steps/05-capture.md | no | publishes the master page when the plan is created | on-demand |
| commands/v-team/steps/03-propose-loop.md | no | links the publish routine for the human page | on-demand |
| commands/v-team.md | no | links the publish routine at the approval gate | on-demand |
| vault/decisions/ADR-033-v-pm-planning-loop.md | no | allows the master page publish as /v-pm's one write outside the vault | on-demand |
| templates/feature-plan.md | no | carries the human_plan key | on-demand |
| templates/master-plan.md | no | states what human_plan means on a master | on-demand |
| commands/v-work/steps/04-execute.md | no | cuts the session branch from pr_base when pr_targets is set | on-demand |
| commands/_shared/feature-pickup.md | no | cuts the session branch at claim when pr_targets is set | on-demand |
| vault-guide.md | no | documents the pr_token global config key | on-demand |
| bin/deliver.sh | yes | cuts, merges, pushes and opens one pull request per target | never-by-agent |
| bin/session-branch.sh | yes | keeps or cuts the session branch and merges done same-repo dependencies | never-by-agent |
| lib/pr-config.sh | yes | reads and parses the delivery keys from origin's VAULT.md and the evidence cell | never-by-agent |
| lib/forge-pr.sh | yes | finds or opens a pull request on GitHub or Bitbucket Cloud | never-by-agent |
| templates/VAULT.md | no | documents pr_base, pr_targets, pr_setup_command, pr_drift_warn | on-demand |
| bin/gate.sh | no | checks the pr_targets format | never-by-agent |
| commands/v-team.md | no | names targets in the approval Impact line | on-demand |
| commands/v-work/steps/03-propose.md | no | names targets in the approval Impact line | on-demand |
| commands/v-pm.md | no | names targets in the approval Impact line | on-demand |
| lib/shared-module-rules.tsv | no | registers the push rule | never-by-agent |
| vault/check-budget.md | no | records the push rule check | on-demand |
| vault/architecture/session-gates.md | no | lists the human gate for master pages | on-demand |
| tests/fixtures/master-page/plan.md | yes | a two-wave master for the renderer tests | never-by-agent |
| tests/fixtures/master-page/briefs/S1-a.md | yes | a brief with hostile content | never-by-agent |
| tests/fixtures/master-page/briefs/S2-b.md | yes | a second brief | never-by-agent |
| tests/fixtures/master-page/expected.html | yes | the page rendered on the host, compared in the container | never-by-agent |
| tests/unit/master-page.bats | yes | tests T1–T8 | never-by-agent |
| tests/unit/deliver.bats | yes | tests T12–T20, T24–T28, T30, T32–T35, T37 | never-by-agent |
| tests/unit/session-branch.bats | yes | test T29 | never-by-agent |
| tests/unit/master-close-checks.bats | yes | test T36 | never-by-agent |
| checks/master-close-delivery-tests.sh | yes | reads MCD-T<n> results for the goal and criterion checks | never-by-agent |
| tests/unit/v-work.bats | no | tests T9, T10, T22, T38 | never-by-agent |
| tests/unit/v-pm.bats | no | test T11 | never-by-agent |
| tests/unit/v-team.bats | no | test T23 | never-by-agent |
| tests/unit/gate.bats | no | test T21 | never-by-agent |
| tests/unit/pm-plan.bats | no | test T31 | never-by-agent |
| checks/master-close-delivery-goal.sh | yes | runs every goal case | never-by-agent |
| checks/master-close-delivery-C1.sh | yes | decides C1 | never-by-agent |
| checks/master-close-delivery-C2.sh | yes | decides C2 | never-by-agent |
| checks/master-close-delivery-C3.sh | yes | decides C3 | never-by-agent |
| checks/master-close-delivery-C4.sh | yes | decides C4 | never-by-agent |
| checks/master-close-delivery-C5.sh | yes | decides C5 | never-by-agent |
| checks/master-close-delivery-C6.sh | yes | decides C6 | never-by-agent |
| checks/master-close-delivery-C8.sh | yes | decides C8 | never-by-agent |
| .claude-plugin/plugin.json | no | carries the plugin version | never-by-agent |

## Data flow

```mermaid
flowchart LR
    C["session close"] -->|"commit sha"| D["bin/deliver.sh"]
    V["origin pr_base VAULT.md"] -->|"targets, patterns"| D
    K["global config pr_token"] -->|"token file path"| F
    D -->|"cut, merge, push"| O["origin target branches"]
    D -->|"source, target"| F["lib/forge-pr.sh"]
    F -->|"pull request url"| D
    D -->|"deliver lines"| R["pm-plan.sh set evidence"]
    R -->|"pushed plan.md"| M["bin/render-master.sh"]
    M -->|"plan.human.html"| P["Artifact publish to human_plan"]
    M -->|"fresh render"| G["gate.sh human"]
```

## Interfaces

| interface | method | params | returns | throws | layer |
|-----------|--------|--------|---------|--------|-------|
| bin/render-master.sh | render | plan: path, stdout: flag | exit 0 written, 2 unreadable | - | cli |
| bin/render-master.sh | kind | plan: path | `master`, `human` or `none` | - | cli |
| bin/render-master.sh | record | plan: path, value: string | `page: recorded` line; exit 2 on a value that is no artifact URL or `file:` page name | - | cli |
| lib/master-render.sh | master_render | plan: path, stdout: int | HTML on stdout or file | die on unreadable plan | lib |
| bin/gate.sh | human | plan: path | `human: ok <page>`, a note, or `REFUSED human <plan>:` lines | - | cli |
| bin/deliver.sh | deliver | repo: path, branch: string, session: path, continue: string, draft: flag | `deliver:` lines, then `evidence: <sha>; branch: <name>; <target> <url>; ...`; exit 0 opened, 1 config, pin, protected name or collision, 2 token, 3 conflict, 4 push refused, 5 gated push, 6 merge hook, 7 origin unreadable | - | cli |
| bin/deliver.sh | plan | repo: path, record: path | `<target> <name>` lines and the Impact line; `--record` writes `pr_base`, `pr_targets`, `pr_protected` into the session plan | - | cli |
| bin/deliver.sh | where | row: `<master>#<id>` | `deployed: <target> yes\|no\|unknown` lines | - | cli |
| bin/session-branch.sh | settle | repo: path, row: `<master>#<id>` or name: string | `session-branch: kept\|cut <name>`; exit 1 refused, 2 unreadable, 3 conflict, 7 origin unreadable | - | cli |
| lib/pr-config.sh | pr_config_read | repo: path | the five keys from `origin/<origin HEAD>:VAULT.md`; exit 1 base mismatch or unparsable, 7 origin unreadable | - | lib |
| lib/pr-config.sh | pr_targets_parse | value: string, branch: string | `<target> <name>` pairs; exit 1 malformed | - | lib |
| lib/pr-config.sh | evidence_field | cell: string, key: string | the value after `<key>:` up to `;`; exit 1 absent | - | lib |
| lib/forge-pr.sh | forge_pr_token_check | platform: string, host: string, path: string | exit 0 usable, 2 refused | - | lib |
| lib/forge-pr.sh | forge_pr_find | platform: string, host: string, path: string, source: string, target: string | url and title, or empty | - | lib |
| lib/forge-pr.sh | forge_pr_open | platform: string, host: string, path: string, source: string, target: string, title: string, description: file, draft: flag | url; exit 1 on a forge error | - | lib |
| lib/forge-pr.sh | forge_pr_state | platform: string, host: string, path: string, source: string, target: string | `open`, `merged`, `declined` or `none` | - | lib |

## Load order

| trigger | loads | tokens-max |
|---------|-------|------------|
| a session closes | commands/v-work/steps/05-commit-capture.md the end of §5.1 and §5.1b, and commands/_shared/human-plan.md ## Publish | 2500 |
| the publish routine reads the artifact | the live page the Artifact tool returns, not opened | 60000 |
| /v-pm capture creates a master | commands/_shared/master-page.md | 2500 |
| deliver.sh exits 3 | the conflicted files in the named worktree | 20000 |

## Reuse map

| need | existing symbol | decision | reason |
|------|-----------------|----------|--------|
| escape and render Markdown blocks | lib/human-render.sh block | reuse | one escaping and mermaid rule set |
| wave order and briefs | bin/pm-plan.sh cmd_order | reuse | already prints wave, readiness and brief path |
| detect the forge from a remote | lib/forge-detect.sh forge_detect | reuse | tested parser |
| Bitbucket pull request call shape | commands/v-cr/adapters/bitbucket-cloud.md | reuse | same auth and base url |
| read a VAULT.md key | lib/arch-check.sh vault_key | reuse | lib/pr-config.sh calls it on a temporary file written by `git show`, because it needs a regular file |
| validate a forge host | lib/forge-detect.sh forge_validate_host | reuse | refuses IP literals and empty hosts before a token is read |
| stale page refusal | lib/human-check.sh | extend | same gate order, a second renderer |
| fill the page skeleton and read the title | lib/human-render.sh HUMAN_AWK_ASSEMBLE | reuse | the title reader moves into a named string beside it |
| absent against empty frontmatter key | lib/arch-check.sh arch_fm_has | reuse | tells a note from a refusal |
| is the plan a master | lib/master-check.sh master_is_table | reuse | the test lib/goal-run.sh already applies; master_page_kind sits beside it, so bin/gate.sh needs no new source line |
| read Sessions cells | bin/gate.sh table_header col_index cell | reuse | the readers bin/pm-plan.sh load_sessions uses |
| a two-wave master with briefs | tests/fixtures/pm/valid | extend | copied, then given a done row and hostile briefs |

## Size budgets

| path | max lines |
|------|-----------|
| lib/master-render.sh | 220 |
| bin/render-master.sh | 50 |
| bin/deliver.sh | 220 |
| bin/session-branch.sh | 100 |
| lib/pr-config.sh | 120 |
| lib/forge-pr.sh | 150 |
| commands/_shared/master-page.md | 100 |
| templates/master-page.html | 90 |

## Config points

| key | file | default |
|-----|------|---------|
| pr_targets | VAULT.md | absent, which means the close pushes nothing |
| pr_base | VAULT.md | absent, which means no session branch is cut |
| pr_setup_command | VAULT.md | absent, which means a conflict resolution is untested and its pull request opens as a draft |
| pr_drift_warn | VAULT.md | 20 |
| pr_protected | VAULT.md | empty, which means only pr_base and the targets are protected |
| pr_token.<host>/<workspace> | ~/vault/_global/config.md | absent, which means GitHub uses gh login and Bitbucket exits 2 |
| human_plan | master plan frontmatter | absent, which means a note only |
