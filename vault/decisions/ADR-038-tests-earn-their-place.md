---
type: decision
project: vault
id: ADR-038
slug: tests-earn-their-place
status: accepted
scope: repo
date: 2026-12-29
tags: [adr, v-team, v-work, testing, personas]
---

# ADR-038 — a session adds a test only for uncovered behaviour, and an independent pruner removes unneeded ones

## Context
The tests of a project only grew. Test designers never saw the tests that existed and removed duplicates
only among themselves. Every row of their dossier had to become a test, and no seat could end a row with
"an existing test covers it". Nobody owned the removal of a test. A test that goes on a guess can take the
only guard of a behaviour with it.

## Decision
1. **A new test needs behaviour that no existing test checks.** The main session lists the tests of the
   touched files, and designers, writers, reviewers and the pruner read that list. A backlog row may end as
   `covered by <file> :: <test> [<case>]`. Cases of one rule are one test with a table. New rows are also
   compared with each other and with the tests that the plan orders.
2. **One independent seat removes tests: the pruner.** It neither planned nor wrote a test in the session. A
   writer that may delete could hide a failing test.
3. **The same-fault check decides, not coverage.** The pruner breaks the code once for each thing the test
   asserts. The test goes only when a named other test fails for the same fault. Tests chosen by shared
   coverage lose more fault detection than tests chosen by shared mutants (Shi et al., FSE 2014), and coverage
   alone names many tests redundant that are not (Koochakzadeh and Garousi, 2010).
4. **`test-behaviorist` names the pairs** in `/v-team`, as `redundant-test` findings. They reach the pruner
   whatever their grounding, because the check confirms them. `/v-work` has no reviewers, so its pruner also
   looks for the pairs.
5. **The rules stand in `commands/_shared/testing-loop.md` §2**, because `/v-work` reads only §1 and §2.

## Consequences
- Coverage floor, surviving mutants and the test that fails without its fix keep their rules (ADR-034). A
  removal that uncovers a line or lets a mutant survive is undone.
- A run that touched a test starts one more agent, and measures twice when that agent changed a test file.
- The rule for new tests saves nothing on code that does not exist yet. On a plan of mostly new code the
  number of new tests stays about the same.
- Two older tests that repeat each other stay until a change touches what they check.
- A test of behaviour that the plan removes goes without a covering test; the report names the plan line.
- `/v-do` follows the rule for new tests. It starts no agent, so it removes no unneeded test.
- A repo whose tests cannot run keeps every test.

## Rejected
- Removal by the test writer, or by the session that planned the tests: the same author would judge its own
  work.
- Removal by equal line coverage or by similar names: neither shows that the other test would fail.
- A seventh testing critic for unneeded tests: [[testing-persona-group]] keeps the group at six.
- A pruner in every testing round: seeded faults would disturb the writers, and most pairs exist only once
  the last test is written.
