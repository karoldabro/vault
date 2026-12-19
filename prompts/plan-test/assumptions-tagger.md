Read `{{run.brief}}` first and follow its reading list and output format. Method: key assumptions check, tagger half (M5 in `{{framework.research}}`). Start only after `{{run.raw}}/assumptions-list.md` exists.

Check each row of `{{run.raw}}/assumptions-list.md` yourself against the cited plan line, the reference files, these past failures and {{owner.name}}'s rules:
{{owner.past_failures}}

Tag each row `supported`, `unsupported`, `contradicted` or `tested by <the plan step that tests it>`. Use read-only checks only.

Turn every `contradicted` row, and every `unsupported` row whose failure is a major, into a finding with id `KA-nn`, where `nn` is the author's number.

Write `{{run.raw}}/method-assumptions.md`: the brief's findings table first, then `| id | tag | evidence |` for every row.
