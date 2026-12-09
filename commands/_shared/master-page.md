# Shared module — the master plan page

Binding on `bin/render-master.sh` and every step that publishes a `/v-pm` master's page. A `/v-pm`
master has a page beside it, `plan.human.html`, that the operator opens through the link in
`human_plan`. A script writes the page from `plan.md` and the briefs. A model never edits it.

`commands/_shared/human-plan.md` owns the parts both pages share: escaping, the session graph, the gate
order and the publish routine (`## Publish`). This file owns what differs.

## Call and output

`bin/render-master.sh <plan> [--stdout]` writes `plan.human.html` beside the plan. With `--stdout` it
prints the same bytes and writes nothing. `bin/render-master.sh <plan> --kind` prints the kind of page
the plan gets: `master`, `human` or `none`. `bin/render-master.sh <plan> --record <value>` writes
`human_plan` and the `.gitattributes` line of `human-plan.md` `## Publish`; it takes the values
`human-plan.md` § Gate order step 4 takes. Exit 2 means the plan is unreadable, is no `/v-pm` master, has an empty
`## Sessions` table, `bin/pm-plan.sh order` refused it, or `--record` got another value.

## Which plans get a master page

`master_page_kind` in `lib/master-check.sh` decides, and `--kind` and `bin/gate.sh human` both call it.

| plan | kind |
|------|------|
| names an `arch_spec` | `human`: `bin/render-human.sh` writes its page |
| frontmatter `tags`, an inline list, hold the token `feature-plan`, and `## Sessions` holds a row | `master` |
| the same, with an `https://claude.ai/artifact/` URL or a URL on a listed host in `human_plan` and no `plan.human.html` beside it | `none`: another tool owns that page |
| any other plan, a `/v-team` master without `arch_spec` included | `none` |

## Page structure

1. `<h1>`: the plan's title line.
2. `## Need` as written, or `## Task` when the plan has no Need.
3. The goal line, only for a plan with `goal_fit: required`: the id that the `goal` row of
   `## Goal fit` names, and that criterion's text. `baseline` and `last run` never reach the page.
4. `Needs you`: each `## Open & deferred` row whose owner is `operator` and whose status is not
   `done`, `closed`, `dropped` or `resolved`, with its `unblocks` cell.
5. `Run order`: one line per wave of `bin/pm-plan.sh order`, each session a pill holding its id and
   readiness, linked to its card. The session graph follows.
6. `Sessions`: one card per row, in the order `pm-plan.sh order` prints. A card is closed by default.
   Its summary shows id, scope, command and readiness. Its body shows `repo`, `depends`, `date`,
   `evidence` as `result`, and `deviation`, each only when filled. Then it shows the brief's file name
   and its `## Next command` section.
7. A row that is not `done` also shows its whole brief, less `## Next command`, inside a closed
   `<details>`. A `done` row shows no more of its brief.
8. `## Success criteria` as written.
9. The last line names the plan's file name and `briefs/`.

A brief is the first file `briefs/<id>-*.md` beside the plan. Its frontmatter and its `# ` title are
dropped. Its `## ` headings render as `<h3>`, outside fenced blocks. Every other construct renders as in
`human-plan.md` `## Rendering`.

## Size

The page of `~/vault/digitally-core/plans/device-sync-tests/plan.md` stays under 204800 bytes. The
publish routine reads the live page into the session before it publishes, so the page size is paid
once per close.

## Determinism

The page is a function of `plan.md` and the briefs `pm-plan.sh order` names. A brief shows by its file
name, never by its absolute path. The renderer runs under `LC_ALL=C`, writes no time or working
directory, and never iterates with `for (k in a)`. A claim at pickup changes a row and leaves the page
stale until the next close republishes it.

## What the kind rule does not catch

A master linked to an artifact URL, or a URL on a listed host, whose `plan.human.html` was deleted reads `none`, so
`bin/gate.sh human` passes it silently. Restore the page with `bin/render-master.sh <plan>`.
