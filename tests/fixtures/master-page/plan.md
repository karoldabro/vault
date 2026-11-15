---
type: plan
project: demo
slug: csv-export
repos: [api, admin]
status: approved
tier: medium
process_record: plan.trail.md
goal_fit: required
tags: [plan, feature-plan]
---

# csv-export — feature plan

## Need
Admins need the filtered order list outside the app.

## Goal fit

| field | value | evidence |
|-------|-------|----------|
| goal | SC-1 | `bin/export-check.sh orders` |
| runtime limit | 10 min | operator at intake |
| runtime estimate | 2 min | one measured run |
| failure paths | 2 | S1 streams no header; S2 sends no filter |
| goal script | export-goal.sh | committed |
| baseline | 2026-11-01 exit 1 | baseline-marker-log |
| last run | 2026-11-10 exit 1 | lastrun-marker-log |

## Success criteria

| id | criterion | sessions | verdict | evidence |
|----|-----------|----------|---------|----------|
| SC-1 | WHEN an admin clicks Export THE SYSTEM SHALL download a CSV that `bin/export-check.sh orders` accepts | S1 S2 | | |
| SC-2 | WHEN the docs page opens THE SYSTEM SHALL list the CSV columns | S3 | | |

## Definition of done

| id | line | state | evidence |
|----|------|-------|----------|
| DD-1 | planning done | met | approved |
| DD-2 | code implemented | | |
| DD-3 | code tested | | |
| DD-4 | static analysis passed | | |

## Sessions

| id | repo | scope | command | status | depends | req | date | evidence | deviation |
|----|------|-------|---------|--------|---------|-----|------|----------|-----------|
| S1 | /tmp/demo/api | export endpoint | /v-team | done | | REQ-01 | 2026-11-14 | commit abc1234, 12 tests pass | |
| S2 | /tmp/demo/admin | export button | /v-work | todo | S1 | REQ-02 | | | |
| S3 | /tmp/demo/docs | column list a \| b | /v-do | todo | | REQ-03 | | | |

## Cross-session contracts

| id | contract | produced by | consumed by | shape |
|----|----------|-------------|-------------|-------|
| C-1 | export endpoint | S1 | S2 | GET /orders/export.csv returns text/csv |

## Open & deferred

| id | item | owner | status | unblocks |
|----|------|-------|--------|----------|
| O-1 | approve the export column list | operator | open | S2 |
| O-2 | grant the api token | operator | done | S1 |
| O-3 | pick a CSV library | agent | open | S1 |

## Risks & rollback
S1 adds one route; revert its commit.
