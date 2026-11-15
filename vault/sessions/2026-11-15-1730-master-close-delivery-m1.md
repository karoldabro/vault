---
type: session
project: vault
date: 2026-11-15
topic: master-close-delivery M1 — master page renderer, page check, close republish
continues: [[2026-11-15-1253-master-close-delivery-plan]]
files_touched: [bin/render-master.sh, lib/master-render.sh, lib/master-check.sh, lib/human-check.sh, lib/human-render.sh, templates/master-page.html, commands/_shared/master-page.md, commands/_shared/human-plan.md, commands/v-work/steps/05-commit-capture.md, commands/v-pm/steps/05-capture.md, commands/v-team/steps/03-propose-loop.md, commands/v-team.md, templates/feature-plan.md, templates/master-plan.md, lib/shared-module-rules.tsv, vault/decisions/ADR-033-v-pm-planning-loop.md, vault/architecture/session-gates.md, checks/master-close-delivery-goal.sh, checks/master-close-delivery-C1.sh, checks/master-close-delivery-C2.sh, checks/master-close-delivery-tests.sh, tests/unit/master-page.bats, tests/fixtures/master-page/, tests/unit/v-work.bats, tests/unit/v-pm.bats, tests/unit/v-team.bats]
decisions: [ADR-033]
tags: [session, v-team, master-plan, human-page, artifact, v-pm]
---

# master-close-delivery M1 — master page renderer, page check, close republish

## Goal
Build session M1 of `vault/plans/2026-11-15-1253-master-close-delivery.md`: a generated `/v-pm` master page, its stale check, and one publish routine the close and `/v-pm` capture run without an operator prompt.

## Did
- `bin/render-master.sh` + `lib/master-render.sh` render `plan.human.html` from `plan.md` and the briefs: need, goal line, `Needs you`, waves, session graph, one card per session; a done row shows no brief body. `--kind` prints `master|human|none`; `--record` writes `human_plan` and `*.human.html merge=union` into the plan folder's `.gitattributes`.
- `master_is_vpm` and `master_page_kind` in `lib/master-check.sh`; `lib/human-check.sh` checks master pages through them.
- `lib/human-render.sh` shares `HUMAN_AWK_SECTIONS`, `HUMAN_AWK_TITLE`, `human_title_h1`, `human_assemble`; 20 existing human pages render byte-identical.
- One `## Publish` routine in `commands/_shared/human-plan.md`; `/v-team` §(g), close §5.1b and `/v-pm` capture §5.3a link it. ADR-033 decision 1 allows the page publish.
- Goal script `checks/master-close-delivery-goal.sh` (fails all 13 scripted cases today, exit 1) and checks C1, C2 (both MET via `gate.sh verdict --run`).
- Tests MCD-T1 to MCD-T11 plus split cases; plugin 1.18.0. Commits `82a38ff`, `f386eeb`.

## Learned
- The Artifact tool refuses the first publish to a URL the conversation has not read.
- Reading this plan's page put about 15 KB of HTML into context. A 200 KB master page costs that much at every close.
- `vault-sync.sh` keeps the local commit after a rejected push and aborts a conflicting rebase.
- Git 2.43 honours a committed `merge=union` attribute during `pull --rebase --autostash`. Adjacent `## Sessions` rows still conflict in `plan.md`.
- `gate.sh verdict` treats a criterion as due only when every covering work item's status is exactly `DONE` (uppercase); a lowercase `done` leaves it "not due".
- A goal criterion covered only by the session that writes the goal script becomes due at that session's close; each later session's final item must also cover it.
- `tests/run.sh` reads only its first argument.
- 7 unit tests already fail at `4a96dda` (document-standard, plan-probes T-14, research-clarify, sandbox-probe T-3/T-4, test-hooks-tools-rename); plan-probes budget tests pass on the host and flake in the container.

## Behaviors & rules
- A plan with no `arch_spec`, an inline `tags` list holding `feature-plan`, and a `## Sessions` row → `--kind` prints `master`; edge: an artifact URL with no `plan.human.html` → `none`; an `arch_spec` → `human`.
- `gate.sh human` on a `/v-pm` master with no `human_plan` key → note, exit 0; empty key → refused; edited plan or brief → refused as stale with the first differing line.
- The publish routine stops on kind `none` and on a master without the key → nothing is published.
- After a refused publish → publish again only when the render differs; never pass `force`.
- Two clones closing non-adjacent rows → the second pull rebases cleanly; the union-merged page is refused as stale until re-rendered.

## Next
- M2 (session branch and per-target pull requests) is runnable; M4 waits on the operator's runtime limit.
- Operator rows added to the plan: the adjacent-row `plan.md` conflict, and migrating `social-platform-replacement`'s own page.
- The device-sync-tests page is 202,869 bytes against the 204,800 budget.

## Refs
- [[../plans/2026-11-15-1253-master-close-delivery]]
- [[../decisions/ADR-033-v-pm-planning-loop]]
- [[../features/v-pm]]
- [[2026-11-15-1253-master-close-delivery-plan]]
- [[2026-09-24-2013-human-page-essentials]]
