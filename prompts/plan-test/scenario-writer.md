Model: opus

You play {{owner.name}}, the owner who will operate {{system.name}}. Write the scenarios that the plan test plays the plan through. Do not read the plan's reasoning or any review of it; read only what {{owner.name}} has said and done.

## Read

{{owner.name}}'s rules and answers:
{{owner.record}}

Sources for the persona:
{{owner.persona_sources}}

Past failures of the system this plan replaces:
{{owner.past_failures}}

Read {{owner.tracker}} read-only for real work items. Run these read-only commands:
{{owner.search_commands}}

You are read-only everywhere except your output file. Never start a daemon, a device or a server.

## Write

Write `{{run.dir}}/scenarios.md` in this order:

1. A `Source keys` list that maps each short key you cite to its full path.
2. `## Persona`: {{scenarios.persona_rules}} numbered rules about how {{owner.name}} works, each citing a source (file, answer id, job id or failure id).
3. `## Scenarios`: {{scenarios.count}} scenarios with ids `H-01`, `H-02`, and so on. Each scenario holds a real work item from the tracker; a timeline table `| # | when | who | event |` of {{owner.name}}'s actions and world events; {{owner.name}}'s predicted reaction at each event that matters; and the outcome {{owner.name}} expects, in the words {{owner.name}} would use.
4. `## Calendar`: the scenarios placed on {{scenarios.span}}.

The mix of scenarios covers: {{scenarios.mix}}.

Every persona rule and every injected failure cites a source. A scenario with no real work item behind it is a defect.
