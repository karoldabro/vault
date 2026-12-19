---
description: Test a plan before it is built. Plays the plan as its owner will use it, writes owner scenarios, then runs blind finders and method agents, estimates how many serious defects remain, and publishes one review page the owner answers. Project values come from one config file.
argument-hint: init | game <run.toml> | scenarios <run.toml> | round <run.toml> | answers <run.toml>
---

> **Framework root:** `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` whenever that reads as an absolute path (plugin install). Otherwise take it from the repo's `VAULT.md` `framework_path` key, then `~/vault/_global/config.md`, then the default `~/workspace/vault`. Every `$VAULT_FRAMEWORK_PATH/...` path below resolves under it.

> **Writing to the user:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/communication.md` first — it governs every user-facing line produced here.

> **Writing a document:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/document-standard.md` first — it governs every file this command writes.

> **Spawning an agent:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/agent-conduct.md` first — it binds every agent spawned here.

# /v-plan-test — find a plan's defects before the build does

`/v-plan-test` tests a plan for a system its owner will operate. It changes no code. It writes review files into the project vault, publishes one review page per stage, and edits plan files only in `answers` mode.

**When to use.** A plan whose wrong rule would cost a stalled run, a wrong deploy or a second ask of the owner, and which has not been built yet. Run the stages in order on the first test of a plan; later rounds run `round` and `answers` only.

Thin dispatcher: each mode loads one step file.

## Modes

| invocation | step file | what it does |
|---|---|---|
| `/v-plan-test init` | `steps/01-init.md` | Writes the project's `plan-test.toml` and one run folder with its `run.toml` |
| `/v-plan-test game <run.toml>` | `steps/02-game.md` | Walks the owner's flows, failures and operations before scenarios exist; checks each item for false positives and against the owner's record; the owner answers the rest; a critic panel checks the replan |
| `/v-plan-test scenarios <run.toml>` | `steps/03-scenarios.md` | One agent writes the owner persona and 12–16 scenarios from real work |
| `/v-plan-test round <run.toml>` | `steps/04-round.md` | Answer precheck, blind finders and method agents, false-positive check, matching, estimate, validation against the owner's record, review page |
| `/v-plan-test answers <run.toml>` | `steps/05-answers.md` | Records the owner's answers verbatim and applies them to the plan files |

Each step file sits in `$VAULT_FRAMEWORK_PATH/commands/v-plan-test/`. Read it, then execute it.

## Files

| what | path |
|---|---|
| Prompt templates with `{{slots}}` | `$VAULT_FRAMEWORK_PATH/prompts/plan-test/` |
| Project config template | `$VAULT_FRAMEWORK_PATH/templates/plan-test/plan-test.toml` |
| Run config template | `$VAULT_FRAMEWORK_PATH/templates/plan-test/run.toml` |
| Review page template | `$VAULT_FRAMEWORK_PATH/templates/plan-test/page.html` |
| Scripts: render, precheck, count, estimate, page | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh` |
| Method sources and the readiness evidence | `$VAULT_FRAMEWORK_PATH/vault/research/plan-testing-methods.md` |

**Prompts come from the templates only.** `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh render` fills them and writes them to `<run>/raw/prompts/`, which is the record of what was sent. Send each rendered file as the agent's prompt, with the model named on its first line. Never retype a prompt by hand.

## Failure modes

- **Counts from an agent's summary.** An agent's header counts can disagree with its own rows. Take every count from `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh count <file>`.
- **Scratchpad outputs.** A scratchpad vanishes on reboot. Every agent writes into the run folder in the project vault, never into a scratchpad.
- **Same-model blind spots.** Finders on one model share blind spots, so every estimate is a lower bound. Vary the models in `run.toml`.
- **No published validation.** No source validates capture-recapture over AI finders. Read the estimate as an order of magnitude.
