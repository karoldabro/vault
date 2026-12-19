# Step — GAME (`/v-plan-test game <run.toml>`)

> Path note: `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` when that reads as an absolute path (plugin install), otherwise resolved per `vault-guide.md` §1.1.

Shape the plan before scenarios exist. Agents walk the system as the owner will live with it, the owner answers every item, and a critic panel checks the replan. Run it once per plan, before `scenarios`.

## Order

| # | action | constraint | verification |
|---|---|---|---|
| 1 | Research the engine or service the plan depends on, with live tests where possible, into a features report; add its path to `system.reference_files` | every feature the plan uses is marked tested or untested | the report exists and is listed |
| 2 | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh render <run.toml> --stage game` | exit 0 | `<run>/raw/prompts/` holds `game-flows.md`, `game-failures.md`, `game-operations.md` and one `critic-*.md` per critic |
| 3 | Spawn the three pass agents in one message | each writes `<run>/game-<pass>.md` | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh count <run>/game-<pass>.md` gives each row count |
| 4 | Publish every item on one review page per `$VAULT_FRAMEWORK_PATH/templates/plan-test/page.html`: write `<run>/page/data.json` with status `confirmed`, then `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh page <run.toml>` | `head.how` says the items come from the walkthrough; the page saves answers in its `answers` collection | the owner says every item is answered |
| 5 | Explain every item the owner marked unclear, in plain words with an example; offer 2–4 options with consequences where a choice is needed | no answer stays "I do not understand" | each unclear item has a follow-up choice |
| 6 | Run `05-answers.md` with the prefix the run file names | every answer recorded verbatim | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh precheck <run.toml>` exits 0 |
| 7 | Run the critic panel: spawn every `critic-*.md` in one message | critics get files and authority sources, never the planner's reasoning | each critic ends with a `VERDICT:` line |
| 8 | Fix every finding weighted "stops the plan" or "must fix"; resend each critic only its own findings and the changes made for them | the blind estimator runs once; its numbers replace the plan's estimate when they differ | every critic ends `VERDICT: AGREE` |

## Failure modes

- A critic finding that contradicts an owner answer loses, and the answer stands. The finding goes to the plan's open questions only when it shows a risk the owner did not see.
- An answer the owner marked unclear cannot be cited by a plan rule until step 5 closes it.
- A wait, alert or check added only to satisfy a critic is a defect unless the owner asked for it.
