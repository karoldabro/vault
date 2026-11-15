---
type: session
project: vault
date: 2026-11-15
topic: master-close-delivery plan
files_touched: [vault/plans/2026-11-15-1253-master-close-delivery.md, vault/plans/2026-11-15-1253-master-close-delivery.arch.md, vault/plans/2026-11-15-1253-master-close-delivery.trail.md, vault/plans/2026-11-15-1253-master-close-delivery.human.html]
decisions: []
tags: [session, planning, v-pm, delivery, pull-requests, master-page]
---

# master-close-delivery plan

## Goal
Plan the repair of the two Digitally reports on how `/v-pm` master plans run, so a session close needs no operator prompt.

## Did
- Read `vault/reports/2026-11-07-1400-plans-pass-gates-without-reaching-the-goal.md` and `vault/reports/2026-11-07-1401-plan-state-and-delivery-need-manual-prompts.md`.
- The first report was built as plan-goal-fit S1 and S2 (`1.17.0`) but never applied to `~/vault/digitally-core/plans/device-sync-tests/plan.md`; the second was untouched.
- Wrote and committed the approved master plan `vault/plans/2026-11-15-1253-master-close-delivery.md` with its spec, trail and page (`eb4c526`). Page: https://claude.ai/artifact/AwLtCvRBKa8QCic2uwaYPF.
- Five sessions. M1: master page renderer and close republish. M2: session branch, per-target pull requests, git-read deployment status. M3: device-tests targets and the device-sync-tests page. M4: device-sync-tests goal tables. M5: digitally-core `VAULT.md` with three targets.

## Learned
- `commands/v-work/steps/04-execute.md` §4.1 forbids creating a branch, so device-tests sessions commit on local `main`; 4 commits sit unpushed there.
- digitally-core has no `VAULT.md`; `bin/vault-init.sh` refuses it because `~/vault/digitally-core` already exists for device-tests.
- digitally-core develop lacks 110 master commits and staging lacks 10, so a merged `dev-` pull request carries them.
- `delivery_command` in `VAULT.md` is the end-to-end run command, not git delivery.
- No framework script writes `~/vault/_global/config.md`.

## Behaviors & rules
- Repo declares no `pr_targets` → the close cuts no branch and pushes nothing; edge: the framework repo stays on `main`.
- Session branch, or a resolved target name, equals `pr_base`, a target or a `pr_protected` name → `deliver.sh` exits 1 with no push.
- Branch names come only from the repo's `VAULT.md` → the framework names no environment branch.
- A dependent session starts → it merges each `done` dependency's session branch, since pull requests stay unmerged.
- Where a session's work landed → read from git each run (`merge-base --is-ancestor`), never from a written status.
- Token path → `~/vault/_global/config.md`, under `~/.keys/`, mode 600; never a repo file.

## Next
- Operator: Bitbucket token, branch-name confirmation, one-time merge of the `vault-pr-config` branches, device-sync-tests runtime limit (rows in the plan's `## Open & deferred`).
- Run M1: `/v-team /home/kdabrow/workspace/vault/vault/plans/2026-11-15-1253-master-close-delivery.md#M1`.
- M4 can run now in parallel once the runtime limit is set.

## Refs
- [[../plans/2026-11-15-1253-master-close-delivery]]
- [[../plans/2026-11-08-1337-plan-goal-fit]]
- [[2026-11-08-1626-plan-goal-fit-s2]]
- [[../features/v-pm]]
