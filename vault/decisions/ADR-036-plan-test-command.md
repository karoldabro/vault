---
type: decision
project: vault
id: ADR-036
slug: plan-test-command
status: accepted
scope: repo
date: 2026-12-19
tags: [adr, v-plan-test, planning, review, estimation]
---

# ADR-036 — /v-plan-test tests a plan before it is built, from templates and one config file

## Context

A plan for a system its owner operates was tested three ways before its build. The first was an owner scenario game. The second was an owner simulation with two agents on disjoint scenarios. The third was a readiness round. The round put four blind finders on the same eight scenarios and five method agents beside them. Each method was written as a project process doc, with the owner's name, files and thresholds inside the prompts, so no other project could run it.

The round measured each method on the same plan (`vault/research/plan-testing-methods.md` names the methods):

| method | confirmed majors | new serious defect groups no other method found |
|---|---|---|
| 4 finders on 8 shared scenarios | 46 (31 groups) | 31 |
| FMEA with guide words | 16 | 13 |
| STPA | 12 | 7 |
| Key assumptions | 5 | 7 |
| Model checker | 7 | 4 |
| Red team and blue team | 1 | 0 |

27 of the 49 serious defects were owner decisions that never reached the plan files. The simulation's two agents shared no scenarios, so no estimate of the remaining defects was possible. The round cost about 3.1 M subagent tokens over 18 agent runs and 1.5 h.

## Decision

1. **One command, five modes**: `init`, `game`, `scenarios`, `round`, `answers` (`commands/v-plan-test.md`). The game runs once, before scenarios exist. The round replaces the simulation's play stage; the simulation's scenario writing stays as `scenarios`.
2. **Prompts are templates with named slots** in `prompts/plan-test/`, filled by `bin/plan-test.sh render`. A slot with no value stops the render. Templates sit outside `commands/` because the plugin turns every `.md` there into a command.
3. **Project values live in `<project vault>/plan-test.toml`**: the owner's record in authority order, answer files, severity scale, thresholds, page groups and method inputs. Each run has its own `run.toml` for the plan files, end state, scenario subset and finders.
4. **`round` starts with `bin/plan-test.sh precheck`**, which lists owner answer ids that no plan file cites. That class was the largest defect source.
5. **Scripts own every count**: `count` reads table rows, `estimate` computes jackknife Mh and Chapman per pair, `page` builds the review page and refuses a severity outside the scale.
6. **The red team runs only when `methods.red_team.public_inputs` is true.** It found no new defect group on a plan with a private tracker.

## Consequences

- Another project runs the playbook by writing one config file; no prompt is copied.
- A prompt change is a framework release, so a project waits for a plugin update to get it.
- The estimate rests on the independence of AI finders, which no published study validates; same-model finders share blind spots, so every estimate is a lower bound.
- The thresholds (remaining ≤ 3, upper bound ≤ 8) are starting values, to calibrate against the defects a build actually meets.
