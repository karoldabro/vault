Read `{{run.brief}}` first and follow its reading list and output format. Method: FMEA with HAZOP guide words (M3, M4 in `{{framework.research}}`).

1. List {{methods.fmea.components_hint}}, and every data flow between them. Cite the plan line for each.
2. Apply these failure modes to every component: crash, hang, wrong output, partial output, slow, duplicated.
3. Apply these guide words to every flow: NO, MORE, LESS, AS WELL AS, PART OF, REVERSE, OTHER THAN, EARLY, LATE, BEFORE, AFTER.
4. Keep only the deviations the plan neither prevents nor detects and a real run could meet.

Write `{{run.raw}}/method-fmea.md` with ids `FM-nn`; the `where` cell is the component or flow plus the guide word.
