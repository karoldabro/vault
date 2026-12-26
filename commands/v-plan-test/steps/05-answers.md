# Step — ANSWERS (`/v-plan-test answers <run.toml>`)

> Path note: `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` when that reads as an absolute path (plugin install), otherwise resolved per `vault-guide.md` §1.1.

Turn the owner's page answers into plan changes. The owner's answer outranks the proposed fix and the drop reason.

## Order

| # | action | constraint | verification |
|---|---|---|---|
| 1 | Read every answer from the page's `answers` collection | a blank answer on an already-decided or dropped card counts as `page.blank_means` | every item has an answer or the blank default |
| 2 | Pair each answer with its fix or drop reason; read every comment | a comment can widen a fix without disagreeing; a comment on a dropped item is an answer and outranks the drop | each pair is sorted into "applies the fix" or "changes it" |
| 3 | For each disagree, unclear or comment that changes a fix, ask the owner one question with 2–4 options and their consequences | one question per decision, with the id it settles in its text | `$VAULT_FRAMEWORK_PATH/bin/answers.sh record <plan>` stored the choice |
| 4 | Write `<run>/answers.md` (to-decide and decided items) and `<run>/answers-dropped.md` (dropped items): `| id | finding | group | severity | fix or drop reason | answer | comment |` | answers verbatim; cited in plan files as `<answer_prefix> <id>` | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh count` row totals equal the page's item count |
| 5 | Add both files to `owner.answer_files` in `plan-test.toml`, and each one that has a row to the plan's `answers` key as `<answer_prefix>=<path>` | prefix = `answer_prefix` | `$VAULT_FRAMEWORK_PATH/bin/answers.sh new <plan>` lists every id |
| 6 | Edit the plan files so each answer is reflected, citing `<answer_prefix> <id>` | the owner's answer outranks the proposed fix | `$VAULT_FRAMEWORK_PATH/bin/plan-test.sh precheck <run.toml>` exits 0. It proves that each id is cited, not that the plan builds the answer |
| 7 | Run the final reviewer of `$VAULT_FRAMEWORK_PATH/commands/_shared/owner-answers.md` on the plan | the plan text is final | `$VAULT_FRAMEWORK_PATH/bin/gate.sh answers <plan>` exits 0 |
| 8 | Run the project's rule check, if it has one, and `$VAULT_FRAMEWORK_PATH/bin/doc-lint.sh` on every changed file | re-read every flagged line | no flagged line contradicts an owner rule |
