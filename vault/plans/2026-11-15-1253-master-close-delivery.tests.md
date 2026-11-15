---
type: plan
project: vault
slug: 2026-11-15-1253-master-close-delivery-tests
tags: [plan, test-design]
---

# 2026-11-15-1253-master-close-delivery — test design dossier

Each row is one case; `2026-11-15-1253-master-close-delivery.md` `## Test backlog` names the test that covers it.

| case | input | expect |
|------|-------|--------|
| render | fixture master, two waves | waves in `pm-plan.sh order` order; one card per row; `evidence` on the done row; brief in `<details>` |
| determinism | render twice; another `TZ` and working directory; host render against the container | identical bytes; equal to `expected.html` |
| race | two clones close rows S1 and S3 and push their pages | the second pull rebases cleanly through `merge=union`; the merged page is refused as stale; the re-render equals a fresh render of the merged plan |
| race, adjacent rows | two clones close rows S1 and S2 | `plan.md` still conflicts and the pull exits 1; the page reports no conflict |
| kind | `/v-pm` master; plan with `arch_spec`; `/v-team` master without `arch_spec`; `/v-pm` master with a URL and no `plan.human.html`; tag `feature-planner` | `master`; `human`; `none`; `none`; `none` |
| escaping | brief with `<script>`, mermaid `click`, `\|` in a cell | escaped; `click` dropped; one pipe |
| gate human | `/v-pm` master without key; empty key; fresh page; edited plan; edited brief | note; refuse; ok; refuse naming the line; refuse |
| gate human, other plans | `/v-team` master with no `arch_spec` and an empty `human_plan:`; plan with `arch_spec` | exit 0, no output; `render-human.sh` decides as before |
| targets | three targets, clean merges | three branches cut from each target, first parent on the target, three pushes, three `POST`s with title and description |
| `{branch}` | session branch checked out in another worktree | branch pushed unchanged, one pull request, caller HEAD unchanged |
| no fixed names | repo whose base is `trunk` and only target `qa`; `pr_protected: prod` | `trunk`, `qa`, `prod` refused as session names; `main` accepted as an ordinary name |
| protected | branch `main` with `main={branch}`; `+{branch}`; `{branch}:master`; name equal to a target | exit 1, zero pushes on the bare origin |
| reuse | name on origin; open pull request; leftover worktree of another branch | merge into it; no second `POST`; refuse the foreign worktree |
| conflict | `staging` edits the same line | exit 3 naming file and worktree; `develop` already opened; `--continue staging` opens the third |
| config | no key; pattern without `{branch}`; target absent on origin; session `VAULT.md` lacks the key that origin has; approval copy differs | no push; refuse; exit 1; origin's key used; exit 1 |
| token | file outside `~/.keys/`; mode 644; host not `bitbucket.org`; good file under `bash -x` | exit 2, no read, no request; value absent from all output |
| hooks | vault-guard `pre-push` with `qg`; without `qg`; merge hook refusing | `qg run push` per branch; exit 5; exit 6 |
| drift | target behind the session base by 30 commits, `pr_drift_warn: 20` | drift line printed and in the description |
| where | session merged into `develop` only; framework repo with no `pr_targets` | `deployed: develop yes`, `staging no`, `master no`; `deployed: main yes` |
| session branch | session on `main`; on a feature branch containing base; dirty worktree; one `done` dependency | cut from `origin/<pr_base>`; kept; refused; dependency branch merged |
