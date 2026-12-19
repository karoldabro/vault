# Step — ROUND (`/v-plan-test round <run.toml>`)

> Path note: `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` when that reads as an absolute path (plugin install), otherwise resolved per `vault-guide.md` §1.1.

Measure how many serious defects the plan still holds. Blind finders play the same scenarios, so their overlap yields an estimate; method agents look for defect classes the finders miss; every finding is checked against the plan and the owner's whole record before the owner sees it.

## Ready rule

The plan is ready to build when all three hold. The thresholds live in `plan-test.toml` `[readiness]`.

| signal | how it is measured | ready when |
|---|---|---|
| Remaining majors | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh estimate` over the finders' matched clusters (jackknife Mh) | remaining ≤ `remaining_max` and the upper 95% bound ≤ `upper_max` |
| Discovery saturation | the mapper's discovery block | no method found a defect class the finders lacked, in the last two rounds |
| Sampled density | `density.md`, when `density_sections` is set | ≤ 1 major per 50-line page |

## Order

Each row names the rendered prompt in `<run>/raw/prompts/`. Spawn every agent with its rendered prompt as the whole prompt, on the model its first line names (default model when it names none).

| # | action | constraint | verification |
|---|---|---|---|
| 1 | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh precheck <run.toml>` | apply every unreached answer to the plan files before any agent runs; an answer that needs no plan edit gets its row text matched by `no_change_when` | exit 0 |
| 2 | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh render <run.toml>` | exit 1 lists each unresolved slot; fix the config, never the rendered file | exit 0 |
| 3 | Spawn in one message: every `finder-<n>.md`, `model-checker.md`, `stpa.md`, `fmea.md`, `assumptions-author.md`, `red-team.md` (when rendered), `density.md` (when rendered) | finders stay blind to each other and to earlier reviews | each output file exists in `<run>/raw/` |
| 4 | When their inputs exist, spawn `assumptions-tagger.md` and `blue-team.md` | tagger after `assumptions-list.md`; blue team after `method-redteam-raw.md` | `method-assumptions.md` and `method-redteam.md` exist |
| 5 | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh count` on every output file | the script's counts replace the agents' reported counts | counts recorded in `<run>/estimate.md` |
| 6 | Spawn `false-positive-finders.md`, and `false-positive-methods.md` when methods ran | the two runs see no method or finder reasoning | `verified-finders.md`, `verified-methods.md`; `count` matches each counts line |
| 7 | Spawn `matcher.md` | majors only | `matched.md` first table has a `finders` cell per cluster |
| 8 | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh estimate <run>/matched.md --finders <n> --json <run>/raw/estimate.json` | run it again on `matched-final.md` (matched minus clusters validated `against <owner>`) after step 10 | figures copied into `estimate.md` with the command |
| 9 | Spawn `mapper.md` when methods ran | strict join: one fix closes both | `matched-methods.md` with its discovery block |
| 10 | Spawn `validation.md` | every verdict but `new` quotes the owner with `file:line` | `validated.md` counts line per verdict |
| 11 | Write `<run>/estimate.md`: verdict line first, the estimate table, the methods cross-check, the discovery check, the verdict counts | known majors = finder clusters + method-born major clusters | each figure carries the command that produced it |
| 12 | Spawn `page-writer.md`, then `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh page <run.toml>` | `page` exits 1 on a severity outside the scale; fix the item | `<run>/page/index.html` exists |
| 13 | Publish `<run>/page/index.html` as an artifact with an `answers` collection; give the owner the link | one page per round | the link is in the reply |
| 14 | When the owner says the page is answered, run `05-answers.md` | — | — |

## Where rows go

- A red-team row marked `not an attack` that the blue team keeps is a plan defect: the false-positive check judges it, and the mapper places it like any method finding.
- A finding that names two defects closed by two fixes sits in both clusters, and the estimate counts it in both.
- A cluster validated `decided, plan does not follow` is applied without asking the owner; it still shows on the page under the second group, so the owner can correct a misreading.

## Failure modes

- **Out-of-scale severity.** An agent writes a severity outside the scale. The false-positive check maps it, and `page` refuses any that remain.
- **Dropped omissions.** A false-positive check that demands a quote drops defects of omission. The template forbids it; read the drops marked `weak`.
- **Disjoint scenarios.** Finders on disjoint scenario sets share no defects, so no estimate exists. Every finder plays the same subset; for breadth, split scenarios into groups of 2 or more finders each and sum the estimates.
- **Fewer than 4 finders.** The estimators fall too low; `estimate` prints a warning.
- **Unstable pairs.** Chapman pairs swing widely when pairs share 2–5 clusters. Read the jackknife figure.
