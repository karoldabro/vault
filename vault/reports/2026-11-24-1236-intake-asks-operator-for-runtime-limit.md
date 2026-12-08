---
type: report
project: vault
slug: intake-asks-operator-for-runtime-limit
date: 2026-11-24
status: closed
severity: minor
found_by: operator, during /v-pm intake
found_in: /v-pm intake of the api.mistflare.studio settings plan, a one-repo feature whose goal command runs in about 2 minutes
files: [commands/v-pm/steps/01-intake.md, templates/master-plan.md, bin/gate.sh]
tags: [report, planning, intake, goal-fit]
---

# intake-asks-operator-for-runtime-limit — report

## What is wrong
`/v-pm` intake refuses to plan until the operator supplies a runtime limit for the goal command, and it forbids a default, even when the command obviously runs in minutes.

## Files

| file (exact path) | what is wrong in it |
|-------------------|---------------------|
| `commands/v-pm/steps/01-intake.md` §1.2 | "a missing limit is refused like a missing criterion, never defaulted" turns an internal gate parameter into an operator question |
| `templates/master-plan.md` `## Goal fit` | `runtime limit` is "set by the operator at intake", with no derived default |
| `bin/gate.sh` `goal` | consumes the limit; the limit only matters when the estimate approaches it |

## Consequence
The operator meets a question they cannot place: "why are you asking me for a time limit?". It costs an extra round trip on every `/v-pm` run, and it exposes framework mechanics the operator does not need. This has already happened.

## Cause
The runtime check was added to catch goals that take tens of hours to verify (report `vault/reports/2026-11-07-1400-plans-pass-gates-without-reaching-the-goal.md`). Intake treats the limit as an operator decision in every case, not only when the runtime is a real trade-off.

## How to see it
Run `/v-pm <any one-repo need>` and accept the drafted goal line. Intake then asks for a limit in minutes or hours and will not continue without one.

## Repair
`/v-work` on the framework:
1. In `commands/v-pm/steps/01-intake.md` §1.2, derive the limit from the estimate: when the estimate is under a fixed threshold (for example 15 min), write limit = threshold and do not ask.
2. Ask the operator only when the estimate exceeds the threshold, phrased as the trade-off: "the goal check takes about N h; accept that, or cut the goal?".
3. Update the `runtime limit` row in `templates/master-plan.md` to record `derived` or `operator` as its source.

## Not now because
It was found during a project planning session; the framework is a separate repo.

## Closes when
A `/v-pm` run whose goal command is estimated under the threshold reaches the plan without asking the operator for a runtime limit, and `bin/pm-plan.sh check` accepts the plan.
