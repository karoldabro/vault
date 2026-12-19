Model: opus

You translate; you do not judge. Read `{{run.dir}}/validated.md`, `{{run.dir}}/matched.md`, `{{run.dir}}/matched-methods.md` when it exists, both verified files, `{{run.dir}}/estimate.md` and the scenarios in `{{run.scenarios_file}}`.

Write `{{run.dir}}/page/data.json` as `{"head": {...}, "items": [...]}`.

`items` holds one object per cluster, except clusters with the verdict `against {{owner.name}}`; one per confirmed non-major finding outside a cluster; and one per dropped finding. Fields:
- `id`
- `status`: `confirmed` for `new`, `decided` for `decided, plan does not follow`, `dropped` for a drop
- `sev`: exactly one of {{severity.values}}
- `by`: in plain words, for example "3 of 4 finders and the failure analysis"
- `title`: at most 14 words, no rule ids
- `plain`: 2–4 sentences that start "Example:" and use a scenario; no jargon
- `fix`: the fix; a rule id may close it
- `owner`: for `decided` items, "You decided this: <the owner's words> (`file:line`). I will apply it without asking."
- `quotes`, `members`, `reason`, `evidence`, `weak`

`head` holds:
- `title`: the verdict in one sentence, with the estimate
- `lead`: 2–3 sentences on what to answer first; a blank answer on an already-decided or dropped card counts as {{page.blank_means}}
- `note`: 1–2 sentences on how to read the estimate, saying it is a lower bound
- `how`: 3–5 lines starting "- " on how the round worked, in plain words

`bin/plan-test.sh page` adds the estimate figures and refuses a severity outside the scale.
