---
type: plan
project: vault
slug: 2026-11-15-1253-master-close-delivery
repos: [vault, /home/kdabrow/workspace/digitally/device-tests, /home/kdabrow/workspace/digitally-core]
status: approved
goal_fit: required
process_record: 2026-11-15-1253-master-close-delivery.trail.md
arch_spec: 2026-11-15-1253-master-close-delivery.arch.md
human_plan: https://claude.ai/artifact/AwLtCvRBKa8QCic2uwaYPF
session_of:
session:
tags: [plan, master-plan, v-pm, v-work, close, delivery, pull-requests, human-page]
---

# 2026-11-15-1253-master-close-delivery — plan

## Task

Closing a session of a master plan needs no operator prompt after approval. The close re-renders the master plan's operator page from `plan.md` and republishes it to the same link. The close also opens one pull request per environment the repo declares. For each target it cuts a branch from that target and merges the session branch into it. It resolves conflicts, pushes, and opens or reuses the pull request. A session in such a repo starts its own branch from the base branch, so there is always a session branch to deliver.

Five sessions. M1 builds the master page renderer and the close-time republish. M2 builds the session branch and the per-environment pull requests. M3 applies both to device-tests and its device-sync-tests page. M5 onboards digitally-core with its three targets. M4 puts the device-sync-tests plan under the goal checks, which closes the first report.

Keywords: `master page`, `render-master`, `pr_targets`, `pr_base`, `deliver.sh`, `stg-`, `close`, `republish`, `goal_fit`.

Repairs `vault/reports/2026-11-07-1401-plan-state-and-delivery-need-manual-prompts.md`, and closes `vault/reports/2026-11-07-1400-plans-pass-gates-without-reaching-the-goal.md` by applying its built checks to the plan it was found on.

## Open & deferred

| item | owner | status | unblocks |
|------|-------|--------|----------|
| Choose how develop and staging receive a session cut from master. develop lacks 110 master commits and staging lacks 10 (`git rev-list --count origin/develop..origin/master`), so a merged `dev-` branch carries them into every develop pull request. Default: merge as directed; `deliver.sh` prints the count and marks the pull request description when it exceeds `pr_drift_warn` (default 20) | operator | open | M2-W1 |
| Create a Bitbucket access token with `pullrequest:write` for workspace `godigitally`, save it as `~/.keys/digitally/bitbucket-pr.token` mode 600, and add its line to `~/vault/_global/config.md` | operator | open | M3, M5 |
| Merge the two config branches M3 and M5 push (`vault-pr-config`) into `origin/main` of device-tests and `origin/master` of digitally-core; `deliver.sh` reads the keys only from there | operator | open | C5, C8 |
| Confirm the digitally-core names: `develop=dev-{branch}`, `staging=stg-{branch}`, `master={branch}-master`. origin holds 30 `dev-*`, 13 `stg-*` and 8 `*-master` branches | operator | open | M5 |
| Set the device-sync-tests goal limit and its unit: one `release:gate` run (plan.md:75-79 estimates 64 min of 70) or one APK cycle with the full tier (about 35 h over two nights). The estimate must include the runs the goal needs first | operator | open | M4 |
| Two closes of adjacent `## Sessions` rows conflict in `plan.md`, so the second `vault-sync.sh pull` aborts; this predates M1 and affects the §5.1a row write. Decide whether to file it with `/v-report` | operator | open | parallel closes in one wave |
| Migrate `~/vault/_features/social-platform-replacement/` to the framework page: delete `page/` and the publish instruction at `plan.md:104`, then run `bin/render-master.sh`. Until then `--kind` prints `none` for it, because it holds a URL and no `plan.human.html` | operator | open | that master's page at close |
| After M3 and M5, close the first device-sync-tests session approved on plugin `1.19.0` and the first digitally-core session, and record C7 | operator | open | C7, G-14 |

## Open questions

| id | question | blocks | searched | status | answer |
|----|----------|--------|----------|--------|--------|
| Q1 | How far does a close take the session branch? | yes | operator, 2026-11-15 | answered | Feature branches start from `master`. Each session ends by opening a pull request into each of `develop`, `staging` and `master`, each from its own branch cut from that target with the feature merged in and conflicts resolved. |
| Q2 | Does `delivery_command` already hold this? | yes | `bin/vault-init.sh:219-243`, `bin/gate.sh:584` | answered | No. `delivery_command` runs the real system end to end. The targets are a new key, `pr_targets`. |
| Q3 | Does any step publish a `/v-pm` master page today? | yes | `grep -rn "human_plan\|Artifact" commands bin lib templates` | answered | No. The device-sync-tests `plan-page.html` (340 KB) is hand-edited in each close. |
| Q4 | Where does a session branch come from today? | yes | `commands/v-work/steps/04-execute.md` §4.1 | answered | Nowhere: §4.1 forbids `git checkout -b`, so device-tests sessions commit on local `main`. |

## Success criteria

| id | criterion | kind | how | check | expect | sessions | verdict | evidence |
|----|-----------|------|-----|-------|--------|----------|---------|----------|
| C0 | WHEN `checks/master-close-delivery-goal.sh` runs THE SYSTEM SHALL print `pass` for every scripted case of `## Goal cases` and exit 0 | delivery | command | `checks/master-close-delivery-goal.sh` | 0 | M1, M2, M3, M4, M5 | | |
| C1 | WHEN `tests/unit/master-page.bats` runs THE SYSTEM SHALL pass T1–T8: the master page renders waves, session cards, briefs and results from `plan.md` with identical bytes each run, and `gate.sh human` refuses a stale master page | behaviour | command | `checks/master-close-delivery-C1.sh` | 0 | M1 | MET | `checks/master-close-delivery-C1.sh` exited 0 |
| C2 | WHEN the step contract tests run THE SYSTEM SHALL pass T9–T11: `/v-pm` publishes the master page at plan creation, and the close re-renders and republishes it from the main session, re-rendering after a refused publish | behaviour | command | `checks/master-close-delivery-C2.sh` | 0 | M1 | MET | `checks/master-close-delivery-C2.sh` exited 0 |
| C3 | WHEN `tests/unit/deliver.bats` runs THE SYSTEM SHALL pass T12–T20, T24–T28, T30, T32–T35 and T37, and the four M2 files keep their size budgets: per-target cut, merge, push and one pull request; `{branch}` pushed as is; protected names refused; conflicts stop with exit 3 and hook refusals with exit 6; reruns open nothing new; the token never reaches output | behaviour | command | `checks/master-close-delivery-C3.sh` | 0 | M2 | MET | `checks/master-close-delivery-C3.sh` exited 0 |
| C4 | WHEN `tests/unit/session-branch.bats` and the step contract tests run THE SYSTEM SHALL pass T21–T23, T29, T31, T36 and T38: the session branch is cut or kept per the rule, the close delivers before closing the row and writes the one `evidence:` line, and the approval block names the targets | behaviour | command | `checks/master-close-delivery-C4.sh` | 0 | M2 | MET | `checks/master-close-delivery-C4.sh` exited 0 |
| C5 | WHEN `bin/deliver.sh /home/kdabrow/workspace/digitally/device-tests --plan` and `gate.sh human ~/vault/digitally-core/plans/device-sync-tests/plan.md` run THE SYSTEM SHALL print the target `main` and report the page fresh at an `https://claude.ai/artifact/` link | delivery | command | `checks/master-close-delivery-C5.sh` | 0 | M3 | | |
| C6 | WHEN `gate.sh goal` and `bin/goal-trace.sh` run on `~/vault/digitally-core/plans/device-sync-tests/plan.md` THE SYSTEM SHALL exit 0 and print `owned N/N`, and its reconcile approval block names the goal, the runtime and `unowned work: none` | delivery | command | `checks/master-close-delivery-C6.sh` | 0 | M4 | | |
| C7 | WHEN the first device-sync-tests session approved on plugin `1.19.0`, and the first digitally-core session, close THE SYSTEM SHALL change the page at their `human_plan` link and open their pull requests with no operator prompt after approval | delivery | observed | no-command: a published Artifact and a forge pull request are seen by the operator. Fails when the operator had to ask for either | | M3, M5 | | |
| C8 | WHEN `bin/deliver.sh /home/kdabrow/workspace/digitally-core --plan` and `gate.sh config /home/kdabrow/workspace/digitally-core` run THE SYSTEM SHALL exit 0 and print one line each for `develop`, `staging` and `master` | delivery | command | `checks/master-close-delivery-C8.sh` | 0 | M5 | | |

## Goal fit

| field | value | evidence |
|-------|-------|----------|
| goal | C0 | `checks/master-close-delivery-goal.sh` |
| runtime limit | 10 min | operator default for one framework test run |
| runtime estimate | 4 min | `checks/master-close-delivery-goal.sh` took 55 s on 2026-11-15 with 3 of 5 bats files; `deliver.bats` and `session-branch.bats` add about 25 git-fixture tests at about 2 s each; an image build adds about 2 min |
| failure paths | 6 | the bats tests stub `gh` and `curl`, so a real Bitbucket rejection first shows in G-14 and C7; M3 and M5 cannot open pull requests without the operator's token row; M4 waits on the runtime-limit row, and an honest full-tier estimate over 70 min refuses C6 (`~/vault/digitally-core/plans/device-sync-tests/plan.md:75-79`); G-3 is decided by step text, so only G-11 and G-14 prove the model followed it; G-10 and G-13 pass only after the operator merges `vault-pr-config` (`## Open & deferred` row 3), after M3 and M5 close; the conflict path and the evidence line are followed by the model from step text, so only T22, T38 and G-14 show it read them |
| goal script | checks/master-close-delivery-goal.sh | |
| baseline | 2026-11-15 exit 1 | `checks/master-close-delivery-goal.sh` |
| last run | | |

## Goal cases

| id | case | count | owner | status |
|----|------|-------|-------|--------|
| G-1 | master page renders | 1 | M1 | pass |
| G-2 | stale master page refused | 1 | M1 | pass |
| G-3 | close republishes master page | 1 | M1 | pass |
| G-4 | one pull request per target | 1 | M2 | pass |
| G-5 | conflict stops and resumes | 1 | M2 | pass |
| G-6 | rerun opens no second pull request | 1 | M2 | pass |
| G-7 | close writes pull request links | 1 | M2 | pass |
| G-8 | session branch cut from base | 1 | M2 | pass |
| G-9 | protected branch names refused | 1 | M2 | pass |
| G-10 | device-tests main target planned | 1 | M3 | todo |
| G-11 | device-sync-tests page fresh at artifact link | 1 | M3 | todo |
| G-12 | device-sync-tests goal tables owned | 1 | M4 | todo |
| G-13 | digitally-core three targets planned | 1 | M5 | todo |
| G-14 | live close needed no prompt | 1 | operator | todo |

## Definition of done

| id | line | state | evidence |
|----|------|-------|----------|
| D1 | `./tests/run.sh tests/unit` fails no test that passes on `9d8f410` | | |
| D2 | `./bin/doc-lint.sh --changed` reports no finding on the new and changed Markdown files | | |
| D3 | `./bin/gate.sh verdict <session plan> --run` exits 0 for each session | | |
| D4 | `make release-check` passes; M1 ships `1.18.0`, M2 ships `1.19.0` | | |

## Verified current state

- The close sets the master row with `pm-plan.sh set` and pushes the vault; it renders and publishes nothing · `commands/v-work/steps/05-commit-capture.md` §5.1a · 2026-11-15
- §5.1 ends with "Leave pushing to the operator"; the rule is registered in `lib/shared-module-rules.tsv` and `vault/check-budget.md` · 2026-11-15
- §4.1 forbids creating a branch · `commands/v-work/steps/04-execute.md:16-17` · 2026-11-15
- `bin/gate.sh human` exits 0 silently on a plan without `arch_spec`; `commands/_shared/human-plan.md` `## Gate order` owns that order · `commands/_shared/human-plan.md:99` · 2026-11-15
- `lib/human-render.sh` holds its shared awk as the string `HUMAN_AWK_LIB`; `block()` reads globals `L`, `NL`, `colsel`; callers source `bin/gate.sh` first · `lib/human-render.sh:7-13` · 2026-11-15
- `vault_key` lives in `lib/arch-check.sh:41`; `cmd_config` reads keys with its own `sed` · `bin/gate.sh:600` · 2026-11-15
- `bin/pm-plan.sh order <plan>` prints `wave id status readiness repo brief` per row · `bin/pm-plan.sh:69-104` · 2026-11-15
- device-sync-tests has no `human_plan` and no `goal_fit`; `goal-trace.sh` exits 2 on it; its page `plan-page.html` was hand-edited in nine vault commits from 2026-11-06 to 2026-11-08 · 2026-11-15
- device-tests local `main` is 4 commits ahead of `origin/main` (S4b and S7a0 merges); origin also holds `feat/s1-pool-provisioning` and `feat/s6-multi-device`; S7a runs in worktree `device-tests-s7a` on `feat/s7a-case-runner`; `VAULT.md` is tracked · `git -C ~/workspace/digitally/device-tests status -sb` · 2026-11-15
- digitally-core has no `VAULT.md`; origin is Bitbucket Cloud `godigitally/digitally-core` with `develop`, `staging`, `master` · 2026-11-15
- device-tests carries vault-guard `pre-merge-commit` and `pre-push` hooks; digitally-core holds only `*.sample` hooks · `.git/hooks/` · 2026-11-15
- `pm-plan.sh set` keeps only the first line of a newline-joined value, and `gate.sh master`, `pm-plan.sh order` and `render-master.sh` still pass · `bin/gate.sh:201-230` · 2026-11-15
- `scripts/staging-hook.sh:98-99` refuses `git commit` without a pathspec · 2026-11-15

## Decisions

| decision | reason | record |
|----------|--------|--------|
| A `/v-pm` master gets its page from `bin/render-master.sh`. A plan is a `/v-pm` master when it names no `arch_spec`, its frontmatter `tags` hold the exact token `feature-plan`, and `## Sessions` holds a table (`master_is_table`). A master whose `human_plan` is an artifact URL with no `plan.human.html` beside it keeps a page made elsewhere and reads `none`. A plan with `arch_spec` reads `human`; every other plan reads `none`. One function, `master_page_kind` in `lib/master-check.sh`, decides; `bin/render-master.sh --kind <plan>` prints the kind, and `lib/human-check.sh` calls the same function | waves, briefs and results do not fit `templates/human-plan-sections.tsv`; `templates/plan.md` writes an empty `human_plan:` key, so a `## Sessions` test alone would refuse every `/v-team` master in a repo without `arch_profile`; 10 plans with a Sessions table, a URL and no tag exist in agent-control and animation-studio; `social-platform-replacement` publishes its own `page/render.py` page | Q3; `templates/plan.md:9`; `templates/feature-plan.md:9` |
| `lib/master-render.sh` prepends `$HUMAN_AWK_LIB` to its own awk program, takes wave order and brief paths from `pm-plan.sh order`, reads `scope` and `evidence` with `table_header`, `col_index` and `cell`, and fills the skeleton with `HUMAN_AWK_ASSEMBLE` and the title reader of `lib/human-render.sh`, which moves into a named string. `bin/render-master.sh` sources `bin/gate.sh` like `render-human.sh` | one escaping, mermaid, table and skeleton rule set | `lib/human-render.sh:12-13,361-396`; `bin/pm-plan.sh:43-58` |
| The master page has its own skeleton, `templates/master-page.html`, with the colour tokens of `templates/human-plan.html` plus wave and card styles. `templates/human-plan.html` stays byte for byte | any change to the human skeleton makes every published human page stale | `lib/human-check.sh:70` |
| The page is a pure function of `plan.md` and the one brief per row that `pm-plan.sh order` names. It shows a brief by its file name, never by its absolute path. A brief's frontmatter is dropped and its `#`/`##` headings render at one fixed level. A row not `done` shows its whole brief; a `done` row shows its scope, result and run line only, so the device-sync-tests page stays under 200 KB. The goal line shows the goal criterion's id and text, never `baseline` or `last run`. The page reflects the last close or `/v-pm` capture; a claim leaves it stale until the next close. `human-plan.md` `## Gate order` step 2 gains the master path: no `human_plan` key prints a note, an empty key refuses, a differing `render-master.sh` render refuses. `master-page.md` links to that order and states none of it | one home per rule; 16 older masters keep running; the same plan renders the same bytes on every machine | `lib/human-check.sh:3-5`; `bin/pm-plan.sh:91` |
| One publish routine, `commands/_shared/human-plan.md` `## Publish`, serves `/v-team` propose §(g), the close §5.1b and `/v-pm` capture §5.3a; each links it in one line and restates none of it. Scripts decide everything but the Artifact calls: `render-master.sh --kind` picks the renderer or stops, `gate.sh human` decides that the page is current, and `render-master.sh --record` writes `human_plan` and `.gitattributes`. The model only reads, publishes and reports, from the main session | the Artifact tool refuses the first publish to a link the conversation has not read; the page is generated, so the newest render of the pulled plan is the merged version; the next close republishes the whole page, so a missed publish heals itself | report `## Consequence`; Artifact tool contract; `commands/v-team/steps/03-propose-loop.md:234-243` |
| The folder of every plan with a page carries `.gitattributes` with `*.human.html merge=union`, written by `render-master.sh --record` when absent and pushed with the page. A folder-level file needs no guess at the vault root. The page then adds no conflict of its own to a rebase. A union-merged page is stale until the next publish routine re-renders it, and `gate.sh human` reports it as stale | `bin/vault-sync.sh` keeps the local commit after a rejected push and aborts a conflicting rebase, so two parallel closes committing different pages would block every later pull on that machine | `bin/vault-sync.sh:20-21,128-131,188-190`; wave 8 of device-sync-tests runs 5 sessions |
| This plan's test titles start `MCD-T<n>:`. The goal script and the criterion checks first grep `^@test "MCD-T<n>:` in the file the `## Test plan` table names, then match `^ok [0-9]+ MCD-T<n>:` without `# skip` in that file's TAP output, and fail on any `^not ok [0-9]+ MCD-T<n>:` line. Each mapped id titles exactly one test, `MCD-T<n>: <case>`. They run `tests/run.sh` once per file, because it reads only its first argument. Bats output goes to a temporary file, never stdout or stderr; a run that printed no `1..N` line is exit 2 | `T9`, `T11` and `T29` already title other plans' tests in `tests/unit/gate.bats` and `tests/unit/v-work.bats` | `grep -n '^@test "T' tests/unit/*.bats` |
| `/v-pm` capture renders, publishes and writes `human_plan` when it creates the master. Publishing the master page is the one write `/v-pm` makes outside the vault; ADR-033 decision 1 says so | the page exists before the first close | Q3; `vault/decisions/ADR-033-v-pm-planning-loop.md:36` |
| `VAULT.md` `## definition of done` gains `pr_base: <branch>`, `pr_targets: <target>=<pattern>, ...` (one or more targets, any names, any order) and `pr_protected: <branch>, ...`, where `{branch}` is the session branch. The framework names no environment branch anywhere: base, targets and protected names come only from the repo. Absent `pr_targets`: no branch is cut and nothing is pushed, as today | flows differ per repo and per company: trunk with `main` only, three environments, release branches | Q1, Q2; operator, 2026-11-15 |
| `lib/pr-config.sh` is the one reader of the delivery keys. `pr_config_read <repo>` fetches origin, takes the base from `git symbolic-ref refs/remotes/origin/HEAD`, or from `git ls-remote --symref origin HEAD` when that ref is absent, and reads `pr_base`, `pr_targets`, `pr_protected`, `pr_setup_command` and `pr_drift_warn` from `origin/<base>:VAULT.md` through `git show` into a temporary file and `vault_key`. It exits 1 when origin's `pr_base` differs from origin's HEAD or `VAULT.md` cannot be parsed, and 7 when origin cannot be fetched or read. `pr_targets_parse` returns `<target> <pattern>` pairs and refuses a pattern without `{branch}`, a pattern starting with `+`, a pattern holding `:`, and a resolved name that fails `git check-ref-format --branch`. `bin/gate.sh config` parses the working tree's `VAULT.md` through the same function | one parser gives `gate.sh config` and `deliver.sh` the same answer; a worktree cut before the key landed still finds it | `git -C ~/workspace/digitally/device-tests symbolic-ref refs/remotes/origin/HEAD` prints `origin/main`; digitally-core prints `origin/master` |
| `bin/deliver.sh <repo> --plan --record <session plan>` writes `pr_base`, `pr_targets`, `pr_protected` and `pr_setup_command` into the session plan's frontmatter and prints the approval Impact line, naming `the session branch` while a protected branch is checked out. `deliver.sh` compares the parsed pairs of those keys, and `pr_setup_command` as written, against origin's and exits 1 on any difference; a session plan with no pinned keys exits 1 as `config (unpinned)`. `--plan` without `--session` pins nothing and prints `unpinned` | a `VAULT.md` commit on the session branch cannot change the base, the targets or the protected names after approval | `vault/indications/automated-cr-safety.md` |
| `bin/session-branch.sh <repo> <master>#<id>` or `--name <name>` settles the session branch before the first edit when origin's `VAULT.md` sets `pr_targets`; `04-execute.md` §4.1 is its one home and `feature-pickup.md` §0.3 links there. A dirty worktree exits 1. An unprotected current branch that shares history with `origin/<pr_base>` is kept. A protected branch or a detached HEAD gets `<name>` cut from `origin/<pr_base>`; `<name>` is the brief's file name without `.md`, or `<id>-<master slug>` when the row names no brief. For each `done` row in `depends` whose `repo` equals this repo, it merges `origin/<branch>`, where `<branch>` is that row's `evidence` `branch:` entry read by `evidence_field`; a missing entry or a branch absent from `git ls-remote` exits 1 naming the row, a conflict exits 3. Exits and §4.1's action: 0 `session-branch: kept\|cut <name>` and the session goes on; 1 refused and 2 unreadable stop the session with the printed reason; 3 the session resolves and commits the dependency merge in its own worktree, then reruns the script; 7 stops the session as origin unreadable | pull requests stay unmerged, so a dependent session needs its predecessors' branches; a resumed operator branch keeps its own commits | Q4 |
| `bin/deliver.sh <repo> [<branch>] --session <session plan> [--continue <target> [--draft]] [--plan [--record <session plan>]] [--where <master>#<id>]` pushes the session branch first, then delivers each target, then prints one last line: `evidence: <sha>; branch: <name>; <target> <url>; ...`. With `pr_targets` absent on origin it pushes nothing, exits 0 and prints `evidence: <sha>`. §5.1a passes that line unchanged as `evidence=`. `pm-plan.sh set` (`cmd_set`) refuses a value holding a newline with `die`, exit 2, before it takes the lock, and leaves the plan unchanged. A session plan without `session_of` uses its frontmatter `slug` as the session id, and its `evidence:` line goes into the completion report | one table cell holds one line; a newline-joined value kept only its first line and every check passed | `table_set` splits `TS_SPECS` on newlines, `bin/gate.sh:201-230` |
| `deliver.sh` exits 1 before any push when the session branch, or a resolved name, equals `pr_base`, any target, or a name in `pr_protected`. Every push is `git push origin refs/heads/<name>:refs/heads/<name>` without force | a session on `main` with pattern `{branch}` would push straight onto shared `main` | device-tests `main` 4 ahead |
| A pattern of exactly `{branch}` pushes the session branch as it is and opens a pull request into the target, with no worktree, cut or merge | the branch is already checked out in the session worktree | `git -C device-tests worktree list` |
| Any other pattern works in a worktree at `${XDG_STATE_HOME:-~/.local/state}/vault/deliver/<repo name>/<target>/<name with / as __>`, where `<repo name>` is the basename of the parent of `git rev-parse --git-common-dir`. An existing worktree is reused only when its HEAD branch is `<name>` and its `git rev-parse --git-common-dir` equals the repo's; one holding `MERGE_HEAD` without `--continue` exits 3 again with the same file list. A new worktree is `git worktree add -B <name> <path> origin/<name>`, or `origin/<target>` when the name is not on origin; `-B` is used only there, on a name `deliver.sh` derived. An open pull request from `<name>` into the target whose title does not start with `<session id>:` exits 1 naming the collision. `pr_setup_command` runs in the worktree before the merge when the repo has a `pre-merge-commit` hook. Then `git merge --no-ff --no-edit <session branch>`, push, find or open the pull request. No `--force`, no `reset --hard`; removal is `git worktree remove` of a path under the state root; an empty, `/` or relative `HOME` refuses, an `XDG_STATE_HOME` of `/` refuses, and an empty or relative `XDG_STATE_HOME` is ignored as the XDG spec says | a refused push leaves a local branch, a stale local branch shadows origin, and an unfinished merge blocks a second merge | `git worktree add -b` on a leftover branch exits 255; a second merge over `MERGE_HEAD` exits 128 |
| A failed merge is classified by `git ls-files -u`: unmerged entries are a conflict, exit 3; none with `MERGE_HEAD` present is a hook refusal, so `deliver.sh` runs `git merge --abort` and exits 6; no `MERGE_HEAD` means git refused to start the merge, and `deliver.sh` exits 6 naming the untracked files | a refusing `pre-merge-commit` hook and a conflict both make `git merge` exit 1 | device-tests `.git/hooks/pre-merge-commit` runs `guard.sh commit` |
| `deliver.sh --continue <target>` checks that `git ls-files -u` is empty, concludes the merge with `git commit --no-edit`, checks `git merge-base --is-ancestor <session tip> HEAD`, then pushes and opens the pull request; `--draft` opens it as a draft. A refused `git commit` exits 6 without `merge --abort`, so the resolved index stays. It then runs the remaining targets as a rerun does, and its last line lists every target | `scripts/staging-hook.sh:98-99` refuses a commit without a pathspec, and git refuses a pathspec commit during a merge | `git commit -m m f` during a merge exits 128 |
| Before each merge `deliver.sh` prints `deliver: <target> carries <n> commits from <pr_base>`, where `<n>` is `git rev-list --count $(git merge-base <session branch> origin/<pr_base>) ^origin/<target>`, and above `pr_drift_warn` adds that line to the description | the operator sees what the pull request carries beyond the session | Open row 1 |
| A vault-guard `pre-push` hook is detected; `deliver.sh` runs `qg run push --ref refs/heads/<name>` for each branch before its push, and exits 5 with the two-step command when `qg` is missing | a gate over 6 minutes loses an SSH push | `~/.claude/CLAUDE.md` "Pushing a gated repo" |
| `lib/forge-pr.sh` holds `forge_pr_token_check`, run before the first push, `forge_pr_find`, `forge_pr_open <title> <description file> <draft>` and `forge_pr_state`, which prints `open`, `merged`, `declined` or `none`. GitHub uses `gh pr list`, `gh pr create` and `gh pr view` with `--repo <host>/<path>` from `forge_detect` of origin; `--state open` already includes drafts. Bitbucket Cloud uses `https://api.bitbucket.org/2.0/repositories/{ws}/{repo}/pullrequests`: the body is built with `jq -n --arg` into a temporary file, the query goes through `curl --get --data-urlencode` with `"` escaped inside the value, and find queries `draft=true` and `draft=false` because the list omits drafts by default | a branch name or subject holding `"` passes `check-ref-format` and would rewrite a hand-built query or body; `gh` without `--repo` can pick an `upstream` remote | `git check-ref-format --branch 'a"b'` exits 0 |
| The Bitbucket token file comes from `~/vault/_global/config.md` key `pr_token.<host>/<workspace>`, read only after `forge_validate_host` and an exact `bitbucket.org` match. `HOME` empty or `/` refuses. `realpath -e <file>` must start with `"$(realpath -e "$HOME/.keys")"/`; `stat` and the read use the resolved path; owner is the operator and mode is 400 or 600. A token holding `"`, `\` or a newline refuses. curl runs as `curl -q --config -` with xtrace off, the token streamed into the `Authorization: Bearer` line and never held in a shell variable; errors print the HTTP status and a fixed text. Every token refusal exits 2 before any push | a repo file must never choose which secret is sent where; `~/.curlrc` could turn on `trace-ascii` | `vault/indications/automated-cr-safety.md` rule 3 |
| Where a session's work landed is read from git and the forge, never from a written status. `deliver.sh <repo> --where <master>#<id>` reads the sha and `branch:` from that row's `evidence` through `evidence_field` and prints `deployed: <target> yes\|no\|unknown` per target after a fetch: `yes` when the session tip is an ancestor of `origin/<target>` or its pull request reads `merged`, `unknown` when the tip or the forge cannot be read. Pickup runs it for every `done` row in `depends` and prints the lines. A repo without `pr_targets`, such as this framework on `main`, prints `deployed: <origin HEAD> yes\|no` | a squash merge is not an ancestor; `unknown` is not `no` | `vault/indications/unreadable-is-not-no.md` |
| Title: `<session id>: <commit subject> (<target>)`. Description: the master row scope, the session plan path relative to the vault root, the `human_plan` link, the commit SHA and the carry line | a reviewer traces each pull request to its session; no home path reaches the forge | — |
| Delivery is the last part of §5.1, before §5.1a, run as a background Bash call (`run_in_background`) with the close acting on its exit notification. A rerun without `--continue` resumes by reusing pushed branches and open pull requests. Exit 3: the session resolves and stages the files in the named worktree, runs `pr_setup_command` and `test_command` there, fixes and reruns at most 3 times, then runs `--continue <target>`; a test that cannot run, or still fails after the third try, adds `--draft` and records `untested resolution <target>` or `failing resolution <target>` in `## Open & deferred`. Exits 1, 2, 4, 5, 6 and 7 record `pull request not opened: <config\|token\|push refused\|gated push\|merge hook\|origin unreadable>` in `## Open & deferred`, exit 5 with the two-step command, and the close goes on. §5.1a writes the `evidence:` line; republish is §5.1b after §5.1a's push | section letters follow execution order; a failed delivery never loses the commit or the row; a gated push can outlast a 10-minute foreground call | — |

## Scope & non-goals

Covers sessions of `/v-work` and `/v-team` in a repo with `pr_targets`, and the page of every master holding `human_plan`. Does not merge pull requests, does not push to a protected name, and does not migrate the other masters to a page (`ls ~/vault/*/plans/*/plan.md ~/vault/_features/*/plan.md` lists 11, device-sync-tests included). A `/v-do` close and a pickup claim change a master row without republishing; the next `/v-work` or `/v-team` close republishes the whole page.

## Artifact lifecycles

| artifact | what requires it | who writes it | who reads it | missing or wrong |
|---|---|---|---|---|
| `<master folder>/plan.human.html` | the operator before approval and after each close | `bin/render-master.sh` | the operator through `human_plan`; `bin/gate.sh human` | stale: `REFUSED human <plan>: human page is stale` |
| `human_plan` in master frontmatter | the close republish | `/v-pm` capture | close §5.1b; `lib/human-check.sh` | absent: note; empty: refused; `file:plan.human.html` after a failed publish: re-rendered and pushed, never published |
| `<plan folder>/.gitattributes` line `*.human.html merge=union` | a rebase of two closes' pages | `bin/render-master.sh --record` | git during `vault-sync.sh pull` | absent: a page conflict aborts the pull, and the close reports `vault-sync.sh` exit 1 |
| `pr_base`, `pr_targets`, `pr_protected` in `VAULT.md` | `bin/session-branch.sh`, `bin/deliver.sh` | the operator | `lib/pr-config.sh` from `origin/<origin HEAD>:VAULT.md`; `bin/gate.sh config` from the working tree | absent: no branch cut, no push; malformed: `gate.sh config` refuses |
| `pr_base`, `pr_targets`, `pr_protected` in session plan frontmatter | the pin check | `deliver.sh --plan --record` at approval | `bin/deliver.sh` | differs from origin's `VAULT.md`: exit 1 |
| `pr_token.<host>/<workspace>` in `~/vault/_global/config.md` | the Bitbucket call | the operator | `lib/forge-pr.sh` | missing, outside `~/.keys/`, or not mode 400 or 600: exit 2 before any push |
| `${XDG_STATE_HOME:-~/.local/state}/vault/deliver/<repo name>/<target>/<name>` | conflict resolution | `bin/deliver.sh` | the session resolving a conflict | removed by `git worktree remove` after its pull request opens |
| `evidence: <sha>; branch: <name>; <target> <url>; ...` line | master row `evidence` | `bin/deliver.sh` | close §5.1a; `bin/session-branch.sh` through `evidence_field` | absent: `pull request not opened: <reason>` in `## Open & deferred`; newline in the value: `pm-plan.sh set` exit 2 |

## Work items

| id | file (exact path) | action | tool | constraint | covers | verification | status |
|----|-------------------|--------|------|------------|--------|--------------|--------|
| M1-W1 | `commands/_shared/master-page.md` | new contract: call and `--kind`, page structure (title, need, goal line, waves, one card per session, brief in `<details>` for rows not `done`, result from `evidence`, open operator items), brief headings and frontmatter, the 200 KB budget, determinism; links to `human-plan.md` `## Gate order` and `## Publish` | Write | ≤ 100 lines | C1 | T1–T8 | DONE |
| M1-W2 | `lib/master-render.sh`, `lib/master-check.sh` | `master_page_kind` in `lib/master-check.sh`, which `bin/gate.sh` already sources; new `master_render <plan> <stdout>`: `$HUMAN_AWK_LIB` plus its own awk over `pm-plan.sh order` and the briefs; `pm-plan.sh order` failing is exit 2 | Write | ≤ 220 lines; POSIX awk; `LC_ALL=C` | C1 | T1–T6 | DONE |
| M1-W16 | `templates/master-page.html` | new skeleton with `<!--TITLE-->` and `<!--BODY-->`, the human page's tokens, light and dark, wave, pill and card styles; no script | Write | ≤ 90 lines | C1 | T1 | DONE |
| M1-W3 | `bin/render-master.sh` | new CLI `render-master.sh <plan> [--stdout]`, sources `bin/gate.sh`, writes `plan.human.html` | Write | ≤ 50 lines; exit 2 unreadable | C1 | T1 | DONE |
| M1-W4 | `commands/_shared/human-plan.md` | `## Gate order` step 2: a `/v-pm` master is checked against `render-master.sh`; new `## Publish`, the one publish routine of the Decisions row | Edit | the single home of the gate order and the publish routine | C1, C2 | T7–T10 | DONE |
| M1-W5 | `lib/human-check.sh` | implement M1-W4 with `master_page_kind`; `arch_fm_has` tells an absent `human_plan` (note) from an empty one (refuse) | Edit | plan with `arch_spec` unchanged | C1 | T7, T8 | DONE |
| M1-W6 | `commands/v-work/steps/05-commit-capture.md`, `commands/v-team/steps/03-propose-loop.md`, `commands/v-team.md` | new §5.1b after §5.1a's push: run the `## Publish` routine, which stops on kind `none`,, then `gate.sh human <master>`; §(g) and the Step 4 human-page lines link the same routine instead of restating it | Edit | ≤ 8 lines in §5.1b | C2 | T9, T10 | DONE |
| M1-W7 | `commands/v-pm/steps/05-capture.md` | new §5.3a after §5.3: run the `## Publish` routine and `gate.sh human` | Edit | ≤ 6 lines | C2 | T11 | DONE |
| M1-W17 | `vault/decisions/ADR-033-v-pm-planning-loop.md` | decision 1 names publishing the master page as the one write outside the vault | Edit | one sentence | C2 | D2 | DONE |
| M1-W8 | `templates/master-plan.md`, `templates/feature-plan.md` | one `human_plan` rule line linking `master-page.md`; the key in the feature frontmatter | Edit | ≤ 140 lines | C2 | T11 | DONE |
| M1-W9 | `tests/fixtures/master-page/plan.md`, `tests/fixtures/master-page/briefs/S1-a.md`, `tests/fixtures/master-page/briefs/S2-b.md`, `tests/fixtures/master-page/expected.html` | copied from `tests/fixtures/pm/valid`, plus one done row with evidence, a `\|` cell, an operator row, and briefs in the `templates/handoff.md` shape holding `<script>` and a mermaid `click` line; `expected.html` rendered on the host | Write | no customer data | C1 | T1–T6 | DONE |
| M1-W10 | `tests/unit/master-page.bats` | MCD-T1 to MCD-T8, including a two-clone union-merge race and the host golden page | Write | — | C1 | `./tests/run.sh tests/unit/master-page.bats` | DONE |
| M1-W11 | `tests/unit/v-work.bats`, `tests/unit/v-pm.bats` | MCD-T9 to MCD-T11 | Edit | grep the step files | C2 | `./tests/run.sh tests/unit/v-work.bats`, then `./tests/run.sh tests/unit/v-pm.bats` | DONE |
| M1-W12 | `checks/master-close-delivery-goal.sh` | goal script: bats files through `tests/run.sh`, Digitally commands on the host; one `pass`/`fail` line per scripted goal case; a case passes when every `MCD-T<n>` test the `## Test plan` table maps to it reads `ok`, and G-10 to G-13 by the commands in that table; order: grep the file and each `@test "MCD-T<n>:` title first, and a miss prints `fail` and runs no bats; only a bats run that printed no `1..N` line, or a missing Digitally repo path, is exit 2 | Write | each line holds its `## Goal cases` text; bats output goes to a file and its path is printed on a line with no case text | C0 | baseline exit 1 | DONE |
| M1-W13 | `checks/master-close-delivery-C1.sh`, `checks/master-close-delivery-C2.sh` | decide C1, C2 | Write | exit 0 met, 1 not met, 2 cannot run | C1, C2 | each runs | DONE |
| M1-W14 | `vault/architecture/session-gates.md` | add one `human <plan>` row to the subcommand table naming human and master pages | Edit | net +1 line, ≤ 200 lines | C1 | D2 | DONE |
| M1-W15 | `.claude-plugin/plugin.json` | `1.18.0` | Edit | minor bump | C1 | `make release-check` | DONE |
| M2-W15 | `lib/pr-config.sh` | new `pr_config_read`, `pr_targets_parse`, `pr_name_resolve`, `pr_protected_check`, `evidence_field`, per the Decisions rows; `vault_key` reads a temporary file written by `git show` | Write | ≤ 120 lines; exit 1 refused or unparsable, 7 origin unreadable; no exit 2, which `deliver.sh` reserves for the token | C3, C4 | T18, T21, T34, T37 | DONE |
| M2-W1 | `bin/deliver.sh` | new CLI per the Decisions rows; a missing or unreadable session plan exits 1 outside `--plan`; exits 0 opened, 1 config, pin, protected name or collision, 2 token, 3 conflict, 4 push refused, 5 gated push, 6 merge hook, 7 origin unreadable; last line `evidence: <sha>; branch: <name>; <target> <url>; ...` | Write | ≤ 220 lines; sources `lib/pr-config.sh` and `lib/forge-pr.sh` | C3 | T12–T19, T24–T28, T32–T34 | DONE |
| M2-W14 | `bin/deliver.sh`, `commands/_shared/feature-pickup.md` | `--where` per the Decisions row; pickup runs it for each `done` row in `depends` and prints the lines | Edit | read-only: fetch only, no push | C3 | T30 | DONE |
| M2-W16 | `bin/session-branch.sh` | new CLI per the session-branch Decisions row | Write | ≤ 100 lines; sources `lib/pr-config.sh` | C4 | T29 | DONE |
| M2-W2 | `lib/forge-pr.sh` | new `forge_pr_token_check`, `forge_pr_find`, `forge_pr_open`, `forge_pr_state` for GitHub and Bitbucket Cloud per the Decisions rows; GitLab and Bitbucket Server exit 1 `not supported` | Write | ≤ 150 lines | C3 | T15, T16, T20, T35 | DONE |
| M2-W3 | `commands/v-work/steps/04-execute.md`, `commands/_shared/feature-pickup.md` | §4.1 runs `bin/session-branch.sh` when origin's `VAULT.md` sets `pr_targets` and acts on its exits; §0.3 links §4.1 in one line; otherwise §4.1 unchanged | Edit | §4.1 is the one home | C4 | T38 | DONE |
| M2-W4 | `templates/VAULT.md` | commented `pr_base`, `pr_targets`, `pr_protected`, `pr_setup_command`, `pr_drift_warn`, with three example flows: trunk (`main={branch}`), one integration branch (`develop={branch}`), three environments (`develop=dev-{branch}, staging=stg-{branch}, master={branch}-master`) | Edit | — | C4 | T21 | DONE |
| M2-W5 | `bin/gate.sh` | `cmd_config` sources `lib/pr-config.sh` and refuses a malformed `pr_targets` through `pr_targets_parse` | Edit | absent key passes | C4 | T21, T37 | DONE |
| M2-W17 | `bin/pm-plan.sh` | `cmd_set` refuses a value holding a newline with `die`, exit 2, before the lock | Edit | — | C4 | T31 | DONE |
| M2-W6 | `commands/v-work/steps/05-commit-capture.md` | delivery at the end of §5.1 per the delivery Decisions row, in the background, with one action per exit; §5.1a passes the `evidence:` line; "Leave pushing to the operator" becomes "push only through `bin/deliver.sh`" | Edit | — | C4 | T22 | DONE |
| M2-W7 | `commands/v-team.md`, `commands/v-team/steps/03-propose-loop.md`, `commands/v-work/steps/03-propose.md`, `commands/v-pm.md` | one line each: run `bin/deliver.sh <repo> --plan --record <session plan>` and put its Impact line in the approval block; `v-pm.md` runs `--plan` without `--record` | Edit | one line each | C4 | T23 | DONE |
| M2-W8 | `lib/shared-module-rules.tsv`, `vault/check-budget.md` | the push rule names `bin/deliver.sh` | Edit | existing row shape | C4 | `gate.sh budget` | DONE |
| M2-W9 | `vault-guide.md` | §1.1 documents the `~/vault/_global/config.md` key `pr_token.<host>/<workspace>`; no script writes that file | Edit | — | C3 | T20 | DONE |
| M2-W10 | `tests/unit/deliver.bats` | T12–T20, T24–T28, T30, T32–T35, T37: bare origin with `main`, `develop`, `staging`, `master` and `origin/HEAD`; `gh`, `curl`, `qg` stubs logging arguments; stub hooks | Write | one `@test "MCD-T<n>: ..."` per id; the token value never appears in stdout, stderr or argument logs, also under `bash -x` | C3 | `./tests/run.sh tests/unit/deliver.bats` | DONE |
| M2-W18 | `tests/unit/session-branch.bats` | T29 on a bare origin | Write | one `@test` per id | C4 | `./tests/run.sh tests/unit/session-branch.bats` | DONE |
| M2-W11 | `tests/unit/gate.bats`, `tests/unit/pm-plan.bats`, `tests/unit/v-work.bats`, `tests/unit/v-team.bats`, `tests/unit/master-close-checks.bats` | T21 in `gate.bats`; T31 in `pm-plan.bats`; T22 and T38 in `v-work.bats`; T23 in `v-team.bats`; T36 in `master-close-checks.bats` | Edit | — | C4 | `./tests/run.sh tests/unit/<file>` per file | DONE |
| M2-W12 | `checks/master-close-delivery-C3.sh`, `checks/master-close-delivery-C4.sh`, `checks/master-close-delivery-tests.sh`, `checks/master-close-delivery-goal.sh` | decide C3, C4; C3 also asserts `wc -l` against the four M2 size budgets; `mcd_ok` fails on a `not ok` line; the goal script reads T29 from `session-branch.bats` and exits 2 when `deliver.sh --plan` exits 7 | Write | — | C0, C3, C4 | each runs | DONE |
| M2-W13 | `.claude-plugin/plugin.json` | `1.19.0` | Edit | minor bump | C3 | `make release-check` | DONE |
| M3-W1 | `/home/kdabrow/workspace/digitally/device-tests/VAULT.md` | `pr_base: main`, `pr_targets: main={branch}`, `pr_setup_command: pnpm install --frozen-lockfile` | Edit | on branch `vault-pr-config` cut from `origin/main`, pushed for the operator's merge; local `main` untouched | C5 | `deliver.sh --plan` | todo |
| M3-W2 | `/home/kdabrow/workspace/digitally/device-tests` local `main` | open one pull request from `catchup-local-main` holding the 4 unpushed commits; write its link into the S4b and S7a0 rows' `evidence` | Bash | `deliver.sh` refuses `main` itself | C5 | pull request link | todo |
| M3-W3 | `~/vault/digitally-core/plans/device-sync-tests/plan.human.html` | render with `bin/render-master.sh`, run `bin/render-master.sh <plan> --record https://claude.ai/artifact/GUQCb5PiXLSo6gtCv51zTE`, then the `## Publish` routine of `commands/_shared/human-plan.md`; the routine stops on a master without the key, so the record comes first | Bash | the returned URL equals that link; `operator-steps.html` stays | C5, C7 | `gate.sh human` | todo |
| M3-W4 | `~/vault/digitally-core/plans/device-sync-tests/plan-page.html` | delete once M3-W3's URL check passed | Bash | through `vault-sync.sh push` | C5 | file gone | todo |
| M3-W5 | `checks/master-close-delivery-C5.sh` | decide C5 | Write | — | C0, C5 | runs | todo |
| M4-W1 | `~/vault/digitally-core/plans/device-sync-tests/plan.md` | `/v-pm reconcile`: `goal_fit: required`, `## Goal fit` with SC0, its script and the operator's limit, `## Goal cases` from catalogue counts, every case owned | Edit | estimate cites plan.md:75-79 | C6 | `gate.sh goal` | todo |
| M4-W2 | `~/vault/digitally-core/checks/dst-goal.sh` | SC0 goal script: `pnpm release:gate --tier release` in device-tests, one line per goal case | Write | exit 0/1/2 | C6 | `gate.sh goal` | todo |
| M4-W3 | `checks/master-close-delivery-C6.sh` | decide C6 | Write | — | C0, C6 | runs | todo |
| M5-W1 | `/home/kdabrow/workspace/digitally-core/VAULT.md` | by hand in the device-tests shape (`vault_path: ~/vault/digitally-core`, `slug: digitally-core`, every definition-of-done key; `vault-init.sh` refuses an existing vault), then `pr_base: master`, `pr_targets: develop=dev-{branch}, staging=stg-{branch}, master={branch}-master`, `pr_setup_command` | Write | names as confirmed by the operator | C8 | `gate.sh config` | todo |
| M5-W2 | `checks/master-close-delivery-C8.sh` | decide C8 | Write | — | C0, C8 | runs | todo |

## Sequencing & dependencies

M1 and M2 both edit `commands/v-work/steps/05-commit-capture.md`, so M2 starts after M1. M3 and M5 need `1.19.0` installed and the operator's token. M4 needs only the operator's runtime limit.

## Sessions

| id | repo | scope | command | status | depends | date | evidence |
|----|------|-------|---------|--------|---------|------|----------|
| M1 | /home/kdabrow/workspace/vault | master page renderer, stale check and close republish: M1-W1 to M1-W17, criteria C1, C2 | /v-team | done | | 2026-11-15 | 82a38ff |
| M2 | /home/kdabrow/workspace/vault | session branch, per-target pull requests and where each session landed: M2-W1 to M2-W14, criteria C3, C4 | /v-team | done | M1 | 2026-11-15 | evidence: e308ceff8d89 |
| M3 | /home/kdabrow/workspace/digitally/device-tests | device-tests targets and the device-sync-tests page: M3-W1 to M3-W5, criteria C5, C7; split: other repo | /v-work | todo | M1, M2 | | |
| M4 | /home/kdabrow/workspace/digitally/device-tests | device-sync-tests goal tables: M4-W1 to M4-W3, criterion C6; split: outside wait | /v-pm reconcile | todo | | | |
| M5 | /home/kdabrow/workspace/digitally-core | onboard digitally-core with three targets: M5-W1, M5-W2, criteria C8, C7; split: other repo | /v-work | todo | M2 | | |

## Cross-session contracts

| id | contract | produced by | consumed by | shape |
|----|----------|-------------|-------------|-------|
| C-1 | master page renderer and its check | M1 | M2, M3 | `bin/render-master.sh <plan> [--stdout]` writes `plan.human.html`; `bin/gate.sh human <plan>` refuses a stale page of a master holding `human_plan`; close §5.1b republishes by URL |
| C-2 | per-target delivery | M2 | M3, M5 | `VAULT.md` keys `pr_base`, `pr_targets: <target>=<pattern>, ...` with `{branch}`, `pr_protected`, `pr_setup_command`, `pr_drift_warn`, read from `origin/<origin HEAD>`; `~/vault/_global/config.md` key `pr_token.<host>/<workspace>`; `bin/session-branch.sh <repo> <master>#<id>`; `bin/deliver.sh <repo> [<branch>] --session <session plan> [--continue <target> [--draft]] [--plan [--record <session plan>]] [--where <master>#<id>]` ends with `evidence: <sha>; branch: <name>; <target> <url>; ...`; exits 0–7 as M2-W1 |

## Rollback

`git revert` of the M1 or M2 commit restores every framework file; M2 reverts alone. Removing `pr_targets` from a repo's `VAULT.md` on its base branch stops all pushes. Opened pull requests are declined on the forge by hand; the `dev-`, `stg-` and `-master` branches are deleted with `git push origin --delete <branch>`. The hand-made `plan-page.html` returns with `git revert` of its deletion in the digitally-core vault.

## Test plan

bats in the repo's container (`./tests/run.sh`). Each test title starts `MCD-T<n>:`. Renderer tests compare bytes against expected fixtures.

| goal case | tests that decide it |
|-----------|----------------------|
| G-1 | MCD-T1 to MCD-T6 in `tests/unit/master-page.bats` |
| G-2 | MCD-T7, MCD-T8 in `tests/unit/master-page.bats` |
| G-3 | MCD-T9, MCD-T10 in `tests/unit/v-work.bats`; MCD-T11 in `tests/unit/v-pm.bats` |
| G-4 | MCD-T12, MCD-T13 in `tests/unit/deliver.bats`; MCD-T16 in the same file |
| G-5 | MCD-T17, MCD-T33 in `tests/unit/deliver.bats` |
| G-6 | MCD-T14, MCD-T15, MCD-T32 in `tests/unit/deliver.bats` |
| G-7 | MCD-T22 in `tests/unit/v-work.bats` |
| G-8 | MCD-T29 in `tests/unit/session-branch.bats` |
| G-9 | MCD-T25 in `tests/unit/deliver.bats` |
| G-10 | `bin/deliver.sh /home/kdabrow/workspace/digitally/device-tests --plan` exits 0 and prints a line starting `main ` |
| G-11 | `bin/gate.sh human ~/vault/digitally-core/plans/device-sync-tests/plan.md` prints `human: ok` with no `note`, its `human_plan` starts `https://claude.ai/artifact/`, and `bin/render-master.sh <plan> --stdout \| wc -c` is under 204800 |
| G-12 | `bin/gate.sh goal` on the same plan exits 0 with no `note`, and `bin/goal-trace.sh` prints `owned N/N` |
| G-13 | `bin/deliver.sh /home/kdabrow/workspace/digitally-core --plan` exits 0 and prints lines starting `develop `, `staging ` and `master ` | Delivery tests run against a local bare origin and stubs of `gh`, `curl` and `qg`; no test reaches a real forge. Contract tests grep the step files.

## Test design dossier

The cases and the Test backlog, one row per test with its target path: `2026-11-15-1253-master-close-delivery.tests.md`.

## Refs

- `vault/reports/2026-11-07-1401-plan-state-and-delivery-need-manual-prompts.md`: the defect and its closing condition.
- `vault/reports/2026-11-07-1400-plans-pass-gates-without-reaching-the-goal.md`: closed by M4.
- `~/vault/digitally-core/indications/staging-deploy-branch-cut-from-staging.md`: the branch rule `bin/deliver.sh` follows.
- `vault/plans/2026-11-08-1337-plan-goal-fit.md`: the goal checks M4 applies.
