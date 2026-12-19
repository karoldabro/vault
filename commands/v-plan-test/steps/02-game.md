# Step — GAME (`/v-plan-test game <run.toml>`)

> Path note: `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` when that reads as an absolute path (plugin install), otherwise resolved per `vault-guide.md` §1.1.

Shape the plan before scenarios exist. Agents walk the system as the owner will live with it. A false-positive check and a validation against the owner's record remove items before the owner sees them; the owner answers the rest, and a critic panel checks the replan. Run it once per plan, before `scenarios`.

## Order

| # | action | constraint | verification |
|---|---|---|---|
| 1 | Research the engine or service the plan depends on, with live tests where possible, into a features report; add its path to `system.reference_files` | every feature the plan uses is marked tested or untested | the report exists and is listed |
| 2 | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh render <run.toml> --stage game` | exit 0 | `<run>/raw/prompts/` holds `game-flows.md`, `game-failures.md`, `game-operations.md`, `false-positive-game.md`, `validation-game.md` and one `critic-*.md` per critic |
| 3 | Spawn the three pass agents in one message | each writes `<run>/raw/game-<pass>.md` | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh count <run>/raw/game-<pass>.md` gives each row count |
| 4 | Spawn `false-positive-game.md` | it sees none of the pass agents' reasoning | `<run>/verified-game.md`; `count` matches its counts line |
| 5 | Spawn `validation-game.md` | every verdict but `new` quotes the owner with `file:line` | `<run>/validated-game.md` with a counts line per verdict |
| 6 | Publish every item on one review page: write `<run>/page/data.json` with the item fields and statuses `prompts/plan-test/page-writer.md` defines, then `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh page <run.toml>` | items validated `against <owner>` stay off the page; `head.how` says the items come from the walkthrough; the page saves answers in its `answers` collection | the owner says every item is answered |
| 7 | Explain every item the owner marked unclear, in plain words with an example; offer 2–4 options with consequences where a choice is needed | no answer stays "I do not understand" | each unclear item has a follow-up choice |
| 8 | Run `05-answers.md` with the prefix the run file names | every answer recorded verbatim | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh precheck <run.toml>` exits 0 |
| 9 | Run the critic panel: spawn every `critic-*.md` in one message | critics get files and authority sources, never the planner's reasoning | each critic ends with a `VERDICT:` line |
| 10 | Fix every finding weighted "stops the plan" or "must fix"; resend each critic only its own findings and the changes made for them | the blind estimator runs once; its numbers replace the plan's estimate when they differ | every critic ends `VERDICT: AGREE` |

## Failure modes

- A critic finding that contradicts an owner answer loses, and the answer stands. The finding goes to the plan's open questions only when it shows a risk the owner did not see.
- An answer the owner marked unclear cannot be cited by a plan rule until step 7 closes it.
- A wait, alert or check added only to satisfy a critic is a defect unless the owner asked for it.
