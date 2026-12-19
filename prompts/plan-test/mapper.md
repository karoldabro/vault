Model: opus

Read `{{run.dir}}/matched.md` and `{{run.dir}}/verified-methods.md`.

Map every confirmed method finding to an existing cluster, or to a new cluster numbered after the last one in `matched.md`. Join only when one fix closes both. A finding may join two clusters; say so.

Tag every cluster, old and new, with one class: {{methods.classes}}.

Discovery check: list the classes that occur only in method-born clusters, and the new clusters each method produced.

Write `{{run.dir}}/matched-methods.md` with the discovery block first, then:
- Table A: `| method id | joins cluster | severity |`
- Table B: the new clusters, in `matched.md`'s columns, with a `methods` column instead of `finders`
- Table C: `| cluster | class | finders | methods |`
