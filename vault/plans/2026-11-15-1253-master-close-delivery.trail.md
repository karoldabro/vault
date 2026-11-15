---
type: trail
project: vault
plan: 2026-11-15-1253-master-close-delivery
tags: [trail, record]
---

# 2026-11-15-1253-master-close-delivery — process record

Record class. Its contract document is `plans/2026-11-15-1253-master-close-delivery.md`.

## Decisions & trade-offs

| decision | alternative rejected | why it lost |
|---|---|---|
| Per-target branch cut from the target with the session merged in | merge locally into main and leave pushing to the operator | the operator directed three pull requests per session, cut per environment |
| Merge the whole session branch into `dev-`/`stg-` branches, with a drift line | cherry-pick only the session's own commits | the operator's direction names a merge; cherry-picking is offered as the alternative in `## Open & deferred` row 1 |
| `pr_targets` read from `origin/<pr_base>:VAULT.md` and pinned at approval | read from the session's working tree | a worktree cut before the key landed delivers silently nothing; a repo commit could change targets after approval |
| Token path in `~/vault/_global/config.md`, under `~/.keys/`, mode 600 | `pr_token_file` in `VAULT.md` | a tracked repo file could point the token read at any operator-readable file |
| `{branch}` pattern pushes the session branch as it is | cut and merge for every pattern | the session branch is already checked out; a forced cut would drop its commits |
| Separate `bin/render-master.sh` sharing `HUMAN_AWK_LIB` | extend `templates/human-plan-sections.tsv` | waves, briefs and results need logic the section list cannot express |
| Five sessions, digitally-core onboarded in its own session M5 | one Digitally session | M5 runs in another repo; its three targets are the operator's main case |

## Findings & dispositions

### Round 1

Reviewers: harness architect, consumer, security and skeptic, goal fit. Persona pack: none resolved for this repo; fallback seating.

| finding | severity | grounding | disposition |
|---|---|---|---|
| sessions never cut a branch (`04-execute.md:16-17`) | BLOCKER | confirmed | applied: M2-W3, `pr_base`, T29, G-8 |
| `main={branch}` with a session on `main` pushes onto shared `main` | BLOCKER | confirmed | applied: protected-name refusal, explicit refspec, T25, G-9 |
| `{branch}` pattern collides with the session worktree | BLOCKER | confirmed | applied: push as is, T24 |
| digitally-core three targets never exercised by the goal | BLOCKER | confirmed | applied: M5, C8, G-13 |
| digitally-core has no `VAULT.md` | MAJOR | confirmed | applied: M5-W1 through `vault-init.sh` |
| token path steerable from a tracked `VAULT.md` | MAJOR | confirmed | applied: global config, `~/.keys/` realpath, mode check, fixed API host |
| develop lacks 110 master commits; merges carry them | MAJOR | confirmed | applied as an operator decision row plus drift line; not resolved by the plan |
| worktree path shared across sessions | MAJOR | confirmed | applied: keyed by branch, HEAD check, `git worktree remove`, T28 |
| gate order given two homes | MAJOR | confirmed | applied: M1-W4 edits `human-plan.md` |
| goal proxies pass without a real publish or pull request | MAJOR | confirmed | applied: G-11 requires an artifact URL; G-14 owned by operator |
| worktree sessions read a `VAULT.md` without the key | MAJOR | confirmed | applied: read from `origin/<pr_base>` |
| conflict tests cannot run in a fresh worktree | MAJOR | confirmed | applied: `pr_setup_command`, draft fallback |
| device-sync-tests limit cannot hold the full tier | MAJOR | confirmed | applied as operator row; C6 cites plan.md:75-79 |
| C7 named S7a, approved before targets existed | MAJOR | advisory | applied: first session approved on `1.19.0` |
| republish from a new path may get a new link | MAJOR | advisory | applied: publish by `url`; M3 checks the returned URL |
| gated pre-push and merge hooks | MINOR | confirmed | applied: `qg run push`, exits 5 and 6, T26 |
| token in xtrace or curl verbose | MINOR | advisory | applied: xtrace off, fixed error text, `bash -x` in T20 |
| 4 unpushed local-main commits ride along | MINOR | confirmed | applied: M3-W2 catch-up pull request |
| pull request title and body unspecified | MINOR | confirmed | applied: Decisions row, T16 |
| `--plan` signature mismatch; `mst-` matches nothing on origin | MINOR | confirmed | applied: optional branch; `{branch}-master` from observed names |
| `vault_key` location wrong in the reuse map | MINOR | confirmed | applied |
| `human_plan` rule had no master template home | MINOR | confirmed | applied: M1-W8 |
| section letters out of execution order | NIT | confirmed | applied: delivery ends §5.1, republish is §5.1b |
| report 1400 closing condition differs from C6 | MINOR | confirmed | applied: C6 checks the reconcile approval block |

### Round 2

Reviewer: one combined verifier of the round-1 fixes.

| finding | severity | grounding | disposition |
|---|---|---|---|
| dependent sessions cut from `origin/<pr_base>` lack their predecessors' unmerged work | BLOCKER | confirmed | applied: merge each `done` dependency's session branch; `deliver.sh` pushes the session branch |
| `vault-init.sh` refuses in digitally-core; keys unreadable on origin until merged | BLOCKER | confirmed | applied: M5-W1 by hand; operator merge row for `vault-pr-config` |
| `deliver.sh` cannot find the session plan | MAJOR | confirmed | applied: `--session` |
| operator-made worktrees would be switched to a fresh branch | MAJOR | confirmed | applied: keep a feature branch containing base; refuse a dirty worktree |
| `/v-pm` approval has no session plan; `/v-team` propose step missing | MINOR | confirmed | applied: M2-W7 |
| stale `pr_token_file` and section names in the spec | MINOR | confirmed | applied |

Round cap reached; no confirmed finding left open.

## Metrics

| round | confirmed BLOCKER/MAJOR | advisory | applied |
|---|---|---|---|
| 1 | 13 | 2 | 24 of 24 |
| 2 | 4 | 0 | 6 of 6 |

## Advisory test hints

Folded into the Test backlog as T24–T29.

## Rejected / deferred

- Online research for the delivery pattern relied on known prior art not fetched this session: per-target backport branches (https://github.com/sorenlouv/backport) and the Bitbucket Cloud pull request API (https://developer.atlassian.com/cloud/bitbucket/rest/api-group-pullrequests/).

## M1 design review, 2026-11-15

Pickup: M1 claimed with `pm-plan.sh set`; `gate.sh goal baseline` noted that the goal script is not written yet. Panel seating: no persona pack resolves for this repo, so the planning group sat: `planning/harness-engineer`, `consumer`, `planning/codebase-fit`, and `planning/goal-fit` for `goal_fit: required`. The plan-time probe panel returned no rows; tier `full`, no auditor started.

Three session decisions were added before the review. A `/v-pm` master is detected by the `feature-plan` tag. A Sessions test alone would refuse every `/v-team` master in an unprofiled repo, because `templates/plan.md:9` writes an empty `human_plan:` key. The master page gets its own skeleton, `templates/master-page.html`. Test titles start `MCD-T<n>`, because T9, T11 and T29 already title other tests.

Round 1. 34 findings; every confirmed BLOCKER and MAJOR applied.

| finding | severity | disposition |
|---|---|---|
| goal-1: G-10 to G-13 have no command and pass by exit code before M3 and M4 | MAJOR | applied: commands and pass rules in the `## Test plan` table |
| goal-2, fit-3, harness-1: `tests/run.sh` reads only its first argument, so MCD-T11 never runs | MAJOR | applied: one run per file in W11, W12, W13 |
| consumer-1: retry after refusal resends identical content, which the Artifact tool forbids | MAJOR | applied: read the URL first, publish the render unchanged, never merge by hand |
| consumer-2, harness-4, fit-1: publish routine in three files with three failure paths; no fallback in `/v-pm` | MAJOR | applied: one `## Publish` in `human-plan.md`, `file:` fallback |
| fit-2: publishing from `/v-pm` contradicts ADR-033 decision 1 | MAJOR | applied: M1-W17 amends it |
| harness-2: two parallel closes conflict on the committed page and block every later pull | MAJOR | applied: `.gitattributes` `*.human.html merge=union`, re-render after every pull, race test |
| harness-3: gate and close choose the renderer by two rules | MAJOR | applied: `master_page_kind`, `render-master.sh --kind` |
| harness-5: refusal returns up to 340 KB of live page into the close | MAJOR | partly applied: briefs only for rows not done, 200 KB budget; the read payload stays unmeasured |
| consumer-5: `unpublished master page` marker had no reader | MINOR | applied by removal: the next close republishes the whole page |
| consumer-3, goal-4, goal-5, harness-8: TAP in the judged log; Docker down reads as fail; skip reads as ok | MINOR | applied: TAP to a file, exit 2 without `1..N`, `# skip` fails; G-12 renamed |
| consumer-4, harness-7: claim and `/v-do` close leave the page stale | MINOR | applied as scope: the next close republishes |
| harness-6: brief frontmatter and `##` headings render as paragraphs | MINOR | applied: dropped and mapped; fixture in handoff shape |
| harness-9, goal-3: wrong case id in failure paths; operator merge not listed | MINOR | applied |
| harness-10: goal line would show `last run` and go stale | MINOR | applied: id and text only |
| harness-11: a `file:` master is never re-rendered | MINOR | applied: every outcome pushes the page |
| fit-4: session-gates.md has no `human` row | MINOR | applied: add one row |
| fit-5: no host golden page | MINOR | applied: `expected.html` |
| fit-6, fit-7, fit-8, fit-10: reuse assemble, title, `arch_fm_has`, `master_is_table`, table readers, `pm/valid` fixture | MINOR | applied |
| fit-9, harness-12: one placeholder for two numbers in the TAP pattern | MINOR | applied |
| goal-6, goal-7 | NIT | goal-6 applied; goal-7 deferred: `bin/goal-trace.sh` runs inside `gate.sh goal`, which every close already runs |

Research: the publish rules come from the Artifact tool contract in this harness; no web source covers it.

Round 2, the last round allowed. One verifier checked the round-1 fixes against the code. 12 findings; every confirmed one applied.

| finding | severity | disposition |
|---|---|---|
| verify-1: adjacent Sessions rows still conflict in `plan.md`; the union line only removes the page's own conflict | MAJOR | applied: reason narrowed, adjacent-row case added, existing defect raised as an operator row |
| verify-2: the capped retry could resend refused content unchanged | MAJOR | applied: publish again only when the render differs; never `force` |
| verify-3: 10 untagged masters hold a URL and reach a routine with no renderer | MAJOR | applied: kind `none` stops the routine |
| verify-4: social-platform-replacement publishes its own page to its URL | MAJOR | applied: a URL with no `plan.human.html` reads `none`; migration is an operator row |
| verify-5: T9 demanded the text T10 forbids | MAJOR | applied: T9 reworded |
| verify-6: empty-key success, `file:` retry, failed pull and quickstart had no branch | MINOR | applied |
| verify-7: union-merged bytes do reach origin | MINOR | applied: stated as stale until the next close |
| verify-8: `gate.sh` never sources `lib/master-render.sh` | MINOR | applied: `master_page_kind` in `lib/master-check.sh` |
| verify-9: two homes pushed the page at `/v-pm` capture | MINOR | applied: the routine pushes; §5.2a runs after §5.3 |
| verify-10: order of the missing-file rule and the exit-2 rule | MINOR | applied |
| verify-11: budgets at their cap; master count unreproducible | NIT | applied: count cites its command |
| verify-12: the 200 KB budget is unmeasured | MINOR | applied: G-11 asserts the size |

The union experiment: git 2.43.0 honours a committed `*.human.html merge=union` during `pull --rebase --autostash`. Round cap reached; no confirmed finding left open.

## M1 code review, 2026-11-15

Reviewers: `correctness`, and `quality` with the harness lens. 17 findings; every confirmed one applied.

| finding | severity | disposition |
|---|---|---|
| corr-1: a `/v-pm` master without a `human_plan` key would get a new artifact at its next close, breaking M3's fixed link | MAJOR | applied: `## Publish` step 1 stops on it; M3-W3 records the link first |
| qual-1: `tload` was a third Markdown table reader | MAJOR | applied: tables come from `table_header` and `table_rows` as files; the goal row from `goal_field` |
| corr-2: no tests or fixtures yet | MAJOR | open for the testing loop |
| corr-3: a CRLF master classified `master` but failed to render | MINOR | applied: `pm-plan.sh order` reads the CR-free copy beside a briefs link |
| qual-2, qual-3: title, assembly and section splitter copied from `lib/human-render.sh` | MINOR | applied: `human_title_h1`, `human_assemble`, `HUMAN_AWK_SECTIONS`; 20 human pages render the same bytes before and after |
| qual-4: byte compare, frontmatter write and `.gitattributes` edit left to the model | MINOR | applied: `gate.sh human` decides current; `render-master.sh --record` writes both |
| qual-5: an empty Sessions table read `master` and failed to render | MINOR | applied: the kind needs one row; a renderer exit 2 stops the routine |
| qual-6: call sites restated the routine | MINOR | applied: one line each |
| corr-4: a failed publish to a kept URL waits for the next plan change | MINOR | applied as a stated limit in step 7 |
| corr-5: a deleted page of a URL-linked master passes silently | MINOR | applied as a stated limit in `master-page.md` |
| corr-6: quoted tags read `none` | MINOR | applied: quotes stripped; inline list stated |
| corr-7: every `# ` line of a brief was dropped | NIT | applied: only the first |
| qual-7, corr-9 | NIT | applied: duplicate check removed where it sat twice in the CLI, comments, §5.3a |
| corr-8, qual-8: size margin is 1931 bytes on device-sync-tests | NIT | deferred: the page shrinks as rows close; G-11 checks the budget |

## M1 testing, 2026-11-15

Coverage and mutation are unmeasured: no check plugin measures them here. Two writers wrote MCD-T1 to MCD-T11; each test passed three runs in a row and failed under a hand-made break of the code or step text it guards. One reviewer with the `test-behaviorist` and `assertion-auditor` lenses seeded 38 mutants by hand.

| round | finding | disposition |
|---|---|---|
| 1 | 18 mutants survived: id attribute guard, the non-master refusal, brief fence and title rules, pill classes, a row with no brief, status normalisation, the Task fallback, the page-longer fallback of the first-difference line, the `--record` anchor, two `## Publish` sentences, URL text in §5.1b | applied: each now fails a test; MCD-T2b, MCD-T2c, MCD-T2d, MCD-T6d and MCD-T6e added |
| 1 | owner trim and the duplicate-id skip | equivalent: `table_rows` trims every cell; `pm-plan.sh order` refuses a duplicate id first |
| 1 | MCD-T2 and MCD-T6 tested several behaviours each | applied: split |
| 1 | the adjacent-row race accepted any failure | applied: exit 1, a stopped rebase, `plan.md` unmerged, the page merged |
| 1 | the existing v-team human-page test grepped text that moved into `## Publish` | applied: it now checks the links and the routine |

## M2 research

- Bitbucket Cloud's pull request list omits draft pull requests unless the query names `draft` (https://jira.atlassian.com/browse/BCLOUD-23659); `forge_pr_find` queries both states.
- Bitbucket Cloud accepts a workspace or repository access token as `Authorization: Bearer` (https://developer.atlassian.com/cloud/bitbucket/oauth-2/). A `draft` field on create is documented only for the UI (https://support.atlassian.com/bitbucket-cloud/docs/draft-pull-requests/); the stubbed tests cannot confirm the forge accepts it, so G-14 is the first real check.

## M2 findings & dispositions

Round 1: Reviewers: harness architect, consumer, security architect, skeptic, goal fit. Persona pack: none resolved for this repo; fallback seating.
Round 2: Reviewer: one combined verifier of the round-1 fixes. All twelve findings applied.
Round cap reached; no confirmed finding left open.

| round | finding | severity | grounding | disposition |
|---|---|---|---|---|
| 1 | newline-joined `deliver:` lines keep only the first line in `evidence`, every gate passes | BLOCKER | confirmed | applied: one `evidence:` line, `table_set` refuses a newline, T31 |
| 1 | no cap on fix-and-rerun after a resolved conflict fails its tests | BLOCKER | confirmed | applied: 3 tries, then `--draft` and `failing resolution`, T22 |
| 1 | `pr_base` needed before `origin/<pr_base>:VAULT.md` can be read | MAJOR | confirmed | applied: base from origin HEAD in `lib/pr-config.sh`, T34 |
| 1 | `pr_base` and `pr_protected` not pinned at approval | MAJOR | confirmed | applied: `--plan --record` pins three keys |
| 1 | branch names and subjects can rewrite the Bitbucket query or body | MAJOR | confirmed | applied: `jq --arg`, `--data-urlencode`, T35 |
| 1 | writer `deliver: branch` and reader `branch:` disagree | MAJOR | confirmed | applied: one `branch:` token, `evidence_field` |
| 1 | exits 1, 2, 5, 6 have no close action | MAJOR | confirmed | applied: one action per exit 1–7 |
| 1 | forge interface lacks description, draft, state, token preflight | MAJOR | confirmed | applied: four functions, `--draft` |
| 1 | session-branch logic in step prose, G-8 decided by a grep | MAJOR | confirmed | applied: `bin/session-branch.sh`, T29 as a unit test |
| 1 | two parsers of `pr_targets` | MAJOR | confirmed | applied: `pr_targets_parse`, T37 |
| 1 | foreground deliver dies at 10 minutes on a gated repo | MAJOR | confirmed | applied: background call |
| 1 | a conflict resolution cannot be committed under the staging hook | MAJOR | confirmed | applied: `--continue` concludes the merge |
| 1 | rerun hits a leftover local branch, a stale branch, an unfinished merge | MAJOR | confirmed | applied: `worktree add -B` from origin on derived names, T32 |
| 1 | hook refusal and conflict share exit 1 | MAJOR | confirmed | applied: `ls-files -u` classifies, `merge --abort`, T33 |
| 1 | dependency merge ignores repo and missing branches | MAJOR | confirmed | applied: same-repo only, exit 1 naming the row |
| 1 | "contains base" drops resumed operator branches | MAJOR | confirmed | applied: keep a branch sharing history |
| 1 | `mcd_ok` passes on one ok among same-titled tests | MAJOR | confirmed | applied: fail on `not ok`, one test per id, T36 |
| 1 | curlrc, realpath prefix, empty HOME | MINOR | confirmed / advisory | applied |
| 1 | `-B`, `--force`, `reset --hard` unruled | MINOR | advisory | applied: `-B` only at worktree creation on a derived name; the trade-off against the skeptic's realign is resolved that way |
| 1 | name collision across masters | MINOR | advisory | applied: title prefix check |
| 1 | `gh` may pick an `upstream` remote | MINOR | advisory | applied: `--repo` |
| 1 | `--where` says `no` for a squash merge or unreadable forge | MINOR | confirmed | applied: `yes` on merged state, `unknown` |
| 1 | drift formula undefined | MINOR | confirmed | applied: merge-base formula |
| 1 | renderer edit for `deployed:` breaks purity | MINOR | confirmed | applied: dropped from M2-W14 |
| 1 | model types the Impact line and frontmatter copy | MINOR | advisory | applied: `--plan --record` |
| 1 | unreachable origin reads as `fail` | MINOR | advisory | applied: exit 7, goal exit 2 |
| 1 | runtime evidence a proxy | MINOR | confirmed | applied: measured 55 s |
| 1 | test file per id, slug, sanitising, absolute path in description | NIT | confirmed / advisory | applied |
| 1 | digitally-core holds no vault-guard hooks | MAJOR | confirmed | applied: verified-state line corrected |
| 2 | `pm-plan.sh set` turns a `table_set` refusal into exit 1 "has no row" | MAJOR | confirmed | applied: `cmd_set` refuses the newline, T31 in `pm-plan.bats` |
| 2 | clones without `refs/remotes/origin/HEAD` read as origin unreadable | MAJOR | confirmed | applied: `ls-remote --symref` fallback |
| 2 | no outcome for a repo without `pr_targets` | MAJOR | confirmed | applied: exit 0, `evidence: <sha>` |
| 2 | no outcome for a session plan with no pinned keys | MAJOR | confirmed | applied: exit 1 `config (unpinned)` |
| 2 | `--continue` commit refused by `pre-commit` would abort the resolution | MAJOR | confirmed | applied: exit 6 keeping the index |
| 2 | `--continue` scope over the remaining targets undefined | MAJOR | confirmed | applied: runs the rest, lists every URL |
| 2 | `--where <session plan>` has no source at pickup | MAJOR | confirmed | applied: `--where <master>#<id>` |
| 2 | `pr-config.sh` exit 2 collides with the token exit | MINOR | confirmed | applied: no exit 2 in the library |
| 2 | standalone session has no id or evidence row | MINOR | advisory | applied: frontmatter `slug`, completion report |
| 2 | worktree path shared by same-named repos | MINOR | advisory | applied: common git dir check |
| 2 | merge refused before it starts has no class | MINOR | confirmed | applied: exit 6 naming the files |
| 2 | §4.1 has no action per session-branch exit | MINOR | advisory | applied: one action per exit |


## M2 test design

The generators did not run for M2: the dossier was written at planning and both rounds' proposed tests were folded into it as cases and T31–T38.

## M2 code review

Round 1: Reviewers: correctness, security, architect and quality.
Round 2: Reviewer: one combined verifier of the round-1 fixes; all 18 hold.

| round | finding | severity | grounding | disposition |
|---|---|---|---|---|
| 1 | §4.1 exit 3 asks for a pathspec commit git refuses during a merge; the rerun then stops on a dirty tree | MAJOR | confirmed | applied: `session-branch.sh` concludes a resolved merge itself; §4.1 says stage and rerun |
| 1 | a dependency's repo matched by path string, so a symlink or linked worktree skipped every merge | MAJOR | confirmed | applied: compare `--git-common-dir` |
| 1 | a `branch:` value starting with `-` reached `git fetch` as `--upload-pack` | MAJOR | confirmed | applied: `pr_refname_ok` and full `refs/heads/` refs |
| 1 | `{branch}` pattern pushed before the collision check | MAJOR | confirmed | applied: every collision checked before the first push |
| 1 | approval Impact named the checked-out base branch | MAJOR | confirmed | applied: a protected branch prints `the session branch` |
| 1 | unauthenticated `gh` passed the token check and pushed first | MINOR | confirmed | applied: `gh auth status` |
| 1 | `&` in a branch name expanded under bash 5.2 `patsub_replacement` | MINOR | confirmed | applied: quoted replacement |
| 1 | `--where` read `no` or `unknown` where the forge said merged | MINOR | confirmed | applied: forge asked whenever git says not landed |
| 1 | relative `XDG_STATE_HOME` or `HOME` put the worktree inside the repo | MINOR | confirmed | applied: relative XDG ignored, relative HOME refused |
| 1 | FIFO, control characters and a symlinked `~/.keys` passed the token check | MINOR | confirmed | applied: regular file, token alphabet, no symlinked root |
| 1 | `pr_setup_command` unpinned | NIT | advisory | applied: pinned with the other keys |
| 1 | BBQL backslash, unvalidated Bitbucket path, curl globbing | NIT | advisory | applied |
| 1 | merge classification written twice | MINOR | confirmed | applied: `pr_merge` in `lib/pr-config.sh` |
| 1 | row readers in the key reader | MINOR | advisory | applied: `master_row`, `evidence_field` in `lib/master-check.sh` |
| 1 | push rule forbade the vault push | MINOR | advisory | applied: scoped to the code repo |
| 1 | two homes for the pin step in `/v-team` | MINOR | confirmed | applied: Step 4 links §(g) |
| 1 | unrelated branch leaked git's exit 128 | NIT | advisory | applied: merge-base checked once, exit 1 |
| 1 | `ls-remote` unreachable read as absent | NIT | advisory | applied: exit 7 |
| 1 | `brief_of` and `realp` repeated from `pm-plan.sh` | MINOR | confirmed | rejected: one-line helpers; a shared library for them adds more than it removes |
| 2 | a resolved merge on a protected branch or detached HEAD was concluded by `session-branch.sh` | MINOR | confirmed | applied: concludes only on an unprotected branch |
| 2 | a relative `repo` cell resolved against the working directory, and an unreadable one skipped the merge | MINOR | confirmed | applied: `master_repo_path` shared with `lib/master-check.sh`; an unreadable repo exits 2 |


## M2 testing

### Round 1

Writers: two, on `deliver.bats` and on every other file. Reviewers: test behaviour with edge cases, and assertions with flakiness. Coverage and mutation unmeasured: no check plugin is declared. Every kept test failed against a seeded break.

| finding | label | disposition |
|---|---|---|
| 17 seeded breaks survived: protected cut name, force push, two-line token, setup command run and pin, draft, missing dependency branch, `doing` dependency, colon in the collision prefix, drift boundary, non-numeric drift, mode 400, exit 7, orphan branch, refusing `qg`, unknown `--continue` target, unreadable `--where` tip, pickup `--where` line | missing-test | round 2 |
| the `mcd_ran` cache untested | missing-test | round 2 |
| `qg` found on the host PATH; gh stub accepts any subcommand; three config cases assert only the exit code; T29 one test for eleven cases | weak-test | round 2 |
| empty `XDG_STATE_HOME` refused in the plan, ignored in the code | — | plan row corrected to the XDG behaviour |
| `set +x` in `fp_curl`; the ancestor check after `--continue` | equivalent: the token never sits in a variable or argument; a merge commit always has the session tip as a parent | recorded |

No flake in 3 runs of each changed file, also under `--network none`.

### Round 2

Writers: the same two groups. Every round-1 missing-test and weak-test item now has a test that fails against its seeded break. No production bug surfaced. The `prod` branch case keeps a name only `pr_protected` guards, because an ordinary name with an emptied list delivers by design. Stop: coverage and mutation are unmeasured and every kept test passed the per-test gate.
