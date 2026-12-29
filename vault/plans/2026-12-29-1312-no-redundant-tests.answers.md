---
type: answers
tags: [answers]
---

# The operator's answers

Written by `bin/answers.sh record`. An entry is never edited: a new answer replaces an old one.

## A1
- said: 2026-12-29T12:28:09.327Z, session 6832fe02

> Question: **Recommendation:** change `/v-team` and `/v-work` in the vault framework so that tests are only added for uncovered behaviour, and a separate agent removes the unnecessary ones. That agent neither planned nor wrote a test. It breaks the code on purpose: a test goes only if a named other test fails on the same break. If only some of its cases are covered, the rest move into the other test's table. If the check can't run, the test stays.
>   
>   **Impact:** 22 framework files change and 2 are new (a decision record and a check script), released as version 1.23.0. No other project is touched. Each run that touched a test starts one more agent.
>   
>   **Decision for you:** `make test` already fails on `origin/main`, with 7 tests in 5 files, so this change alone can't meet your "make test passes".
>   
>   | option | you get | you give up |
>   |---|---|---|
>   | Leave the 7 (recommended) | a pull request with only this change, which breaks no other test | `make test` stays red until they are repaired |
>   | Repair the 7 first, in their own pull request | a green `make test` | a second pull request to merge, and a later start on this one |
>   
>   **Assumed; correct me if wrong:**
>   - **Removed behaviour:** if a plan removes a behaviour, its test goes too. No other test can fail for code that is gone, so the report names the plan line instead.
>   - **Small tasks:** `/v-work` hands these to `/v-do`. They follow the rule for new tests, but nothing gets removed there.
>   - **Reviewer:** `test-behaviorist`, which already looks for tests of inner details, also looks for unnecessary tests.
>   
>   **Open:**
>   - The factory plan for the trial is mostly new code, so few of its 33 test rows can already be covered. Any drop may come mainly from merging cases, so I'll count tests and cases separately.
>   - I didn't save your message word for word in the repo, as the workflow asks, because the repo is public.
>   
>   The full plan is in `/home/kdabrow/workspace/vault-no-redundant-tests/vault/plans/2026-12-29-1312-no-redundant-tests.md`. You don't need it to decide.
>   
>   Shall I leave the 7 failing tests alone, make this change on the branch `feat/no-redundant-tests`, run the trials, and open a pull request to `main` of `karoldabro/vault` without merging it?
> Answer: repair

## A2
- said: 2026-12-29T12:28:11.153Z, session 6832fe02

> Question: I'll repair the 7 failing tests first, in their own pull request, and then build this change on top of it. First step: finding each cause.
> Answer: approved

## A3
- said: 2026-12-29T14:01:17.345Z, session 6832fe02

> Question: Status: the full test run on the main change has 11 of 64 files done, with no failure so far. When it finishes I'll record the result, commit the notes and open the second pull request.
> Answer: when done, update plugin, merge to prod and update bothe profiles: personal and kdabrow
