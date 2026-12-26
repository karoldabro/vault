# Shared module — the human plan page

Binding on `bin/render-human.sh`, `bin/gate.sh human` and every step that publishes a page. A
plan that names an architecture spec has a page beside it, `<plan name>.human.html`, that a person
reads before approving. A script writes the page from the plan and the spec. A model does not.

## Call and output

`bin/render-human.sh <plan> [--repo <root>] [--stdout] [--format html|md]` writes the page beside the
plan. With `--stdout` it prints the same bytes and writes nothing. `--format md` writes
`<plan name>.human.md` instead, for a markdown host: § Markdown output. `--repo` is accepted so `bin/gate.sh human` can
pass it on; the page does not depend on it. Exit 2 means the plan is unreadable, has no text under
`## Task`, a file the renderer needs is missing, or the section list names an unknown mode.

`bin/gate.sh human <plan> [--repo <root>]`. `all --phase approve` runs it after `arch`, with the same
`--repo`.

## Page structure

The page carries only what the operator supplies or judges. Everything a gate checks stays in the plan
and the spec.

1. `<h1>`: the plan's title line.
2. One block per row of `templates/human-plan-sections.tsv`, in file order. A row is five tab-separated
   fields: `source` (`plan` or `spec`), `section`, `mode`, `cols` and `heading`. `cols` is `*` or the
   column names to keep, space-separated, with an underscore for a space inside a name. A block whose
   section is absent, or whose mode keeps nothing, is left out with its heading. The `plan` rows come
   first, then the `spec` rows.
3. After each file's rows, every section of that file the list does not name, in file order, shown as
   its heading and its mermaid blocks only. A section with no mermaid block is left out. This rule is
   what keeps a diagram from ever missing the page.
4. The last line names the plan's file name and the plan's `arch_spec` value as written.

Frontmatter is never shown. The listed columns keep status flips, dates, verdicts and evidence off the
page, so writing them never makes the page stale.

## Modes

- `all`: the section as written.
- `task`: the section as written, less the text from `Keywords:` to the end of its paragraph.
- `match:<columns>:<words>`: keeps an item that contains one of the `|`-separated words, ignoring case,
  `*` and backticks. An item is a table row, a bullet with its indented continuation lines, or a
  paragraph. A table row is judged on the first of the `|`-separated columns it has, or on its whole
  text when it has none. A bullet or paragraph is judged on its text before the first `:`. `###`
  headings are dropped.
- `er`: draws the section's table as one mermaid `erDiagram` and drops everything else in the section,
  hand-written diagrams included. A section with no table shows its hand-written diagrams instead. A token keeps `[A-Za-z0-9_]` and turns every other character into
  `_`. `key` `UQ` becomes `UK`, and a key other than `PK`, `FK` or `UK` is dropped. A `references`
  value of the form `table.column` draws `table ||--o{ <row table> : <column>`; any other value draws
  nothing. The generated lines skip the mermaid line filter below, since every token is plain.
- `signatures`: lists each table row as `interface.method(params): returns`, with `, throws <x>` when
  `throws` is neither empty nor `-`. `params` of `-` prints as `()`.
- `labels`: the section as written, except that inside a double-quoted string of a mermaid block a
  parenthesis group that follows a letter, digit or `_` becomes `()`. `"Svc.run(id: int)"` becomes
  `"Svc.run()"`, and `"step (a)"` stays.

Every mode but `er` shows the section's mermaid blocks, under the first row that names the section only.
`match` and `diagrams` drop every other fenced block.

## Rendering

Each block is `<h2>` with the escaped heading, then its body. A table is `<table>` with `<th>` cells
from the header and `<td>` cells for every kept row, and a cell beyond the header is shown too. A mermaid
fence is the opening tag `<pre class="mermaid">` alone on its line, the body, and `</pre>` alone on its
line, and the body may be empty. Another fence is `<pre><code>`. A `~~~` fence and an indented code
block are not recognised and render as paragraphs.

Constructs that render: table, bullet list, numbered list, paragraph, bold, code span, and a
`###` heading. An indented line that is not a bullet joins the item before it with a space, and an
indented bullet is an item of the same flat list. Any other line renders as an escaped paragraph.
`\|` in a cell is one pipe. A kept Sessions table with a `depends` column is followed by its graph.

## Markdown output

`--format md` keeps the blocks, their order and every mode of the HTML page. The title is a `# ` line,
each block heading a `## ` line, and a `###` heading stays `###`. Prose, bullets, numbered items, code
spans and bold pass through as written. A table is a markdown table of the kept columns, with each `|`
in a cell written as `\|`. A mermaid block, the session graph and the `er` diagram are each a
` ```mermaid ` fence, and another kept fence is a plain ` ``` ` fence. The footer is one line. The
mermaid line filter of § Escaping applies; HTML escaping does not. Outside a fence, blank lines collapse
to one. The gate never checks the markdown page.

## Escaping

- Cells and prose escape `&`, `<` and `>`. A code span becomes `<code>` and `**x**` becomes
  `<strong>` after that.
- A mermaid body escapes `&` and `<` only, so `-->` stays readable. A mermaid line that holds `click`,
  `%%`, `href`, `javascript` or `vbscript`, in any letter case and anywhere in the line, is left out.
  A label that merely contains one of those words is left out with it.
- The page holds no `<script` tag and no external file but the fonts stylesheet.

## The session graph

`flowchart TD`, then one node line per session, `ID["ID label"]`, then one edge line per dependency,
`A --> B`, in table order and deduplicated, with no self edge. An id must match `^[A-Za-z0-9_-]+$`
or its row is skipped, and the first row of a repeated id wins. An id that is a mermaid keyword (`end`,
`graph`, `subgraph`, `style`, `class`, `click`, `default`, `flowchart`, `linkStyle`) is drawn as
`n_<id>`. A label keeps only `[A-Za-z0-9 .,:/_-]` from the scope, with single spaces, and stops
within 48 characters at a word boundary.

## Determinism

The renderer runs under `LC_ALL=C`, reads bodies from files rather than `awk -v`, never iterates
with `for (k in a)`, writes no time, path or working directory, and ends the page with exactly one
newline. The same plan and spec give the same bytes on every `awk`.

## Gate order

1. The plan is unreadable: exit 2.
2. `master_page_kind` prints `none`: exit 0, no output. `arch` already refuses a plan without
   `arch_spec` in a profiled repo. It prints `master` and the frontmatter has no `human_plan` key: the
   note `<plan> names no human_plan, so its master page is not checked`, exit 0. The kinds are in
   `commands/_shared/master-page.md`; the renderer of step 6 follows the kind.
3. `human_plan` is empty: refuse.
4. `human_plan` is none of `https://claude.ai/artifact/<id>` with an id of letters and digits, an
   `http://` or `https://` URL whose host is listed in `human_plan_hosts`, and `file:` followed by the
   page's file name: refuse. `human_plan_hosts` is a key of `~/vault/_global/config.md`, or of
   `$VAULT_HOME/_global/config.md` when `VAULT_HOME` is set. Its value lists host names, split on commas
   or spaces and matched without case. A port is allowed; a URL with a user part is refused. A URL on a
   listed host is checked like an artifact URL: only its shape and the local page.
5. The page is missing: refuse.
6. A fresh render, compared with `cmp` against the page, differs: refuse. The renderer failing is exit 2.

Success prints `human: ok <page path>` to stdout. A refusal prints `REFUSED human <plan>: <problem>`
to stderr.

| defect | `<problem>` text |
|--------|------------------|
| step 3 | plan names no human_plan |
| step 4 | human_plan must be an https://claude.ai/artifact/`<id>` URL, an http(s) URL on a host in human_plan_hosts, or file:`<page name>` |
| step 4, an unlisted host | human_plan host `<host>` is not listed in human_plan_hosts of `<config path>` |
| step 5 | human page is missing: `<path>` |
| step 6 | human page is stale: first difference at line `<N>` |

## Publish

The one routine that publishes a page. The `/v-team` propose step, the close
(`commands/v-work/steps/05-commit-capture.md` §5.1b) and `/v-pm` capture each run it on one plan. It
runs in the main session, never in a subagent, because only the main session holds the Artifact tool.

1. Run `bin/render-master.sh <plan> --kind`. Stop on `none`, and on `master` when the frontmatter has
   no `human_plan` key: nothing is rendered, published or pushed. `/v-pm` capture writes the key.
2. Run `bin/vault-sync.sh pull <vault>`. On a failure, say so in one line and go on with the local plan.
   When a warning names the plan, its spec or its page, stop: `commands/_shared/vault-sync.md` § Exit 1 that names files.
3. Run `bin/gate.sh human <plan>`. Exit 0 with an artifact URL in `human_plan` means the published page
   is current: stop. Exit 0 with a URL on a listed host means another tool publishes that page: stop. Otherwise render with the kind's renderer, `bin/render-master.sh <plan>` or
   `bin/render-human.sh <plan>`. A renderer exit 2: report its line and stop.
4. `human_plan` is empty or `file:<page name>`, and `human_plan_hosts` is set: never call the Artifact tool,
   because the operator keeps pages on those hosts. Go to step 7 with `file:<page name>`, and tell the operator
   in one line that the page waits for its host. A project rule that says how to publish there runs first, and
   step 7 then records the URL it gives. Otherwise load the `artifact-design` skill.
5. `human_plan` is an `https://claude.ai/artifact/` URL: call the Artifact tool with `action: read` on
   it, then publish the page file with `url` set to it. The render replaces the live page. Never merge
   the live version into it by hand, and never pass `force`. On a refused publish, pull and render
   again. Publish once more only when the render differs from the refused file. Otherwise keep the URL
   and tell the operator in one line that the live page holds a newer version.
6. `human_plan` is empty or `file:<page name>`: call the Artifact tool with `action: quickstart` and
   intent `other`, then publish the page file without `url`.
7. Run `bin/render-master.sh <plan> --record <value>` for every kind. The value is the URL step 4 or 6
   gave, the URL already held, or `file:<page name>` after a failed publish, with no Artifact tool or
   while the page waits for its host. `--record` takes the values step 4 of § Gate order takes. A failed publish also gets one line to the operator. The next run retries a `file:` value,
   and a kept URL whose publish failed is published by the next close that changes the plan. `--record`
   also adds `*.human.html merge=union` to the plan folder's `.gitattributes`, so two closes never
   conflict on a page; a union-merged page stays stale until the next run renders it again.
8. Run `bin/gate.sh human <plan>`. The close and `/v-pm` capture then push the plan, the page and
   `.gitattributes` with `bin/vault-sync.sh push <vault> -m "page <plan name>" <paths>`, acting on the
   exit code as `commands/_shared/vault-sync.md` says. The propose step leaves them to its commit.

## What the gate does not prove

It does not compare the published Artifact, or a page on a listed host, with the local page, and a URL
proves only its shape. A
page opened as a local file shows diagrams as source text, because the page holds no script.
