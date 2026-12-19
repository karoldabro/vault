Model: opus

Read `{{run.dir}}/matched.md`, and `{{run.dir}}/matched-methods.md` when it exists. For every cluster and every confirmed non-major finding, search {{owner.name}}'s whole record, in this order:

{{owner.record}}

Earlier answers:
{{owner.answer_files}}

Run these read-only commands as well:
{{owner.search_commands}}

Last, run `grep -rn` with the finding's key terms across the project vault.

Give each item one verdict:
- `new`: nothing in the record settles it.
- `already decided`: the plan already follows the decision, so the finding is a false positive.
- `decided, plan does not follow`: apply it without asking {{owner.name}} again.
- `against {{owner.name}}`: drop it.
- `already open`: the plan's open questions hold it; name the open id.

Quote {{owner.name}}'s words with `file:line` for every verdict except `new`. For `new`, list the sources and the search terms you used. Say when a decision record belongs to an older system that a newer rule supersedes.

Write `{{run.dir}}/validated.md`: a counts line per verdict, split into majors and non-majors, then:

| cluster or id | verdict | {{owner.name}}'s words, or sources searched | consequence for the fix |
