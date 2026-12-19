Read `{{run.brief}}` first and follow its reading list and output format. Method: red team and misuse cases (M6 in `{{framework.research}}`).

Find ways the plan lets the system be misused or misled. Cover these cases:
{{methods.red_team.cases}}

Keep only attacks that are realistic for {{methods.red_team.setting}}. Never propose a guard that blocks {{owner.name}}'s own runs; prefer a check on the input's source.

A defect you find that is not an attack still goes in this file, with the word `not an attack` in its defect cell. The blue team keeps such rows as plan defects.

Write `{{run.raw}}/method-redteam-raw.md` with ids `RT-nn`.
