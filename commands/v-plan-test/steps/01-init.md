# Step — INIT (`/v-plan-test init`)

> Path note: `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` when that reads as an absolute path (plugin install), otherwise resolved per `vault-guide.md` §1.1.

Write the project's config once, then one run folder per plan test. Ask the owner only for a value that no file holds.

## Order

| # | action | constraint | verification |
|---|---|---|---|
| 1 | Resolve the project vault from the repo's `VAULT.md`, per `$VAULT_FRAMEWORK_PATH/vault-guide.md` §1.1 | stop and say so when no vault resolves | the vault path exists |
| 2 | When `<vault>/plan-test.toml` is missing, copy `$VAULT_FRAMEWORK_PATH/templates/plan-test/plan-test.toml` there and fill it | fill `owner.record` from the vault's direction files, answer files, `decisions/` and the auto-memory folder, highest authority first; fill `system` from the plan's own summary; keep the template's defaults for `severity`, `readiness`, `page` and `methods` unless the project already uses other values | no `<...>` placeholder is left: `grep -n '<' <vault>/plan-test.toml` prints only comments |
| 3 | Create `<vault>/reports/<date>-<topic>/` and copy `$VAULT_FRAMEWORK_PATH/templates/plan-test/run.toml` into it | `plan_files` names every plan file; `end_state` names the plan's last step; at least 4 `[[finders]]` on at least 2 models | the file parses: `python3 -c "import tomllib,sys;tomllib.load(open(sys.argv[1],'rb'))" <run.toml>` |
| 4 | Turn on the red team only when untrusted public input reaches an agent the plan builds | set `methods.red_team.public_inputs` in `plan-test.toml` | the line exists with `true` or `false` |
| 5 | Run `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh render <run.toml> --out <scratch dir>` | `scenarios_file` may not exist yet; every other unresolved line is a config gap to fill | only `scenarios_file` lines remain, or none |

Report the two config paths and any value that came from a default rather than the vault.
