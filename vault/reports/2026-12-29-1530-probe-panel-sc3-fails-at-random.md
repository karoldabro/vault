---
type: report
project: vault
slug: probe-panel-sc3-fails-at-random
date: 2026-12-29
status: open
severity: minor
found_by: the pruner trial of vault/plans/2026-12-29-1312-no-redundant-tests.md
found_in: a full run of the suite with up to four test containers at a time
files: [checks/probe-panel-SC-3.sh, checks/plan-probe-SC-1.sh, tests/unit/plan-probes.bats]
tags: [report]
---

# probe-panel-sc3-fails-at-random — report

## What is wrong

`checks/probe-panel-SC-3.sh` failed once with `a framework yes row is not under [advisory]`, although the panel printed `probe-status: complete`.

## Files

| file (exact path) | what is wrong in it |
|-------------------|---------------------|
| `checks/probe-panel-SC-3.sh:61` | reads the `[advisory]` rows through `section … \| grep -q` under `pipefail` |
| `checks/plan-probe-SC-1.sh` | runs that check last, so it fails with it |
| `tests/unit/plan-probes.bats` | its test T-10 runs `checks/plan-probe-SC-1.sh`, so `make test` turns red |

## Consequence

`make test` fails although nothing is broken. It has happened once.

## Cause

unknown: the check passed 36 times in a row on the host, eight at a time. The full suite passed on the same day with three containers at a time. The output file of the failed run is gone, because it stood in the container's temporary folder. `grep -q` can end a pipe early, which made `checks/plan-probe-SC-4.sh` fail at random; nothing shows that it is the cause here.

## How to see it

no reproduction: 36 runs of `checks/probe-panel-SC-3.sh`, eight at a time, all exited 0.

## Repair

Write the section to a variable first and search that, and print the whole output when the row is missing. `/v-do` on `checks/probe-panel-SC-3.sh`.

## Not now because

The cause is not known, and the change that met it touches neither file.

## Closes when

`checks/probe-panel-SC-3.sh` has no pipe into `grep -q`, and 100 runs of it inside the test container exit 0.
