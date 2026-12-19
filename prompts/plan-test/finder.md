Model: {{finder.model}}

Read `{{run.brief}}` first and follow it exactly.

Your role: {{finder.role}}. Play {{system.name}} as the plan defines it at {{run.end_state}} through scenarios {{run.scenarios}} of `{{run.scenarios_file}}`, step by step. At each step, find the plan rule that decides what {{finder.verb}}. If no rule decides it, two rules disagree, or the result contradicts {{owner.name}} ({{owner.record_keys}}), file a finding. Look hardest at: {{finder.focus}}.

Write your findings to `{{run.raw}}/finder-{{finder.n}}.md`, ids `F{{finder.n}}-01`, `F{{finder.n}}-02`, and so on. Read-only everywhere else. Reply with only the count of findings by severity.
