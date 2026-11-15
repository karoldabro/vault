---
type: plan
project: vault
slug: 2026-11-15-1253-master-close-delivery-tests
tags: [plan, test-design]
---

# 2026-11-15-1253-master-close-delivery — test design dossier

Each row is one case; `## Test backlog` below names the test that covers it.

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
| conflict | `staging` edits the same line; files resolved and staged, then `--continue staging`; `--continue` with an unmerged file left | exit 3 naming file and worktree; `develop` already opened; the merge concluded by `deliver.sh`, the third pull request opened, the last line lists all three URLs; exit 3 again; a refusing `pre-commit` under `--continue` exits 6 with `MERGE_HEAD` and the resolved index kept |
| config | no key; pattern without `{branch}`; target absent on origin; working-tree `VAULT.md` lacks the keys that `origin/HEAD` holds; origin `pr_base` differs from origin HEAD; session-branch commit changes `pr_base` and empties `pr_protected`; frontmatter copy differs only in spacing; session plan with no pinned keys; clone without `refs/remotes/origin/HEAD`; origin unreachable | `evidence: <sha>`, exit 0, no push; refuse; exit 1; origin's keys used; exit 1; exit 1 with zero pushes; accepted; exit 1 `config (unpinned)`; base read through `ls-remote`; exit 7 |
| token | file outside `~/.keys/`; sibling `~/.keys2/`; symlink in `~/.keys/` pointing outside; `HOME=""`; `HOME=/`; mode 644; host not `bitbucket.org`; token holding `"`; good file under `bash -x` and a `~/.curlrc` with `trace-ascii` | exit 2, no read, no request; value absent from all output and from the trace file |
| hooks | vault-guard `pre-push` with `qg`; without `qg`; `pre-merge-commit` refusing | `qg run push` per branch; exit 5; exit 6, `MERGE_HEAD` gone, no unmerged entries; an untracked file blocking the merge exits 6 naming it |
| drift | target behind the session base by 30 commits, `pr_drift_warn: 20` | drift line printed and in the description |
| where | session merged into `develop` only; squash-merged into `staging` with its pull request `merged`; forge unreadable for `master`; framework repo with no `pr_targets` | `deployed: develop yes`, `staging yes`, `master unknown`; `deployed: main yes` |
| session branch | session on `main`; on a feature branch sharing history with base after base moved ahead; detached HEAD; dirty worktree; one same-repo `done` dependency with `branch:` in evidence; a dependency in another repo; a `done` dependency with no `branch:` entry; dependency branch conflicting | cut from `origin/<pr_base>`; kept with its commits; cut; refused; dependency branch merged; ignored; exit 1 naming the row; exit 3 |
| rerun | after exit 4 with a local branch left and absent on origin; after exit 3 without `--continue`; stale local branch behind origin | branch realigned from origin and delivered; exit 3 with the same file list; origin's branch used; never git's 128 or 255 |
| collision | open pull request from the resolved name into the target, titled for another session | exit 1 naming the collision, no merge |
| hostile names | session branch `x"&state=MERGED`; commit subject holding `", "destination": {"branch": {"name": "master"}}` | query URL-encoded; body parses with `jq`; destination equals the target; title equals the subject byte for byte |
| evidence | `pm-plan.sh set` through the CLI with a newline in the value; `deliver.sh` last line through `set`, `render-master.sh` and `evidence_field` | exit 2, plan bytes unchanged; one cell holds every URL; `branch:` read back |
| one parser | each malformed `pr_targets` through `gate.sh config` and `deliver.sh --plan` | the same refuse-or-pass answer |
| goal reader | TAP with `ok 1 MCD-T25: a` and `not ok 2 MCD-T25: b` | `mcd_ok` returns 1 |

## Test backlog

| id | source | kind | target (exact path) | intent | priority | disposition |
|----|--------|------|---------------------|--------|----------|-------------|
| T1 | render | unit | `bin/render-master.sh` | page beside the plan; `--stdout` writes nothing | must | implement |
| T2 | render | unit | `lib/master-render.sh` | waves, cards, results, briefs | must | implement |
| T3 | determinism | unit | `lib/master-render.sh` | same bytes across runs, `TZ`, working directory, and equal to `expected.html` | must | implement |
| T4 | escaping | unit | `lib/master-render.sh` | `<script>` escaped, `click` dropped, no brief frontmatter key or literal `## ` on the page | must | implement |
| T5 | render | unit | `lib/master-render.sh` | goal line for an opted-in master | should | implement |
| T6 | render | unit | `lib/master-check.sh` | open operator items shown; `--kind` prints each kind of the dossier; the race rows of the dossier | must | implement |
| T7 | gate human | unit | `lib/human-check.sh` | note without key; empty key refused; a `/v-team` master without `arch_spec` stays silent | must | implement |
| T8 | gate human | unit | `lib/human-check.sh` | stale master page refused with its line | must | implement |
| T9 | republish | contract | `commands/v-work/steps/05-commit-capture.md` | §5.1b follows §5.1a's push and links `## Publish` in one line; a refusal never stops the close; it holds no renderer, skip or URL text | must | implement |
| T10 | republish | contract | `commands/_shared/human-plan.md` | `## Publish` stops on kind `none`, reads before it publishes, never merges by hand, never passes `force`, publishes again only when the render differs, writes `.gitattributes`, falls back to `file:`; §(g), §5.1b and §5.3a link it and restate none of it | must | implement |
| T11 | v-pm capture | contract | `commands/v-pm/steps/05-capture.md` | page published, `human_plan` written | must | implement |
| T12 | targets | unit | `bin/deliver.sh` | one branch per target, feature merged, pushed | must | implement |
| T13 | targets | unit | `bin/deliver.sh` | first parent of the merge is the target tip | must | implement |
| T14 | reuse | unit | `bin/deliver.sh` | existing name reused; foreign worktree refused | must | implement |
| T15 | reuse | unit | `lib/forge-pr.sh` | open pull request found; no second `POST` | must | implement |
| T16 | forge | unit | `lib/forge-pr.sh` | GitHub and Bitbucket calls with title and description; GitLab not supported | must | implement |
| T17 | conflict | unit | `bin/deliver.sh` | the conflict rows of the dossier | must | implement |
| T18 | config | unit | `bin/deliver.sh` | config rows of the dossier; `--plan` touches nothing | must | implement |
| T19 | push refused | unit | `bin/deliver.sh` | exit 4 | must | implement |
| T20 | token | unit | `lib/forge-pr.sh` | token rows of the dossier | must | implement |
| T21 | config gate | unit | `bin/gate.sh` | malformed `pr_targets` refused; absent passes | must | implement |
| T22 | close delivery | contract | `commands/v-work/steps/05-commit-capture.md` | delivery ends §5.1 as a background call; §5.1a passes the `evidence:` line, also the bare `evidence: <sha>` of a repo without `pr_targets`; one action per exit 1–7; at most 3 fix-and-rerun tries, then `--draft` | must | implement |
| T23 | approval | contract | `commands/v-team.md` | Impact line names targets; approval copies them | must | implement |
| T24 | `{branch}` | unit | `bin/deliver.sh` | pushed unchanged; caller HEAD unchanged | must | implement |
| T25 | protected | unit | `bin/deliver.sh` | every protected and no-fixed-names case of the dossier; zero pushes | must | implement |
| T26 | hooks | unit | `bin/deliver.sh` | the hooks rows of the dossier | must | implement |
| T27 | drift | unit | `bin/deliver.sh` | drift line and description | should | implement |
| T28 | worktree | unit | `bin/deliver.sh` | empty `HOME` refused; removal by `git worktree remove` | must | implement |
| T30 | where | unit | `bin/deliver.sh` | `--where` rows of the dossier; no push recorded on the bare origin | must | implement |
| T29 | session branch | unit | `bin/session-branch.sh` | the session-branch rows of the dossier on a bare origin | must | implement |
| T31 | evidence | unit | `bin/pm-plan.sh` | the evidence rows of the dossier | must | implement |
| T32 | rerun | unit | `bin/deliver.sh` | the rerun rows of the dossier | must | implement |
| T33 | conflict | unit | `bin/deliver.sh` | hook refusal and conflict told apart; `--continue` concludes the merge | must | implement |
| T34 | config | unit | `lib/pr-config.sh` | base from origin HEAD; pinned keys; exit 7 | must | implement |
| T35 | forge | unit | `lib/forge-pr.sh` | the hostile-names and collision rows of the dossier; `gh` gets `--repo` | must | implement |
| T36 | goal reader | unit | `checks/master-close-delivery-tests.sh` | the goal-reader row of the dossier | must | implement |
| T37 | config | unit | `lib/pr-config.sh` | the one-parser row of the dossier | must | implement |
| T38 | session branch | contract | `commands/v-work/steps/04-execute.md` | §4.1 runs `bin/session-branch.sh` with one action per exit 0, 1, 2, 3, 7; §0.3 links §4.1 | must | implement |
