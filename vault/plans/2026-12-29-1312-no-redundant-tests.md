---
type: plan
project: vault
slug: 2026-12-29-1312-no-redundant-tests
repos: [vault]
status: approved
process_record:
arch_spec: 2026-12-29-1312-no-redundant-tests.arch.md
human_plan: file:2026-12-29-1312-no-redundant-tests.human.html
session_of:
answers: [2026-12-29-1312-no-redundant-tests.answers.md]
answers_key:
session:
tags: [plan]
---

# 2026-12-29-1312-no-redundant-tests — plan

## Task

Change `/v-team` and `/v-work` so that a session adds a test only for behaviour that no existing test covers. An independent agent then removes the tests that the change or its new tests make unnecessary, and proves each removal by breaking the code.

Keywords: `testing-loop.md`, `(f2)`, test designer, Test backlog, `covered by`, pruner, `redundant-test`, same-fault check, `test-behaviorist`.

## Open & deferred

- accepted: https://github.com/karoldabro/vault/pull/10 of the branch `fix/red-tests` has to land first. It repairs the 7 tests that fail on `origin/main`, and one that fails at random, and this branch builds on it.
- deferred: SC-2 is not met. The operator ordered the merge (A3) after status messages said so, and was not asked about SC-2 itself. The old section (f2) was not run on the same plan. So nobody knows whether the 68 cases that no designer proposed are missing for the old text too.
- needs the operator: must each new test case name its reason? The reasons would be: the operator asked for it, it is normal use, or a run, a log or a report has shown it. The factory works this way since 2026-12-29, with two exceptions: a leaked secret and lost production data. This plan builds nothing of it.
- accepted: a test of behaviour that the plan itself removes goes with that behaviour. No other test can fail for a fault in code that is gone, so the report names the plan line instead of a covering test. The pruner checks that line, never the test writer.
- accepted: a task that `/v-work` hands to `/v-do` because it is small follows the rule for new tests only. Nothing is removed there, because `/v-do` starts no agent.
- accepted: `/v-team` and `/v-work` each start one more agent when the session touched a test, claims a `covered by` row or removed a behaviour. The tests are measured a second time only when that agent changed a test file.
- accepted: the check runs two tests for each seeded fault. A test whose fault cannot be seeded, or whose tests cannot run, stays.
- accepted: two older tests that repeat each other stay. The session judges only pairs that its own change or its own tests are part of.
- deferred: `checks/probe-panel-SC-3.sh` failed once at random and turned `make test` red. Its cause is unknown; `vault/reports/2026-12-29-1530-probe-panel-sc3-fails-at-random.md` holds what is known.
- accepted: a plan that is mostly new code gets about as many new tests as before, because no test can cover code that does not exist yet. SC-2 holds the numbers.

## Open questions

| id | question | blocks | searched | status | answer |
|----|----------|--------|----------|--------|--------|
| Q1 | Which reviewer looks for tests that are not needed? | no | `personas/_shared/testing/README.md`; `vault/indications/testing-persona-group.md`, which bars a seventh lens | defaulted | `test-behaviorist`. It already owns tests of inner details and sits in every testing round |
| Q2 | Which of two tests that catch the same faults goes? | no | `personas/_shared/testing/test-harness-critic.md`; the sources in § Refs | defaulted | First the test of an inner detail, then the slower one, then the one with fewer cases |
| Q3 | Does `/v-do` follow the same rules? | no | `commands/v-do.md` step 2; the fast path of `commands/v-work.md`; `commands/_shared/definition-of-done.md` B2 | defaulted | The rule for new tests, in one line, because small `/v-work` tasks end there. Not the removal |

## Success criteria

| id | criterion | kind | how | check | expect | answers | verdict | evidence |
|----|-----------|------|-----|-------|--------|---------|---------|----------|
| SC-1 | WHEN the committed branch is checked THE SYSTEM SHALL pass `make release-check` and every test of `make test` | behaviour | command | `checks/no-redundant-tests-SC-1.sh` | exit 0 | A1, A2 | MET | exit 0 at commit f428786: `1439 tests in 64 files pass`, `[ok] 1.22.0 -> 1.24.0` |
| SC-2 | WHEN the new section (f2) runs on the finished factory plan of rung R4 session S1 THE SYSTEM SHALL account for every one of the 33 rows of that plan's dossier, and propose fewer than 33 new tests | delivery | observed | `commands/v-team/steps/03-propose-loop.md` §(f2), run as § Test plan says. Each old row is sorted into: new test, case in the table of a new test, covered by a named old test, or missing. Not met when one row is missing, when a covered row's test passes on the seeded fault, or when the count is 33 or more | 0 missing; tests and cases counted on both sides · no-command: matching a case in prose to a test is a judgement, and a seeded fault then proves it | | NOT MET | 35 new rows (39 tests, 197 cases) against 33 old rows (45 tests, 209 cases). Of the old cases, 116 are in the new design, 12 are ordered by the plan, 7 are covered by a named older test, 74 are missing. No designer proposed 68 of the 74. The other 6 stood in a designer's table as part of a class. The tests named for the 7 covered cases failed on their seeded faults. So did those of 16 of the 18 rows `covered by`; the other 2 tests notice only a part of the behaviour |
| SC-3 | WHEN a fresh reviewer and a fresh pruner, who never saw this plan, follow the new texts on this branch's own tests THE SYSTEM SHALL remove a real duplicate, keep the one case that only a planted near-copy holds, and print the line `Tests removed:` | delivery | observed | `commands/_shared/testing-loop.md` §2, run as § Test plan says; not met when the duplicate stays, when the unique case is lost, or when a removed test has no named test that failed on the same fault | each removal shows its fault and both failing tests · no-command: which faults a test guards against is read from its text | | MET | `tests/unit/test-design-fanout.bats:71` failed on both faults of the real duplicate, which is gone. The planted test stayed with its own case, and the older test it repeated went. The pruner printed the line `Tests removed:` |

## Definition of done

| id | line | state | evidence |
|----|------|-------|----------|
| D1 | tests: `checks/no-redundant-tests-SC-1.sh`, which runs every file of `make test` | MET | exit 0 at commit f428786: 1439 tests in 64 files pass |
| D2 | lint: `./bin/doc-lint.sh --changed` | MET | exit 0 |
| D3 | version: `make release-check` | MET | exit 0: 1.22.0 -> 1.24.0 |

## Enforcement states

| id | ruling | state | mechanism |
|----|--------|-------|-----------|
| E1 | a new test covers only what no existing test covers | PROSE | `commands/_shared/testing-loop.md` §2; `tests/unit/test-design-fanout.bats` proves the text stands where both commands read it |
| E2 | a test goes only when a named other test fails for the same fault | PROSE | same |

## Verified current state

- The envelope of the test designers names the plan, the digest, the hints and the persona, and no existing test · `commands/v-team/steps/03-propose-loop.md` §(f2) item 1 at `c55e4e4` · 2026-12-29
- Duplicates are removed only among the designers' own rows · same file, item 2 · 2026-12-29
- Every dossier row must map to at least one backlog row · `personas/_shared/testing/design/README.md` § Dossier to backlog traceability at `c55e4e4` · 2026-12-29
- A backlog row ends as `implement`, `change` or `skip` · `commands/_shared/testing-loop.md` §5 · 2026-12-29
- "Prefer deleting a zero-value test over patching it" has no owner · `personas/_shared/testing/README.md` § Synthesizer rubric · 2026-12-29
- `checks/quality-loops-SC-3.sh` refuses the words "next round", "team_max_test_rounds" and "assertion-auditor" in `commands/v-work/steps/04-execute.md` §4.6a to §4.7 · read · 2026-12-29
- In `tests/unit/test-design-fanout.bats`, both searches of the test "design-critic PROPOSED_TESTS are demoted" stand in the test above it too · read · 2026-12-29
- In a git worktree the test container cannot read the git folder. 13 test files fail there, and 5 in a plain clone · both runs at `c55e4e4` · 2026-12-29

## Decisions

| decision | reason | record |
|----------|--------|--------|
| The rule for new tests and the rule for removals stand in `commands/_shared/testing-loop.md` §2, once. §2 also says who the pruner is and what it may edit | `/v-work` reads only §1 and §2 | `vault/decisions/ADR-038-tests-earn-their-place.md` |
| A removal needs the same-fault check of § The same-fault check | tests that only share coverage were often wrongly called redundant in the studies of § Refs | same |
| One new seat, the pruner: a fresh agent that neither planned nor wrote a test of the session. The writer never deletes a test | the operator wants an independent agent; a writer that may delete can hide a failing test | same |
| The pruner runs once, alone, when the testing loop is about to stop. `/v-work` runs writer, measurement, pruner, and a second measurement when a test file changed | faults in a shared checkout would break the work of the other agents, and a removal needs a measurement before and after it | same |
| In `/v-team` the reviewer `test-behaviorist` names candidates and the pruner proves them. In `/v-work`, which has no reviewers, the pruner does both | item 4 of the task, and `/v-work` stays a single pass | same |
| A row `covered by` is allowed only for code that exists already and that the named test runs. It stays a claim until the pruner has seen that test fail for the fault. When the test passes, the pruner adds the case | at design time the new code does not exist | same |
| New rows are compared with each other and with the tests that the plan orders. An order counts only for the case its words name | the trial lost 10 cases to a loose "the plan orders this" and to a narrower case | same |
| Every `redundant-test` finding goes to the pruner, whatever its grounding | the same-fault check confirms it; no analyzer does | same |
| A table whose rows are named cases of one rule has one reason to fail | reviewers would else split what the new rule merges | same |

## The same-fault check

The text of W1 holds these rules.

1. **Candidates.** Pairs in which one test is new, or in which the change touched what one test checks. The candidate is the test of an inner detail first, then the slower one, then the one with fewer cases. A test is named `<file> :: <test> [<case>]`, because one name can hold many cases.
2. **Faults.** One for each thing the candidate asserts: the smallest change of the production code that breaks it, such as a flipped condition or another value. A fault that breaks everything proves nothing. When the candidate came with a bug fix, by its commit or its name, one fault is that fix undone.
3. **Proof.** On the whole code both tests pass alone. With the fault, the candidate fails at an assertion, and so does the covering test, alone. Without the fault both pass again. A test that changes its result without a change of the code stays, and so does its partner.
4. **Verdict.** Every fault is caught by a named other test: the candidate goes. Some are not: those cases move into the table of the covering test and pass the per-test gate there, then the candidate goes. One cannot be moved, seeded or run: the candidate stays.
5. **Chains.** Each pair is judged against the tests that still stand. A covering test takes over the faults of every test that went in its favour, so it can go only when a third test catches those too.
6. **Safety.** Faults are seeded in a copy of the checkout. When the tests run only in the checkout itself, each file is saved first and copied back; git never restores anything, because the work is not committed. Every test file is saved before it is edited. The main session compares checksums of the files outside the tests before and after.
7. **After.** The full suite runs. When a test file changed, `bin/vault-check.sh tests` runs again. A new uncovered line or a new survivor brings the removed test back from the saved copy. Helpers that another test uses stay.

## Scope & non-goals

Covers `/v-team` and `/v-work`, and the rule for new tests in `/v-do`. Leaves the coverage floor, the rule for surviving mutants and the four points of the per-test gate as they are. Leaves `/v-loop` and `/v-cr` as they are. Touches no test of another project.

## Artifact lifecycles

| artifact | what requires it | who writes it | who reads it | missing or wrong |
|---|---|---|---|---|
| list of existing tests, a temporary file outside the repo | `commands/_shared/testing-loop.md` §2, which states the search that builds it | the main session: in (f2) or in `commands/v-work/steps/03-propose.md` §3a.5, and again from the real diff before the review and the pruner | test designers, test writers, `test-behaviorist`, the pruner | it is built again by the same search. No test touches the changed files: the list says so, and every case is new |
| disposition `covered by <file> :: <test>`, with the case in brackets, in `## Test backlog` | `commands/v-team/steps/03-propose-loop.md` §(f2) item 3, `commands/v-work/steps/03-propose.md` §3a.5 | the main session | writers, who take open rows only; the pruner, who checks it | the named test does not exist: the row is new. It passes on the fault: the pruner adds the case, and the main session edits the row. The tests cannot run: the row goes to the operator as not proven |
| finding `redundant-test`, with `goes=… stays=… fault=…` in `check` | `commands/_shared/testing-loop.md` §5 | `test-behaviorist` | the pruner | the main session drops a finding that lacks one of the names |
| the pruner's report | `commands/_shared/testing-loop.md` §2 | the pruner | the main session | a removal without its fault and both results is put back from the saved copy by the main session |
| line `Tests removed:` in the closing report | `commands/v-work/steps/05-commit-capture.md` §5.5, which `/v-team` reads too | the main session, from the pruner's report | the operator | nothing went: the line is left out |

## Work items

| id | file (exact path) | action | tool | constraint | covers | verification | status |
|----|-------------------|--------|------|------------|--------|--------------|--------|
| W1 | `commands/_shared/testing-loop.md` | §2 gets "Before a test is added" and "Before a test is removed", both bound to `/v-team` and `/v-work`; §3 the seat; §5 the new disposition, the finding and the list for reviewers; §6 the pruner before the loop stops | Edit | §1 and the four points of §2 keep their words | SC-2 SC-3 | `checks/quality-loops-SC-3.sh` | DONE |
| W2 | `commands/v-team/steps/03-propose-loop.md` | §(f2): build the list, hand it to each designer, compare every row with it, open each named test, one row per rule | Edit | generation only; §(a) builds no list | SC-2 | `tests/unit/test-design-fanout.bats` | DONE |
| W3 | `personas/_shared/testing/design/README.md` | grounding names the existing tests; a dossier row may end as `covered by`; cases of one rule share one row | Edit | a dossier row without a backlog row still fails | SC-2 | same | DONE |
| W4 | `personas/_shared/testing/design/business-logic-cartographer.md` | "one required test" and "a test per legal transition" become cases of one table | Edit | | SC-2 | same | DONE |
| W5 | `personas/_shared/testing/design/api-contract-mapper.md` | the same for endpoint outcomes | Edit | | SC-2 | same | DONE |
| W6 | `personas/_shared/testing/test-behaviorist.md` | owns `redundant-test`: same behaviour twice, same rule on another level, inner detail under a behaviour test | Edit | a finding names both tests and the shared fault | SC-3 | `tests/unit/testing-personas.bats` | DONE |
| W7 | `personas/_shared/testing/README.md` | lens table, boundaries, the deletion sentence, and the sentence on tables of cases | Edit | | SC-3 | same | DONE |
| W8 | `personas/_shared/testing/test-harness-critic.md` | the same rule on two levels belongs to `test-behaviorist` | Edit | one line | SC-3 | same | DONE |
| W9 | `personas/_resolution.md` | §2.1: `test-behaviorist` keeps its seat in the testing loop, and is the one testing reviewer of a mixed change | Edit | | SC-3 | same | DONE |
| W10 | `commands/v-team/steps/04-execute-loop.md` | §5.3 names the pruner; the count of covered rows; the sentence on loops that edit each other's files | Edit | | SC-3 | `tests/unit/v-team.bats` | DONE |
| W11 | `commands/v-team.md` | the range of agents: 10 to 46 | Edit | | SC-3 | `checks/quality-loops-SC-3.sh` | DONE |
| W12 | `commands/v-work/steps/03-propose.md` | §3a.5: build the list, write each case as a row of `## Test backlog`, one table per rule | Edit | names §2, restates nothing | SC-2 | `tests/unit/test-design-fanout.bats` | DONE |
| W13 | `commands/v-work/steps/04-execute.md` | §4.5 and §4.7 take open rows only; §4.7: writer, measurement, pruner, second measurement when a test file changed | Edit | single pass; the words of § Verified current state stay out | SC-3 | `checks/quality-loops-SC-3.sh` | DONE |
| W14 | `commands/v-work/steps/05-commit-capture.md` | §5.5: line `Tests removed:` | Edit | the one place of that line | SC-3 | `tests/unit/v-work.bats` | DONE |
| W15 | `commands/v-do.md` | step 2: the rule for new tests, by reference | Edit | one line | SC-2 | `./bin/doc-lint.sh --changed` | DONE |
| W16 | `commands/_shared/definition-of-done.md` | B6: test files named in `Tests removed:` belong to the change | Edit | | SC-3 | same | DONE |
| W17 | `templates/plan.md` | the comment of `## Test backlog` names the dispositions | Edit | | SC-2 | `tests/unit/test-design-fanout.bats` | DONE |
| W18 | `tests/unit/test-design-fanout.bats` | the existing tests also look for the new rules; a test that repeats another goes when the pruner proves it | Edit | no new test where an existing one can hold the line | SC-1 SC-3 | `checks/no-redundant-tests-SC-1.sh` | DONE |
| W19 | `checks/no-redundant-tests-SC-1.sh` | create: runs every test file of `make test` in a plain clone, and `make release-check` | Write | | SC-1 | itself | DONE |
| W20 | `vault/decisions/ADR-038-tests-earn-their-place.md` | create | Write | | SC-3 | `tests/unit/v-team.bats` | DONE |
| W21 | `vault/decisions/_inventory.md` | the row of ADR-038 | Edit | | SC-3 | same | DONE |
| W22 | `vault/indications/generators-emit-critics-confirm.md` | designers also read the existing tests; points to ADR-038 | Edit | one line | SC-2 | `./bin/doc-lint.sh --changed` | DONE |
| W23 | `vault/indications/testing-persona-group.md` | the owner of tests that are not needed; points to ADR-038 | Edit | one line | SC-3 | same | DONE |
| W24 | `vault/features/v-team.md` | the pruner; points to ADR-038 | Edit | one line | SC-3 | same | DONE |
| W25 | `.claude-plugin/plugin.json` | version 1.24.0; the branch `fix/red-tests` takes 1.23.0 | Edit | | SC-1 | `make release-check` | DONE |

## Rollback

Revert the merge commit, bump the version to 1.24.1 and update the plugin. A plan that already holds `covered by` rows stays readable, because the older text does not parse that column.

## Test plan

- **Guard tests:** `tests/unit/test-design-fanout.bats`, in Docker. The existing tests of (f2), of the design README, of the plan template and of `/v-work` step 3 each get the new line to look for. One new test holds the rules for removal. Each changed test is checked by deleting the guarded sentence and seeing the test fail.
- **Trial of (f2), for SC-2:** the designers get the plan `/home/kdabrow/vault/agent-control/plans/2026-12-28-2315-factory-r4-s1-watcher-and-start.md`, its brief, its test hints, and the list of existing tests at factory commit 2467290. They do not get its dossier. Files are read with `git show`. An agent that did not design the new rows sorts the 33 old rows, and counts tests and cases on both sides. The tests that the brief itself names count on neither side. For each covered row, a fault is seeded in a copy outside the factory, and the named test has to fail.
- **Trial of the pruner, for SC-3:** in a copy of this branch, one planted test repeats an existing one and holds one case more. A fresh `test-behaviorist` reads the diff and the list, and a fresh pruner takes its findings. Neither is told of the planted test or of the real duplicate.

## Test design dossier

The product is text, so the faults are deleted or contradicting sentences.

| fault | guarded by |
|---|---|
| (f2) no longer hands the existing tests to the designers | the test of (f2) in `tests/unit/test-design-fanout.bats` |
| the design README forces a new test for every dossier row | the test of its routing, same file |
| the testing loop lets a test go without the same-fault check, or lets the writer remove it | the test of the two rules, same file |
| the plan template loses `covered by` | the test of the template, same file |
| `/v-work` no longer reads the two rules | the test of `/v-work` step 3 and the test of the two rules, same file |

## Test backlog

| id | source | kind | target (exact path) | intent | priority | disposition |
|----|--------|------|---------------------|--------|----------|-------------|
| T1 | the five faults of the dossier | unit | `tests/unit/test-design-fanout.bats` | four existing tests each look for one more rule | must | change |
| T2 | the rules for removal | unit | `tests/unit/test-design-fanout.bats` | the two rules stand where `/v-work` reads them; the pruner is independent; both tests must fail; the finding and the report line exist | must | implement |

## Refs

- `vault/decisions/ADR-034-three-execute-loops.md` — the testing loop this extends.
- `vault/decisions/ADR-011-generative-test-design-subphase.md` — test design before the code; designers never vote.
- `vault/indications/testing-persona-group.md` — one reviewer per kind of defect, and no seventh lens.
- Shi et al., FSE 2014, https://mir.cs.illinois.edu/gyori/pubs/fse14reduction.pdf — suites reduced by killed mutants lose less fault detection than suites reduced by statement coverage.
- Koochakzadeh and Garousi, 2010, https://prism.ucalgary.ca/items/fb331137-db00-4917-b985-402f13f90ac3 — coverage alone calls many needed tests redundant; they check the result with mutants.
- fallow, `mutation --kill-matrix-for`, https://unpkg.com/fallow@3.50.0/skills/fallow/references/cli/mutation.md — a tool that lists, for a named test, the tests that catch the same mutants.
