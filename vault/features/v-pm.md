---
type: feature
project: vault
slug: v-pm
status: in_progress
owners: []
tags: [feature, v-pm, planning, cross-project]
---

# v-pm

## Scope
Read-only feature planning across one or many repos. `/v-pm` refuses without operator success
criteria, reads vault and code, researches prior art, runs a parallel panel of planning reviewers,
and writes a normalized plan split into sessions, each with a brief and a paste-ready run line.
Non-goals: implementation (sessions run through `/v-work` or `/v-team`); a live agent-to-agent
channel (multi-repo coordination stays file-based and async).

## Contracts
- **Command**: `/v-pm <need>` (plan) · `/v-pm reconcile <feature>` · `/v-pm status`. Dispatcher
  `commands/v-pm.md`; steps `01-intake` · `02-load-context` · `03-plan-panel` · `04-seed-workspace` ·
  `05-capture` · `06-reconcile` · `07-status`. Approval gate between steps 3 and 4.
- **Plan home**: single-repo `<project-vault>/plans/<feature>/`; multi-repo `~/vault/_features/<feature>/`.
  Both hold `plan.md` (`templates/feature-plan.md`), `plan.trail.md` and `briefs/<id>-<slug>.md`
  (`templates/handoff.md` with `plan` and `id`).
- **Script**: `bin/pm-plan.sh check | order | set`.
- **Operator's answers**: `answers.md` beside the plan, written only by `bin/answers.sh record`, and one verdict per
  answer in `plan.answers.tsv`. Contract: `commands/_shared/owner-answers.md`. Record:
  `vault/decisions/ADR-037-operator-answers-bind.md`.
- **Reviewers**: `personas/_shared/planning/` (eight lenses) plus `consumer` and `skeptic`; selection
  `personas/_resolution.md` §2.3; tiers and grounding in the group README.
- **Execution seam**: `commands/_shared/feature-pickup.md`, Step 0 of `/v-work` and `/v-team`; close
  step 5.1a of `commands/v-work/steps/05-commit-capture.md`.
- **Multi-repo workspace**: `requirements.md` · `contracts.md` · `header.md` · `conversation/` ·
  `decisions/` · `projects/<proj>/plan.md` (consumed contract, no tracker). Thread state lives in the
  filename. Docs: `docs/cross-project-workspaces.md`. Record: `vault/decisions/ADR-033-v-pm-planning-loop.md`.

## Behaviors & rules
- No operator success criterion → intake refuses with a drafted line; edge: an explicit yes to the
  drafted line counts, silence does not.
- A plan whose row lacks a brief, whose run line names another repo or command, whose criterion no
  session reaches, or which lacks DD-1 to DD-4 → `bin/pm-plan.sh check` exits 1 and the approval gate
  refuses.
- A session whose dependency is not `done` → feature pickup prints its `order` line and ends the
  session; edge: a dropped dependency reads `blocked` until reconcile re-points it.
- A session closes → step 5.1a writes `done` with the code commit after the commit exists; edge: a
  sync failure is recorded, never halts the close.
- A planning finding blocks only with a repo path, a vault path or a re-runnable command; edge: a URL
  alone stays advisory.
- A legacy workspace (no `plan.md`) keeps its shard readers; edge: reconcile converts it only after
  the operator confirms the row mapping.
- Thread `→pm` is drained only by `/v-pm reconcile`. The contracts-drift check is deterministic.
- A plan whose product makes an LLM call at runtime for its users → `planning/agent-systems` takes a
  trigger seat before `planning/harness-engineer`; edge: developer tooling for Claude Code seats
  `harness-engineer` only.
- A plan with `goal_fit: required` → `bin/gate.sh goal` refuses it until every `## Goal cases` row has a
  live owning session and the runtime estimate is within the operator's limit; edge: a plan without the
  key gets one note.
- Two consecutive todo sessions of one repo whose brief rows fit in `session_max_changes` → refused
  unless one scope states `split: <reason>`; edge: a glob row counts as one change.
- A plan with `goal_fit: required` and an empty `baseline` row → each session pickup runs its goal
  script and refuses one that passes; edge: a script not written yet writes nothing and retries.
- The last session close → `gate.sh goal last` runs the goal script; a failure → `/v-pm reconcile`
  names the failing cases with `gate.sh goal failing` and `pm-plan.sh gap` appends one session per
  repo; edge: the fourth gap round is refused.
- An answer without a verdict, a broken one, or a part left to nobody → `bin/gate.sh answers` and `bin/pm-plan.sh
  check` exit 1; edge: a plan without the `answers` key passes.
- An answer assigned to a session → `bin/answers.sh brief` writes its exact words into that brief, and a stale
  block is refused; edge: `/v-do` writes no plan, so it may own no answer.

## Coupling
- Reuses `commands/v-team/steps/03-propose-loop.md` §(c) to §(f); runs no `(f2)`.
- Reads elicitation from `commands/_shared/elicitation.md`, which states the `/v-pm` refusal once.
- `/v-method` reads the session count from `plan.md`.

## Gotchas
- `~/vault/_features` is a separate committed vault with no upstream on this machine, so a claimed row
  stays local until it gets one.
- `contracts.md` must stay structured or the drift check degrades.

## Sessions
- [[../sessions/2026-07-03-1240-v-pm-cross-project-planning]]
- [[../sessions/2026-07-03-1559-vpm-business-knowledge-center]] — requirements knowledge center (1+ repos), id chain, ADR-014
- [[../sessions/2026-10-12-1042-v-pm-planning-loop]] — read-only planner, planning panel, session split, ADR-033
- [[../sessions/2026-10-20-1934-agent-systems-lens]] — agent-systems planning lens, eight agent skills
- [[../sessions/2026-11-08-1337-plan-goal-fit]] — goal fit gate, goal-case ownership, session-merge rule, goal-fit lens
- [[../sessions/2026-11-08-1626-plan-goal-fit-s2]] — goal runs at pickup and close, gap loop
- [[../sessions/2026-11-15-1730-master-close-delivery-m1]] — generated master page, `gate.sh human` for masters, one publish routine at capture and close
- [[../sessions/2026-12-26-1215-owner-answers]] — the operator's answers kept word for word, `gate.sh answers`, ADR-037
