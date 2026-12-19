Read `{{run.brief}}` first and follow its reading list and output format. Method: STPA (M1 in `{{framework.research}}`).

1. Name the losses: {{methods.stpa.losses}}.
2. Name the controllers: {{methods.stpa.controllers}}. For each controller, list its control actions and the feedback it receives, citing the plan line.
3. For each control action, check the four unsafe types: not given; given when unsafe; wrong timing or order; stopped too soon or applied too long.
4. For each unsafe control action, find the stale or missing belief that causes it.

A finding is an unsafe control action the plan does not prevent, with its causal scenario. Write `{{run.raw}}/method-stpa.md` with ids `ST-nn`; the `where` cell is controller + control action.
