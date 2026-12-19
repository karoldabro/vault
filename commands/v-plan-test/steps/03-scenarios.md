# Step — SCENARIOS (`/v-plan-test scenarios <run.toml>`)

> Path note: `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` when that reads as an absolute path (plugin install), otherwise resolved per `vault-guide.md` §1.1.

One agent plays the owner and writes the persona and the scenarios every later round plays. The scenarios come from real work items and the old system's real failures, so the plan must answer every step of a realistic stretch of the owner's time.

## Order

| # | action | constraint | verification |
|---|---|---|---|
| 1 | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh render <run.toml> --stage scenarios` | exit 0 | `<run>/raw/prompts/scenario-writer.md` exists |
| 2 | Spawn the scenario writer with that prompt | the agent reads the tracker and databases read-only | `<run>/scenarios.md` exists |
| 3 | Check the file: every persona rule and injected failure cites a source, and the mix in `scenarios.mix` is covered | a scenario with no real work item is rewritten or cut | `grep -c '^### H-' <run>/scenarios.md` is within `scenarios.count` |
| 4 | Set `scenarios_file` in `run.toml`, and pick the subset for the first round in `scenarios` | every finder plays the same subset; pick scenarios that cover the most distinct parts of the plan | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh render <run.toml>` exits 0 |

The owner does not answer the scenarios. A scenario the owner disputes later is corrected in `scenarios.md` before the next round.
