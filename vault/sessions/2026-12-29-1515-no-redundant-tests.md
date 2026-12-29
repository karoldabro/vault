---
type: session
project: vault
date: 2026-12-29
topic: no-redundant-tests
files_touched: [commands/_shared/testing-loop.md, commands/v-team/steps/03-propose-loop.md, commands/v-team/steps/04-execute-loop.md, commands/v-work/steps/03-propose.md, commands/v-work/steps/04-execute.md, commands/v-work/steps/05-commit-capture.md, commands/v-do.md, commands/_shared/definition-of-done.md, personas/_shared/testing/test-behaviorist.md, personas/_shared/testing/README.md, personas/_shared/testing/design/README.md, personas/_resolution.md, templates/plan.md, tests/unit/test-design-fanout.bats, checks/no-redundant-tests-SC-1.sh, bin/doc-lint.sh, checks/plan-probe-SC-4.sh, checks/plan-probe-SC-7.sh, checks/sandbox-probe-SC-2.sh, checks/sandbox-probe-SC-3.sh]
decisions: [ADR-038]
tags: [session]
---

# no-redundant-tests

## Goal

Make a session add a test only for behaviour that no existing test covers, and let an independent agent remove the tests that became unnecessary.

## Did

- Repaired the 7 tests that failed on `main`, and `checks/plan-probe-SC-4.sh`, which failed at random: https://github.com/karoldabro/vault/pull/10, version 1.23.0.
- Wrote the rule for new tests and the rule for removals into `commands/_shared/testing-loop.md` §2, and bound `/v-team`, `/v-work` and `/v-do` to them, version 1.24.0.
- Gave `test-behaviorist` the search for unneeded tests, and added the pruner as a seat of the testing loop.
- Tried the test design on a finished plan of another project, and the pruner on a copy of this branch. The numbers stand in SC-2 and SC-3 of the plan.

## Learned

- The rule for new tests saves little on a plan of mostly new code: no test can cover code that does not exist yet.
- Two independent test designs of one plan overlap only in part. Of 209 older cases, 74 were not in the new design, and the new design had many that the old one lacked.
- A designer writes "the plan orders this" for a whole class when the plan orders one case of it. That lost 9 cases, until the rule asked for the quoted words.
- Merging test rows before the code exists goes wrong easily: three of the first four merges had to be undone.
- A list of existing tests built by name misses files that reach the code through a variable or a helper.
- `tests/run.sh` drops every argument after the first, so `--filter` runs the whole file without a word.
- In a git worktree the test container cannot read the git folder, and 13 test files fail for that reason alone. Run the suite in a plain clone.

## Behaviors & rules

- a named test checks a behaviour of existing code → the backlog row ends as `covered by <file> :: <test>`, without a new test. Edge: the claim stands only after that test failed on a seeded fault.
- a test that another one may replace → goes only when a named other test fails for every fault it catches. Edge: a case that only it has moves first; when it cannot move, the test stays.
- the agent that removes tests → planned none and wrote none in that session.
- a test whose fault cannot be seeded, or whose suite cannot run → stays.

## Next

- SC-2 of the plan is not met. The operator ordered the merge after status messages said so. A run of the old section (f2) on the same plan would show how much of the gap comes from chance.
- The operator decides whether each new test case must name its reason. That is the rule which could reduce the tests of new code.
- `checks/probe-panel-SC-3.sh` failed once at random: `vault/reports/2026-12-29-1530-probe-panel-sc3-fails-at-random.md`.

## Refs

- [[../plans/2026-12-29-1312-no-redundant-tests]] — the plan, with criteria evidence and open decisions.
- [[../decisions/ADR-038-tests-earn-their-place]]
- [[../decisions/ADR-034-three-execute-loops]]
- [[../decisions/ADR-011-generative-test-design-subphase]]
- [[../indications/testing-persona-group]]
- [[../indications/generators-emit-critics-confirm]]
