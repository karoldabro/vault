# Shared module — the testing loop

> Path note: `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` when that reads as an absolute path (plugin install), otherwise resolved per `vault-guide.md` §1.1.

Binding on `/v-team` EXECUTE §5.3 (`commands/v-team/steps/04-execute-loop.md`), which runs the whole
loop, and on `/v-work` EXECUTE §4.7 (`commands/v-work/steps/04-execute.md`), which reads only
§1 The floor and §2 The per-test gate and runs one pass. The tools come from `bin/vault-check.sh tests`;
its contract is the `check` point in `vault/architecture/plugin-extension-contract.md`.

## 1. The floor

Changed-line coverage must be at least **max(80, floor)**, where `floor` is the plugin's own configured
floor. `bin/vault-check.sh` is the only judge: it exits 1 below that line and prints
`floor-below <floor> 80` when a plugin sets less than 80. `coverage none` (no coverable changed lines)
meets the floor. No session restates or loosens the number.

There is no fixed mutation score. Every surviving mutant on the diff is either killed by a new or
stronger test, or labelled `equivalent: <reason>` because no test can observe it.

## 2. The per-test gate

Every test a writer keeps passes all four before it counts:

1. it builds or compiles;
2. it runs green 3 times in a row, which catches order-dependent flakiness;
3. it strictly increases coverage of the behaviour it targets;
4. it kills ≥1 seeded mutant — or, equivalently, a characterization check: temporarily break the code
   and confirm the test fails. Coverage without fault-detection is tautological, so reject the test.

A writer never weakens an assertion to make a test pass. A test that fails against correct-looking
code is a finding for the execution loop (§4), not a test to loosen.

### Before a test is added

Binds `/v-team`, `/v-work` and `/v-do`.

**The list of existing tests.** For each file the change touches, the main session finds the test files that
import, call or name it (grep for its symbols and its path) and writes down the test names and the cases
of each table. A file that most of the suite uses would name most of the suite: list its own test files,
and elsewhere only the tests that name a function, class or key the change touches. The list also names
the new files, which no test can cover yet. It is a temporary file outside the repo; every agent that
designs, writes, reviews or prunes tests gets its path. Build it again from the real diff before tests are
reviewed or pruned, and whenever the file is gone. When no test touches the change, the list says so.

**A new test needs behaviour that no existing test checks.** The list can miss one, so also search the test
folders for the behaviour. Open the nearest test and read what it asserts; a similar name proves nothing. Then:

- it checks this behaviour already: the row of `## Test backlog` gets the disposition
  `covered by <file> :: <test> [<case>]`, and nobody writes a test. This is allowed only for behaviour of
  code that exists before the change, and it stays a claim until the pruner below has proved it;
- it checks the same rule with other values: the new values become cases of its table;
- neither, or in doubt: a new test.

**New tests are compared with each other too**, and with the tests that the plan orders itself, before anyone
writes one. Name the fault each row is for. A row goes when another row fails for the same fault: keep the row
that checks the behaviour where its user sees it, and drop the one of an inner step or of the same rule on
another level. A case that only the dropped row has moves into the row that stays, with the same reach: a
narrower case does not replace it. When no other row would fail for its fault, the row stays.

**An order of the plan counts only for the case its words name.** Quote them beside the case. The rest of the
class stays a row: an order for one call says nothing about the other calls.

**Cases of one rule are one test.** Cases that make the same call and differ only in their values are the
rows of one table. Each row has a name, so a failure says which case broke. A case that needs another
call or another setup is another test.

### Before a test is removed

Binds `/v-team` and `/v-work`.

**Only the pruner deletes or merges a test.** It is one fresh `quality-engineer` agent that neither planned
nor wrote a test in this session, and it edits test files only. A writer who meets an unneeded test names
it in its report. The pruner runs once, alone, after the writers, the reviewers and a measurement have
finished. It gets the diff, the list of existing tests, the `covered by` rows and every `redundant-test`
finding (§5). Skip it when the session changed no test, claims no `covered by` row and removed no behaviour.
Skip it too when `bin/vault-check.sh tests` exited 2: every test stays, and each `covered by` row goes to the
operator as not proven.

**Candidates.** A test is a candidate when another test checks the same behaviour, when another test checks
the same rule on another level, or when it checks an inner detail that a test of the behaviour covers. One
test of the pair must be new, or the change must touch what one of them checks; every other pair stays as
it is. The candidate is the test of the inner detail, else the slower one, else the one with fewer cases.

**The same-fault check** decides each candidate:

1. **Whole code first.** The candidate and the covering test each pass alone, twice. A test that changes its
   result without a change of the code stays, and so does its partner.
2. **One fault for each thing the candidate asserts**, in every case of its table: the smallest change of the
   production code that breaks exactly that, such as a flipped condition or another value. A fault that
   breaks everything proves nothing. When the candidate came with a bug fix, by its commit or its name, one
   fault is that fix undone. A mutation report that names the killing tests may replace a fault made by hand.
3. **Both must fail.** With the fault in place, run the candidate alone and the covering test alone. Each must
   fail at an assertion on this behaviour, not in its setup. Name the case of the table that failed. Undo the
   fault, and both pass again.
4. **Chains.** The covering test takes over the faults of every test that went in its favour. It can go later
   only when a third test fails for those too.

| what the faults show | what happens |
|---|---|
| named other tests fail for every fault | the candidate goes |
| named other tests fail for some | the missed cases move into the covering test's table and pass the gate above; then the candidate goes |
| a missed case cannot move because it checks another rule, or a fault cannot be seeded, or the tests cannot run | the candidate stays |
| a line of the plan removes the behaviour itself | the test goes, and the report names that line |

**A `covered by` row** gets one fault for each behaviour it names. The named test fails: the row stands. It
passes: the pruner adds the case to that test's table, and the main session changes the row to `change`. It
cannot run: the row goes to the operator as not proven.

**Nothing may be lost while faults are seeded**, because the session's work is not committed yet. Seed them
in a copy of the checkout outside the repo. When the tests run only in the checkout itself, copy each file
aside first and restore it from that copy. `git checkout`, `git restore` and `git stash` restore nothing here.
Copy each test file aside before editing it, and keep helpers that another test uses. The main session
compares checksums of all files outside the tests from before and after the pruner; a difference stops the
session.

**After a removal** the main session runs the full suite and `bin/vault-check.sh tests`. On a newly uncovered
line or a new survivor it puts the removed test back from the copy; where neither is measured, the same-fault
check is the only proof. It also puts back each test whose removal the pruner reports without all three: the
covering test, the fault, and both failures. When the name of a removed test promises more than it asserted,
the pruner reports that gap, because nothing checks it. Every test that went is named in the line
`Tests removed:` of the closing report (`commands/v-work/steps/05-commit-capture.md` §5.5).

## 3. Seats

| seat | who | edits | runs |
|---|---|---|---|
| writer | `test-writer-fixer`, one per group of Test-backlog rows sharing a target file | test files only | the per-test gate |
| tools | `bin/vault-check.sh tests --repo . --base "$PROBE_BASE"` | nothing | tests, coverage, mutation |
| reviewers | the testing critic group (`personas/_shared/testing/`), selected per `personas/_resolution.md` §2.1 | nothing | their bound analyzers on the written tests |
| pruner | one fresh `quality-engineer`, once per session (§2) | test files only | the same-fault check |

Writers are capped by `team_max_test_writers` in `VAULT.md` (default 2, hard max 3). Groups beyond the cap
queue for the next round. A writer never labels its own survivors; reviewers do.

## 4. Ownership — tests only

A writer edits **test files only**. After each writer finishes, run
`git diff --name-only` on its change. Any path outside the repo's test directories goes back: revert it
and hand the reason to the execution loop.

When a new test exposes a production bug, the writer stops on that test and returns the bug to the
execution loop with the failing test as evidence. The implementer fixes the production code; that fix
then gets one code-review round (`04-execute-loop.md` §5.2). At most 1 return per testing round and 3
per run, and these review rounds count against neither `team_max_review_rounds` nor
`team_max_test_rounds`. Past the cap, the bug goes to the operator.

## 5. One round

1. **Write.** Writers take the Test backlog rows still open and stamp each row's `disposition` in the
   plan (`implement`, `change` + what changed, `covered by` + the test, or `skip` + why), in the row
   itself. A row that has a disposition is not open. Each kept test passes §2.
2. **Measure.** Run `bin/vault-check.sh tests --repo . --base "$PROBE_BASE"` once.
3. **Review.** Spawn the selected reviewers in parallel, read-only, with the diff of the test files, the
   `vault-check` output, the Test design dossier and the list of existing tests. They confirm the dossier
   against real code (routing: `personas/_shared/testing/design/README.md`), and label each `survivor`
   line: `missing-test`, `weak-test` or `equivalent: <reason>`. Findings follow
   `commands/_shared/critic-panel.md` §(d). `test-behaviorist` also returns `redundant-test` findings: a
   test to delete or to merge, with `goes=<test> stays=<test> fault=<one line>` in `check`. The main
   session drops one that lacks either name and keeps every other for the pruner, `advisory` ones too.
4. **Act.** The next round's writers take every `missing-test`, `weak-test`, uncovered changed line
   and confirmed reviewer finding, except `redundant-test`.

## 6. Stop rules

Run the pruner of §2 once when one of these rules holds, before the loop stops. It is no round of its own.

Stop on the first that holds:

- coverage meets §1 and every survivor is killed or labelled `equivalent`;
- coverage and mutation are `unmeasured`, `test_command` exited 0, and every kept test passed §2 —
  this stops after round 1;
- `bin/vault-check.sh tests` exited 2 — stop at once, since no test can be measured;
- `team_max_test_rounds` (default 3) is reached. The open items — survivors still labelled
  `missing-test` or `weak-test`, uncovered lines, unconfirmed dossier rows — go to the operator.

Unanimous reviewer approval alone never stops the loop.

## 7. What the operator sees

Only exceptions, in plain words, per `commands/_shared/communication.md`:

```
Tests: [failing tests by name — only when something failed]
Coverage: [<pct>% of changed lines, below the <n>% floor — only when below]
coverage unmeasured: <reason>      # always, whenever the tools could not measure coverage
Untestable: [each `equivalent` label verbatim, with its file:line]
Still open: [what the round cap left, e.g. "2 surviving mutants still need a test"]
```

A run that met the floor with no survivors prints none of these lines.
