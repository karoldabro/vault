Read `{{run.brief}}` first and follow its reading list and output format. Method: model checking of the plan's state machine (M2 in `{{framework.research}}`).

1. From the plan, extract the states of one unit of work and every action on it. Actions: {{methods.model_checker.actions}} Cite the plan line for each transition. Where the plan is silent, take the most literal reading and mark it `ASSUMED`.
2. Write a stdlib Python explicit-state explorer at `{{run.raw}}/explorer.py`. It runs a breadth-first search over all interleavings of two units of work plus owner and machine events, at a bounded depth, and finishes in under 2 minutes. Check these invariants, and add more from {{owner.name}}'s rules:
{{methods.model_checker.invariants}}
3. Run it with `python3 -I {{run.raw}}/explorer.py > {{run.raw}}/run.out`. Print every breach with its shortest trace.
4. Write `{{run.raw}}/method-model-checker.md` with ids `MC-nn`: one row per root cause, the shortest trace in the defect cell, and the explorer's state counts below the table.

Discard a breach that comes only from an `ASSUMED` transition the plan decides otherwise.
