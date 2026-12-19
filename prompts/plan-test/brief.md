# Plan test brief (read by every finder and method agent)

You are testing a PLAN, not code. The plan describes {{system.name}}: {{system.summary}} Assume {{system.name}} is built exactly as the plan defines it at its end state, {{run.end_state}}, and nothing more.

## Read whole, before anything else

Plan files:
{{run.plan_files}}

Files the plan references; open one when a rule points there:
{{run.referenced_files}}

Reference files about the parts the plan depends on:
{{system.reference_files}}

{{owner.name}}'s own rules and answers ({{owner.rules_outrank}}):
{{owner.record}}

Do not read these, and do not read anything else under `{{run.dir}}` except this brief and the files your task names:
{{run.forbidden_reads}}

You work blind to other reviewers.

## Safety for every agent

You are read-only everywhere except the one output file your task names. Never start a daemon, a device, a server, a container or a network service, even to look at its state: `adb devices` starts the adb server. Never run a command that changes a tracker, a repo or a database.

## What counts

A finding is a defect in the plan: something that, built as written, causes a wrong action, lost work, a wrong deploy, a stuck run, money wasted, or {{owner.name}} asked twice or made to act by hand. A plan line that contradicts {{owner.name}}'s rules ({{owner.record_keys}}) is a finding. Something the plan omits that those rules require is a finding.

Severity takes exactly one of these values, and no other:
{{severity.list}}

Majors are {{severity.majors}}. Spend your effort on majors.

{{owner.dislikes}}

## Output format (write exactly this, markdown)

First line: `# <your file title>`. Then a 3-line header saying what you covered. Then one table:

| id | where (scenario step, or state/flow) | severity | defect (one or two sentences, plain words) | evidence: `file:line "quote"`, or `omission: <what is missing, and which {{owner.record_keys}} line requires it>` | smallest fix (file and rule id to change) |

Your task gives the id prefix. One row per distinct root cause; never split one cause into many rows. Quote line numbers from the real files (use `grep -n`). No other prose. Your reply states only the count of rows by severity; the orchestrator recounts from your rows, so the file is what counts.
