---
type: report
project: vault
slug: plan-probe-check-fails-at-random
date: 2026-12-26
status: open
severity: minor
found_by: /v-work
found_in: comparing the unit suite of a branch with origin/main for the vault-sync fix
files: [checks/plan-probe-SC-4.sh, tests/unit/plan-probes.bats]
tags: [report, tests, flaky]
---

# plan-probe-check-fails-at-random — report

## What is wrong

`checks/plan-probe-SC-4.sh` exits 1 at random although `bin/plan-probes.sh` gives the right answer.

## Files

| file (exact path) | what is wrong in it |
|-------------------|---------------------|
| `checks/plan-probe-SC-4.sh` | line 51 pipes `bin/plan-probes.sh budget` straight into `grep -qx` under `set -o pipefail` |
| `tests/unit/plan-probes.bats` | case 4 runs that check, so the unit suite fails at random too |

## Consequence

It has happened. A session that compares its branch with `main` sees a failure that looks like its own and spends time ruling it out. A loaded machine makes it more frequent.

## Cause

`grep -q` stops reading at the first match, `tier: skip`. The script then writes its `projected:` and `note:` lines into a closed pipe and dies. `pipefail` turns that into a failed pipeline.

## How to see it

Run `checks/plan-probe-SC-4.sh` 25 times in a row. On `origin/main` c55e4e4, in the test container, 4 of 25 runs failed. Most print `PLAN_PROBE_LIMIT_PERCENT=0 did not skip`.

## Repair

In `checks/plan-probe-SC-4.sh` line 51, store the output in a variable first and match it with `grep -qx 'tier: skip' <<<"$o"`. `expect` in the same file already stores the output. Run it with `/v-do`.

## Not now because

The check belongs to the plan-time probes, not to the vault sync script that was being changed.

## Closes when

`checks/plan-probe-SC-4.sh` exits 0 in 50 runs in a row inside the test container.
