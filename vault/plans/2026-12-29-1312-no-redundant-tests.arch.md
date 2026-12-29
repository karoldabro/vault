---
type: arch-spec
profile: harness
plan: 2026-12-29-1312-no-redundant-tests
tags: [arch-spec]
---

# 2026-12-29-1312-no-redundant-tests — architecture spec

## File tree

```text
commands/_shared/testing-loop.md                               existing: the two rules, the pruner, the prune step
commands/_shared/definition-of-done.md                         existing: B6 allows removed tests
commands/v-do.md                                               existing: the rule for new tests, one line
commands/v-team.md                                             existing: the range of agents
commands/v-team/steps/03-propose-loop.md                       existing: (f2) reads the existing tests
commands/v-team/steps/04-execute-loop.md                       existing: §5.3 and the output
commands/v-work/steps/03-propose.md                            existing: §3a.5 lists the existing tests
commands/v-work/steps/04-execute.md                            existing: §4.7 runs the pruner
commands/v-work/steps/05-commit-capture.md                     existing: §5.5 reports removed tests
personas/_resolution.md                                        existing: a fixed seat for test-behaviorist
personas/_shared/testing/README.md                             existing: owner of tests that are not needed
personas/_shared/testing/test-behaviorist.md                   existing: finding redundant-test
personas/_shared/testing/test-harness-critic.md                existing: one boundary line
personas/_shared/testing/design/README.md                      existing: a dossier row may end as covered
personas/_shared/testing/design/business-logic-cartographer.md existing: one table per rule
personas/_shared/testing/design/api-contract-mapper.md         existing: one table per entry point
templates/plan.md                                              existing: dispositions of the Test backlog
tests/unit/test-design-fanout.bats                             existing: guards the texts
checks/no-redundant-tests-SC-1.sh                              new: make test and make release-check
vault/decisions/ADR-038-tests-earn-their-place.md              new: the decision
.claude-plugin/plugin.json                                     existing: version 1.24.0
```

## Files

| path | new | purpose | loaded |
|------|-----|---------|--------|
| commands/_shared/testing-loop.md | no | owns when a test is added, kept and removed | on-demand |
| commands/_shared/definition-of-done.md | no | what every closing session checks | on-demand |
| commands/v-do.md | no | small tasks, also those that `/v-work` hands over | on-demand |
| commands/v-team.md | no | dispatches the steps of `/v-team` | on-demand |
| commands/v-team/steps/03-propose-loop.md | no | designs the tests before the code | on-demand |
| commands/v-team/steps/04-execute-loop.md | no | runs the testing loop | on-demand |
| commands/v-work/steps/03-propose.md | no | plans the tests of `/v-work` | on-demand |
| commands/v-work/steps/04-execute.md | no | runs writer, pruner and measurement once | on-demand |
| commands/v-work/steps/05-commit-capture.md | no | prints the closing report of both commands | on-demand |
| personas/_resolution.md | no | selects the reviewers | on-demand |
| personas/_shared/testing/README.md | no | says which reviewer owns which defect | on-demand |
| personas/_shared/testing/test-behaviorist.md | no | the reviewer that also names tests that are not needed | on-demand |
| personas/_shared/testing/test-harness-critic.md | no | the reviewer of runnability and test levels | on-demand |
| personas/_shared/testing/design/README.md | no | the contract of the test designers | on-demand |
| personas/_shared/testing/design/business-logic-cartographer.md | no | designs cases from decision tables | on-demand |
| personas/_shared/testing/design/api-contract-mapper.md | no | designs cases from endpoint outcomes | on-demand |
| templates/plan.md | no | the shape of a plan | on-demand |
| tests/unit/test-design-fanout.bats | no | fails when one of the rules leaves its text | never-by-agent |
| checks/no-redundant-tests-SC-1.sh | yes | decides SC-1 | never-by-agent |
| vault/decisions/ADR-038-tests-earn-their-place.md | yes | why a removal needs a seeded fault and an independent agent | on-demand |
| .claude-plugin/plugin.json | no | the version that Claude Code compares | never-by-agent |

## Data flow

```mermaid
flowchart TD
    A["main session: files the change touches"] -->|"file, test names, case tables"| L["list of existing tests"]
    L -->|"path"| D["test designers, or step 3a.5 of v-work"]
    D -->|"new case"| B["Test backlog: open row"]
    D -->|"covered by a named test"| C["Test backlog: covered by"]
    B -->|"open rows"| W["test writer"]
    W -->|"kept tests"| M["measurement: vault-check tests"]
    M -->|"diff, list"| R["reviewer test-behaviorist, v-team only"]
    R -->|"redundant-test: both names, one fault"| P["pruner, once, alone"]
    M -->|"v-work: diff, list"| P
    C -->|"claim"| P
    P -->|"both tests fail on the fault: delete or merge"| T["test files"]
    P -->|"the named test passes on the fault: add the case"| T
    T -->|"tests, coverage, mutants"| N["second measurement"]
    N -->|"a new uncovered line or survivor: the test comes back"| T
    N -->|"removed test, covering test"| O["closing report"]
```

## Interfaces

| interface | method | params | returns | throws | layer |
|-----------|--------|--------|---------|--------|-------|
| list of existing tests | one line per test | file: path, test: name, cases: table | a text file outside the repo | no test found, one line says so | main session |
| Test backlog disposition | covered by | file: path, test: name | the writer skips the row | the named test passes on the fault, the pruner adds the case | plan |
| reviewer finding | redundant-test | goes: test, stays: test, fault: text | a candidate for the pruner | the main session drops it without both names | testing loop |
| pruner report | removed | test: name, fault: text, covered_by: name | the line `Tests removed:` | without proof the main session puts the test back | testing loop |

## Load order

| trigger | loads | tokens-max |
|---------|-------|------------|
| `/v-team` step (f2) starts | commands/_shared/testing-loop.md §2, personas/_shared/testing/design/README.md | 5000 |
| `/v-team` §5.3 starts | commands/_shared/testing-loop.md | 3500 |
| `/v-work` §3a.5 starts | commands/_shared/testing-loop.md §2 | 1500 |
| `/v-work` §4.7 starts | commands/_shared/testing-loop.md §1 and §2 | 1700 |

## Reuse map

| need | existing symbol | decision | reason |
|------|-----------------|----------|--------|
| a place both commands read | commands/_shared/testing-loop.md §2 | extend | `/v-work` reads §1 and §2 |
| proof that a test catches a fault | commands/_shared/testing-loop.md §2 point 4 | extend | the same broken code, run against a second test |
| a reviewer for tests that are not needed | personas/_shared/testing/test-behaviorist.md | extend | it owns tests of inner details |
| an agent that removes tests | - | new | searched `personas/_shared/testing/` and §3 of commands/_shared/testing-loop.md: writers defend their own tests and reviewers edit nothing |
| the number of uncovered lines and survivors after a removal | bin/vault-check.sh | reuse | it is the only judge of the floor |

## Size budgets

| path | max lines |
|------|-----------|
| commands/_shared/testing-loop.md | 210 |
| commands/v-team/steps/03-propose-loop.md | 330 |
| personas/_shared/testing/test-behaviorist.md | 90 |
| personas/_shared/testing/design/README.md | 100 |
| tests/unit/test-design-fanout.bats | 210 |
| vault/decisions/ADR-038-tests-earn-their-place.md | 80 |

## Config points

n/a: no repo setting changes the rules. The existing caps `team_max_test_designers`, `team_max_test_writers` and `team_max_test_rounds` keep their meaning.
