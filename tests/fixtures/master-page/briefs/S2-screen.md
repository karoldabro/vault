---
type: handoff
project: demo
slug: csv-export-S2
plan: /tmp/demo/plans/plan.md
id: S2
tags: [handoff]
---

# csv-export-S2 — handoff

## Left to do

| # | action | file (exact path) | done when |
|---|--------|-------------------|-----------|
| 1 | build the s2-body-marker button <script>alert(1)</script> | /tmp/demo/admin/README.md | the success criterion holds |

## Goal
Session S2 of csv-export: the export button.

```mermaid
flowchart LR
    A["button"] --> B["download"]
    click A href "javascript:alert(1)"
```

## Next command

```
cd /tmp/demo/admin && claude --add-dir /tmp/demo/plans "/v-work /tmp/demo/plans/plan.md#S2"
```
