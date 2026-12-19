Model: opus

Read `{{run.dir}}/verified-finders.md`. Take every finding confirmed with severity {{severity.majors}}.

Merge findings that share the same root cause AND the same plan clause to change, so that one fix closes both. Findings on the same scenario with different causes stay apart. A finding that names two defects closed by two different fixes joins both clusters; list it in both and say so in one line above the table.

Write `{{run.dir}}/matched.md`. The first table is:

| cluster | member ids | finders (set of 1-{{finders.count}}) | severity | root cause | plan clause | fix |

Cluster ids are `D-01`, `D-02`, and so on. The `finders` cell holds the finder numbers, for example `{1,3}`; `bin/plan-test.sh estimate` reads it. Below the table, list the confirmed non-major ids in one line.
