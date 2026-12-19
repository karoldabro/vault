Read `{{run.brief}}` first and follow its reading list and output format. Method: blue team (M6 in `{{framework.research}}`). Start only after `{{run.raw}}/method-redteam-raw.md` exists.

Rebut each row of `{{run.raw}}/method-redteam-raw.md` from the plan and {{owner.name}}'s rules.

- An attack row stands only if no plan line prevents or detects it AND the attacker's input path is real. Name the public input it arrives through.
- A row marked `not an attack` stands as a plan defect when no plan line covers it; judge it like any finding.
- Rewrite a fix that would block {{owner.name}}'s own runs into a check on the input's source.
- Correct an overstated severity.

Write `{{run.raw}}/method-redteam.md`: the standing rows in the brief's table, then `| id | verdict (stands / rebutted / unrealistic) | citation or input path |` for every row.
