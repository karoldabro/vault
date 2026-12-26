---
type: guide
tags: [framework, process, guide]
---

# Vault Guide — How to work with the vault

This is the process document for any project using the vault framework. A repo overrides parts of it in
its own `VAULT.md` (§1.1), its `CLAUDE.md`, or `<project-vault>/conventions.md`.

The vault is Markdown knowledge in a fixed folder layout. Search for an existing document before you
write a new one. Capture a session after real work and an ADR after a decision, and keep the index files
current.

---

## 1. Layer model

Three layers each own different content. Never mix them.

| Layer | Owns | Source of truth | Storage |
|------|------|------|------|
| **Framework** | Process docs, templates, commands. Generic. | `git@github.com:karoldabro/vault.git` | Installed once per machine at `$VAULT_FRAMEWORK_PATH` — a Claude Code plugin cache dir, or a git clone (default `~/workspace/vault/`). Read globally, never copied into a project. |
| **Project** | Features, decisions, sessions, MOC, architecture for one product. Specific. | Per-project vault (global `~/vault/<project>/` or in-repo `<code-repo>/vault/`) | Resolved per command — see §1.1 |
| **Machine** | Local state: coupled-groups, auto-memory dirs, install config. Not committed. | Local-only | `~/vault/_global/` (incl. `config.md`), `~/vault/<project>/memory/parent` |

**How to tell project from machine:** content that someone cloning your repo would not need is machine
layer.

---

## 1.1 Vault location & config resolution

Every command resolves two paths when a run starts.

**Framework path** — `$VAULT_FRAMEWORK_PATH`. It holds `vault-guide.md`, `templates/`,
`tool-playbook.md`, `personas/`, `lib/`, `bin/`, and the commands. Resolved in order, first hit wins:

1. **`${CLAUDE_PLUGIN_ROOT}`**, when a command file's text shows it as an absolute path. Claude Code
   substituted the placeholder at load time, so this is the only value guaranteed to match the files
   currently running.
2. **`<code-repo>/VAULT.md`** → the `framework_path` key.
3. **`~/vault/_global/config.md`** → `framework_path`, captured at install time by `setup.sh`.
4. **Built-in default** `~/workspace/vault`.

A plugin install puts the framework in a versioned cache directory that every update changes, so nothing
writes it to `config.md` or to any `VAULT.md`. A symlink install gives a stable path, and `config.md` is
authoritative. The two modes exclude each other — see `INSTALL.md`.

**Vault path** — resolved in order, first hit wins:

1. **`<code-repo>/VAULT.md`** → the `vault_path` key. Relative paths resolve against the repo root, so
   `vault_path: ./vault` keeps the vault in the repository; `~/vault/givore` keeps it global.
2. **`~/vault/_global/config.md`** → `vault_home`, the global default chosen at install.
3. **Built-in default** `~/vault/<slug>/`, slug from `coupled-groups.md` or the repo basename.

**Pull request token** — `~/vault/_global/config.md` key `pr_token.<host>/<workspace>`, for example
`pr_token.bitbucket.org/godigitally: ~/.keys/digitally/bitbucket-pr.token`, names the file
`bin/deliver.sh` sends to Bitbucket Cloud as a bearer token. The operator writes it; no script does. The
file must resolve under `~/.keys/`, be owned by the operator, have mode 400 or 600 and hold one line.
GitHub needs no key: `gh` uses its own login.

**Human plan hosts** — `~/vault/_global/config.md` key `human_plan_hosts`, for example
`human_plan_hosts: affine.local`, lists the hosts whose `http(s)` URLs `human_plan` may hold. While it is set, no new page goes to
claude.ai. The rules are `commands/_shared/human-plan.md` § Gate order step 4 and § Publish step 4.

`VAULT.md` is optional, sits at the repo root, and templates from
`$VAULT_FRAMEWORK_PATH/templates/VAULT.md`. Every command reads its five sections once at start
(`01-analyze.md` §1.4) and carries them forward. Unknown keys are ignored; no `VAULT.md` means every
default and a global vault.

| Section | Keys | Effect |
|---------|------|--------|
| `config` | `vault_path`, `framework_path`, `slug` | Path + identity resolution (above). |
| `structure` | `add_folders: [...]`, `rename: {std: alias}`, `optional: [...]` | Scaffold extra folders, alias standard ones locally, silence "missing folder" for optional ones. |
| `behaviour` | `load_context_extra: [...]`, `capture_indications: true\|false`, `suggest_rename: true\|false`, `vault_autosync: true\|false` | Folders Step 2 loads beyond defaults; whether capture runs the indication scan; whether step 1 suggests a session rename; whether an out-of-repo vault is pulled and pushed automatically (below). |
| `hooks` | `<phase>: <prose>` | Per-project instruction injected at a lifecycle phase (below). Prose only, never run as a shell command. |
| `tools` | `task_tracker`, `task_tracker_mcp`, `task_tracker_key`, `guidance` | Which task-tracker MCP this repo uses (Jira, Asana), so the lifecycle can fetch ticket context. A suggestion, not a gate. |

**Cross-project feature workspaces** live in `~/vault/_features/`, outside any single project vault and
its own committed vault. `/v-pm` writes them; each session of the plan reads them through
`commands/_shared/feature-pickup.md` or a `features/<feature>` symlink. Protocol: [docs/cross-project-workspaces.md](docs/cross-project-workspaces.md).

### Vault git sync — out-of-repo vaults

A vault under `~/vault/<slug>/` sits outside the code repo's commits, so every v-* command routes git
through `$VAULT_FRAMEWORK_PATH/bin/vault-sync.sh` and **never through raw `git`**:

```bash
vault-sync.sh pull <vault>                        # before reading vault context
vault-sync.sh push <vault> -m "<subject>" [paths] # after the vault writes land
```

Exit codes, all non-fatal: `0` synced · `1` a git operation failed; a conflicting rebase is aborted, and a
warning names local edits left in a stash and files with unresolved conflicts ·
`3` not a git repo, noted once, and `git init` never runs for the user ·
`4` the vault lives inside the code repo, so the code commit covers it and sync skips silently ·
`5` no upstream, so `push` committed locally and said so.

**A sync failure never halts a lifecycle and never blocks a capture.** `/v-ask` is excluded entirely: it
promises no git write, and a pull rewrites the worktree. `behaviour.vault_autosync` governs it, defaults
to on, and falls back to `vault_autosync` in `~/vault/_global/config.md`. Contract:
`$VAULT_FRAMEWORK_PATH/commands/_shared/vault-sync.md`.

### Lifecycle hooks — phases, precedence & failure modes

A hook attaches a prose instruction to a lifecycle phase. `/v-work` and `/v-team` read it once at step 1
(§1.4), then treat it as binding for that phase. The value goes into the agent's prompt and is **never
run as a shell command**. There are **14 phases**: two bookends plus a `pre_`/`post_` pair per step.

| Phase | Fires |
|-------|-------|
| `on_start` | Lifecycle begins — first action after config resolution (§1.4), before any step work. |
| `pre_analyze` / `post_analyze` | Around ANALYZE (step 1). |
| `pre_load_context` / `post_load_context` | Around LOAD CONTEXT (step 2). |
| `pre_propose` / `post_propose` | Around PROPOSE (step 3). `post_propose` fires before the approval gate. |
| `pre_execute` / `post_execute` | Around EXECUTE (step 5). `pre_execute` fires after the gate is approved. |
| `pre_commit` / `post_commit` | Around `git commit` (step 6 §5.1). `post_commit` runs after the commit, before `/v-capture`. |
| `pre_capture` / `post_capture` | Around `/v-capture` (step 6 §5.4). |
| `on_end` | Lifecycle ends by any path: success, gate rejection, or abort. |

The APPROVAL GATE (step 4) takes no hook, because it is your decision. In `/v-team`, `pre_/post_propose`
and `pre_/post_execute` fire at the loop's outer boundary, not once per round.

Precedence and failure modes — the framework never halts:

1. A hook never runs as a shell command. It is prose guidance.
2. On a conflict, `CLAUDE.md` and `indications/` rules beat a hook. Surface the conflict at the approval
   gate rather than quietly obeying the hook.
3. A hook needing a down MCP: try it, fall back, and say so.
4. Malformed or empty hook prose: skip it and note it. Do not fail the run.

---

## 2. Folder map (per-project vault)

```
<project-vault>/
├── _moc.md                  # Map of Contents — entry point, hand-edited
├── _feature-index.md        # Master cross-reference table (optional but recommended)
├── _tags.md                 # Tag registry (optional)
├── architecture/            # System-level design docs
│   └── _overview.md
├── business/                # Strategy, roadmap, competitors (optional)
├── community/               # Off-product channels (optional)
├── decisions/               # ADRs (Architecture Decision Records)
│   ├── _inventory.md
│   ├── README.md
│   └── ADR-001-<slug>.md ...
├── design/                  # Brand, accessibility (optional)
├── features/                # Subject-matter dossiers, one per feature/domain
│   └── <NN>-<slug>.md or <slug>.md
├── campaigns/               # /v-loop campaign state, one dir per campaign; results/ is .gitignored
├── guides/                  # Cross-project integration contracts (API shapes, enums, data flow; no impl code)
├── handoffs/                # /v-handoff session handoffs — what the next session must carry on
│   └── YYYY-MM-DD-HHMM-<slug>.md ...
├── indications/             # How to work ON this project: patterns, standards, testing rules
│   ├── _index.md
│   └── <slug>.md ...
├── legal/                   # Policies, sub-processors (optional)
├── marketing/               # Channels, listings (optional)
├── memory/                  # Auto-memory mountpoint (symlink; .gitignored)
├── operations/              # Runbook, support, vendors (optional)
├── plans/                   # /v-team plans + their .trail.md sidecars (opt-in via add_folders)
├── processes/               # Repeatable workflows
├── reports/                 # /v-report problems found during other work, to fix or drop later
├── requirements/            # /v-pm business-logic specs — the knowledge center (single-repo). SPEC stage (optional)
│   ├── _index.md
│   └── <slug>.md ...
├── research/                # User research, qual data, secondary/literature research (optional)
├── serena/                  # Serena memories mountpoint (symlink; .gitignored)
└── sessions/                # Time-bound work logs
    ├── _exploration-plan.md (optional)
    └── YYYY-MM-DD-HHMM-<slug>.md ...
```

An underscore prefix (`_*`) marks a meta, index, or mountpoint file, and sorts to the top of its folder.

---

## 3. Index files — when to touch

| File | Touched when |
|------|--------------|
| `_moc.md` | New feature, process, architecture, **or requirements** doc appears. New section is added. |
| `_feature-index.md` | A feature row changes (new tables, new pages, new doc). |
| `decisions/_inventory.md` | Every new ADR. Assigns sequential ID. |
| `indications/_index.md` | Every new indication (working rule/pattern/standard). |
| `requirements/_index.md` | Every new `/v-pm` requirements doc (single-repo knowledge center). |
| `_tags.md` | New tag introduced. |

Skip an index update and the duplicate check (§7) will not find your work.

---

## 4. Templates

They live in `$VAULT_FRAMEWORK_PATH/templates/`. Copy one, fill in the frontmatter, write the content.
Never edit a template from inside a project.

| Template | Use for |
|----------|---------|
| `decision.md` | New ADR. Sequential ID from `_inventory.md`. |
| `feature.md` | New feature dossier. |
| `indication.md` | New working rule / pattern / standard. Catalogued in `indications/_index.md`. |
| `session.md` | New session log. Usually written by `/v-capture`. |
| `handoff.md` | What the next session carries on. Written by `/v-handoff`; lives in `handoffs/`. |
| `report.md` | A problem found during other work. Written by `/v-report`; lives in `reports/`. |
| `plan.md` | `/v-team` converged plan + work items + test backlog. Current truth only; lives in `plans/`. |
| `trail.md` | The plan's process record — findings, rejected options, `per-round metrics`. Sibling `plans/<slug>.trail.md`, named by the plan's `process_record` key. |
| `project-moc.md` | First-time project setup. |
| `process.md` | Repeatable workflow. |
| `architecture.md` | System-level design doc. |
| `VAULT.md` | Per-repo config (written into the code repo by `/v-init`). |

---

## 5. Stub conventions

A document is a stub if it carries any of: frontmatter `status: stub`, a `<!-- TODO -->` placeholder, or
under 40 lines of content excluding frontmatter and headings.

When you fill a stub, remove the `status: stub` frontmatter and every `<!-- TODO -->` marker, and
overwrite it in place. Never create a second document.

```bash
grep -rilE "status: ?stub|<!-- TODO -->" <project-vault>/
# Or by length:
find <project-vault>/ -name "*.md" \
  | xargs wc -l | awk '$1 < 40 && $2 != "total" { print }'
```

---

## 6. When to save what (decision tree)

Decide by the kind of artifact you hold.

| Artifact | Goes in | Filename |
|---------|---------|----------|
| Reusable trade-off / chosen approach with rationale | `decisions/` | `ADR-NNN-<slug>.md` |
| Subject-matter knowledge spanning multiple sessions | `features/` (or `architecture/` if system-level) | `<NN>-<slug>.md` or `<slug>.md` |
| Plan-time business-logic **spec** (requirements, rules, glossary) — the knowledge center, written by `/v-pm` | `requirements/` (single-repo) or `_features/<f>/requirements.md` (2+ repos) | `<slug>.md` |
| What the operator answered while planning, word for word | beside the plan, only through `bin/answers.sh record` (`commands/_shared/owner-answers.md`) | `answers.md`, or `<plan>.answers.md` |
| How to work on **this** project: pattern, coding standard, testing convention, instruction | `indications/` | `<slug>.md` |
| Time-bound work log: what you did, what you learned, what's next | `sessions/` | `YYYY-MM-DD-HHMM-<slug>.md` |
| Repeatable workflow (how-to) | `processes/` | `<slug>.md` |
| Per-machine auto-curated rule | `memory/` (machine layer) | auto-managed |
| Integration guide (cross-project API contract) | `guides/` | `<slug>.md` |
| What the next session must carry on: left to do, do not touch, unverified, next command | `handoffs/` | `YYYY-MM-DD-HHMM-<slug>.md` |
| A problem found while doing something else, to fix or drop in a later session | `reports/` | `YYYY-MM-DD-HHMM-<slug>.md` |

**Where a problem goes.** A problem inside the current plan's scope stays in that plan's `## Open &
deferred` section. `reports/` holds only a problem outside the scope of the work that found it, and
`vault/defect-ledger.md` holds a defect this repo has already repaired, with whether it came back.

**Handoff or session:** a handoff states what is still true and is read before the next session
starts; a session capture states what happened and is read when someone asks why. A session that
finished its work writes only the capture.

**Session or feature:** a session captures *this work*; a feature captures *the topic*. One piece of work
often produces both. Four folders are easy to confuse:

- **`indications/`** — intra-project: patterns, standards and instructions for working on this repo
  ("controllers stay thin", "migrations are reversible"). Every `/v-work` run reads it early; capture
  grows it (§7b).
- **`guides/`** — cross-project: the contract one repo publishes so others can build against it. Written
  by `/v-guide`.
- **`features/`** — subject-matter: what a domain does, its scope, contracts, coupling and gotchas.
- **`requirements/`** — the plan-time **spec** `/v-pm` writes: business rules `REQ-NN` with acceptance
  criteria and a glossary, **aspirational by design** and written before the code. `features/` is its
  *established* counterpart, carrying each `REQ-NN` once the work ships. Never collapse the two.

---

## 7. Duplicate avoidance protocol

Run this before writing any new document. `/v-work` and `/v-capture` run it for you; run it by hand for a
one-off write.

1. **Extract keywords**: 3 to 6 short keywords from the intended title or topic.
2. **Grep the vault**:
   ```bash
   for kw in <keywords>; do
     grep -ril "$kw" <project-vault>/{decisions,features,indications,sessions,processes,architecture} 2>/dev/null
   done | sort -u
   ```
3. **Check indexes**: `_feature-index.md`, `decisions/_inventory.md`, `_moc.md`, for a slug or topic match.
4. **Apply the rule**: when an existing document covers more than 60% of the topic, update it.
5. **Naming guards**:
   - ADRs take the next free sequential number from `_inventory.md`.
   - Features in a master domain set keep the project's `NN-` prefix.
   - Sessions are always `YYYY-MM-DD-HHMM-<slug>.md`, slug at most 6 words, kebab-case.
   - No two documents share a slug across folders.

A document missing from the grep means the indexes were not updated. Fix that first.

---

## 7b. Growing `indications/` (working rules)

Capture promotes indications ADR-style, aimed at how-we-work statements rather than decisions.
`behaviour.capture_indications` gates it and defaults to on.

1. **Scan** the session for convention-shaped phrasing: `convention:`, `pattern:`, `rule:`, `standard`,
   `always <verb>`, `never <verb>`, `we use .* for`, `prefer .* over`, `the .* way is`, and
   testing-approach statements.
2. **Present** each match as a one-line candidate; you promote the ones worth keeping.
3. **Write** each promoted candidate to `indications/<slug>.md` from `indication.md`, and append a row to
   `indications/_index.md`.

---

## 8. Cross-linking

- Use relative Obsidian wikilinks: `[[../features/foo]]`, never absolute URLs.
- Back-link every new document from at least one index: `_moc.md`, `_feature-index.md`, or
  `decisions/_inventory.md`.
- Sessions carry a `Refs` section listing every wikilink to related ADRs, features, and prior sessions.
- ADRs link to the features they affect, in a `Cross-repo impact` or `Affects` section.
- Nothing maintains bidirectional links for you. Add the reverse yourself when it carries weight.

---

## 9. Keeping the vault current

Check this after `/v-work` finishes, or when you tidy by hand:

- [ ] New feature/process doc → linked from `_moc.md`?
- [ ] Feature touched → dossier created or updated per the gate (§6 / capture), `_feature-index.md` reconciled?
- [ ] New ADR → appended to `decisions/_inventory.md`?
- [ ] New working rule/pattern surfaced → promoted to `indications/` + `_index.md`?
- [ ] New tag used → registered in `_tags.md`?
- [ ] Stub upgraded → frontmatter `status: stub` removed?
- [ ] Session has its `Refs` section populated?

Weekly, or once per milestone: list stubs with `grep -rl "status: stub"` and either promote or delete the
old ones, then spot-check `_moc.md` for broken wikilinks in Obsidian's graph view.

---

## 10. Required tools

Vault commands need no optional tool. The floor under every command is grep over the vault markdown and
grep, Glob and Read over source. Serena is the one optional tool, and only `setup.sh --full` installs it
(see [INSTALL.md](INSTALL.md)).

| Tool | Purpose | Install |
|------|---------|---------|
| **Serena** | Symbol-aware code navigation and refactoring. MCP: `activate_project`, `find_symbol`, `rename`, `replace_symbol_body`. | `setup.sh --full` |

**Which tool to reach for, and in what order, lives in [`tool-playbook.md`](tool-playbook.md)** — cost
hierarchy, health checks, fallbacks, and a worked example per tool.

---

## 11. Commands reference

Commands arrive either as a Claude Code plugin (`/plugin marketplace add karoldabro/vault`, then
`/plugin install vault@kdabro-vault`) or from `$VAULT_FRAMEWORK_PATH/install.sh`, which symlinks
`commands/` into `~/.claude/commands/`, `output-styles/` into `~/.claude/output-styles/` and
`skills/` into `~/.claude/skills/`. The plugin install loads `skills/` from the plugin root. Pick one
mode; running both installs every command twice. All commands assume the tools in §10.

**How every command writes to you:** `commands/_shared/communication.md`, bound at the top of each
command and each step file owning a `## Required output` block. `output-styles/director.md` applies the
same rules to every Claude Code session, opt-in through `/config` → Output style → *director*. An output
style never reaches a spawned subagent, so `v-team/steps/03-propose-loop.md` §(e).7 caps subagent text
instead. Decision record: [[ADR-018-decision-communication-contract]] in `vault/decisions/`.

| Command | Purpose | Key tools |
|---------|---------|-----------|
| `/v-setup` | Install or repair the machine-level stack — prerequisites, `~/vault/_global/`, optional tools. Wraps `setup.sh`, shows what it will run, asks first. `--doctor` checks without changing anything. | — |
| `/v-init` | Bootstrap a project vault for the current repo: creates the vault (global, or in-repo with `--in-repo`), writes `VAULT.md`, scaffolds folders + indexes, wires CLAUDE.md. | git |
| `/v-work` | Vault-aware dev lifecycle: load context → propose (with the duplicate check) → approval → execute → commit + capture. | vault grep, Serena (optional), Edit |
| `/v-team` | Persona-critique lifecycle for big or high-stakes work. Reuses v-work steps 01/02/05; PROPOSE + EXECUTE run panel loops where project-specific critics (from `VAULT.md` `project_type`/`personas`, then stack auto-detect; defined in `personas/`) review plan + diff, propose fixes + tests, and loop to convergence. | Agent panel, vault grep, Serena (optional), Edit |
| `/v-ask` | Read-only, vault-aware Q&A. Loads context cheapest-first; no edits, no gate, no capture. Hands off when the answer implies a change. | vault grep, Serena (optional), Grep |
| `/v-do` | Small low-risk change, no approval gate. Orient → execute → self-review; capture off by default. Escalates to `/v-work` above ~5 files, `/v-team` for architecture, schema, auth, billing or cross-repo. | vault grep, Serena (optional), Edit |
| `/v-loop` | Autonomous campaign engine against a real system. Picks an adapter, refuses without an arena the operator names and a restore command it runs at intake, takes every decision in one exchange, then enumerates a backlog and works each case until every one is terminal or a cap stops it (§11.1). | Agent fan-out, whatever the adapter's verifier is |
| `/v-method` | Designs the method for one heavy task and runs no stage. Refuses without a written problem statement, an observable criterion, or when the task fits one rung of the ladder. Routes on checkable task properties (`commands/v-method/routing.md`), asks which of budget and criteria is fixed, then writes a method file whose every stage carries a command, seats, tools, exit evidence and a kill criterion naming the field its verdict is read from (§11.2). | `bin/gate.sh verdict --run`, the stage commands themselves |
| `/v-handoff` | Write what the next session carries on, into `handoffs/`: what is left, what not to touch, what is unverified, and the exact next command. `resume` reads the newest open one back, follows its `continues` chain, and marks it resumed; `list` shows them. Refuses when nothing is left to do, and names `/v-capture` instead. | `bin/doc-lint.sh` |
| `/v-report` | File a problem found during other work into `reports/`: what is wrong, which files, the consequence, the cause, how to see it, the repair and what closes it. `list` orders by severity; `close` marks it fixed or rejected. Only for a problem outside the scope of the work that found it. | `bin/doc-lint.sh` |
| `/v-capture` | Capture this session as `sessions/*.md`. Runs the duplicate check, updates indexes, extracts ADR candidates, cross-links Refs. | vault grep |
| `/v-link` | Declare two projects coupled, so context loading sweeps both. Updates `~/vault/_global/coupled-groups.md`. | — |
| `/v-guide` | Generate a cross-project integration guide (API contract, data structures, enums, data flow) from a feature. | vault grep, Serena (optional), Grep |
| `/v-reconcile` | Bring a document up to `_shared/document-standard.md`: split the record out to a sidecar, rewrite, then prove with `doc-lint --compare` that no constraint was dropped. Approval-gated per file. | vault grep, `bin/doc-lint.sh` |
| `/v-pm` | Read-only feature planning across one or many repos: refuses without operator success criteria, runs a parallel planning-reviewer panel, and writes a plan split into sessions with briefs and run lines (§13). | Agent |
| `/v-plan-test` | Tests a plan for a system its owner operates, before it is built. `init` writes `<vault>/plan-test.toml` and a run folder; `game` walks the owner's flows, failures and operations; `scenarios` writes a persona and scenarios from real work; `round` runs blind finders and method agents (model checking, STPA, FMEA, key assumptions, red team), estimates remaining majors by capture-recapture and publishes a review page; `answers` applies the owner's answers. Prompts are templates in `prompts/plan-test/` filled from config (ADR-036). | Agent, `bin/plan-test.sh` |

`attic/` holds `/v-migrate`, whose one-shot migration finished; `bin/vault-migrate.sh` still works.

---

## 11b. Framework plugins

A separate repository extends this framework at two points: `init` scaffolds a repo's files during
`bin/vault-init.sh`, and `dod-keys` declares `VAULT.md` keys `bin/gate.sh config` then requires — only
in repos whose flat `plugins:` scalar names that plugin. Commands and hooks need no point; ship them
in the plugin's own `.claude-plugin/plugin.json`. Install with `/v-plugin <repo>` — `owner/repo`, a URL, a path, or a name this
marketplace lists; it clones, shows what it will trust, and asks (`list`, `doctor`, `remove`). Nothing is scanned for: you name every path, and registering a plugin
trusts every future commit of that repository. Write one from `templates/plugin/`; contract in
`vault/architecture/plugin-extension-contract.md`.

## 12. Project-specific overrides

Two layers, checked in order:

1. **`<code-repo>/VAULT.md`** (§1.1) — structured config, machine-read on every command.
2. **`_moc.md` / `<project-vault>/conventions.md`** — prose conventions config cannot express: the
   feature numbering scheme, a sub-repo session prefix (`api-`, `app-`), whether `architecture/` or
   `business/` is used, and extra tags.

The framework assumes none of these. Read `VAULT.md`, then the project's conventions.

### 12.1 `/v-team` panel knobs (settable in `VAULT.md`)

| Knob | Default | Bounds | Governs |
|------|---------|--------|---------|
| `team_max_parallel_critics` | 3 (business packs 4) | hard max 5 | Critics per panel round (`personas/_resolution.md` §2, business selection §2.2) |
| `team_max_rounds` | 2 | hard ceiling | PROPOSE design-loop rounds (`v-team/steps/03-propose-loop.md`) |
| `team_max_review_rounds` | 2 | hard ceiling | EXECUTE code-review-loop rounds (`v-team/steps/04-execute-loop.md` §5.2) |
| `team_max_test_designers` | 5 | — | Test-design generators in PROPOSE sub-phase (f2) (`personas/_shared/testing/design/README.md`) |
| `team_max_test_rounds` | 3 | hard ceiling | EXECUTE testing-loop rounds (`commands/_shared/testing-loop.md` §6) |
| `team_max_test_writers` | 2 | hard max 3 | Test writers per testing round (`commands/_shared/testing-loop.md` §3) |

An unset knob takes the default. A cap hit with open blockers escalates to the user.

---


### 11.1 `/v-loop` campaigns

A campaign works a backlog against a system that already runs: enumerate, work a case, take a
verdict from a verifier, repair, verify again, stop at a cap. It is not a rung on the `/v-do` →
`/v-work` → `/v-team` ladder, and neither escalates into the other.

**The loop is the command; the task is an adapter.** Two ship — `adapters/test-and-repair.md` for a
feature already built and running, and `adapters/document-corpus.md` for rewriting a body of
documents until each passes the project's document check. Each fills six slots: unit of work,
backlog, actor, verifier, caps, stop rule. Contract for a third: `commands/v-loop/adapters.md`.

**It refuses on two facts, and each separately.** You name the **arena** in words — a copy of the
system you are willing to lose — and you give the **command that restores it**, which the session
runs at intake and proves by re-reading the arena. Neither is a judgement a session can talk itself
out of at hour four. `git checkout -- <path>` leaves every untracked file in place, so a restore
nobody has run is a guess.

Artifacts live in `<project-vault>/campaigns/YYYY-MM-DD-HHMM-<slug>/`:

| file | holds |
|------|-------|
| `STATE.md` | the resume point, the retest queue, cases never run, and `rounds_used` — the count that makes the round cap survive a usage limit |
| `ledger.jsonl` | one append-only JSON line per case; last line per id wins, so a session killed mid-write loses one line rather than the campaign |
| `results/<case-id>.md` | one per run, ending `VERDICT: PASS \| FAIL \| BLOCKED`. **Gitignored** — this is evidence captured from real data at real volume |
| `defects.md` | one row per defect and its fix, sharing the `vault/defect-ledger.md` columns so `bin/gate.sh recurrence` grades it. The `test` column keeps that literal name whatever the adapter calls its check |
| `AGENT-BRIEF.md` | every trap the campaign has already paid for, plus the recipe for the shape most cases share; each agent reads it first |

`/v-loop` appends `campaigns/*/results/` to the project vault's `.gitignore` when it is absent,
because `templates/vault.gitignore` is copied only at init.

Caps: `loop_max_rounds` (3) and `max_fix_attempts` (3), both settable in the intake exchange. A cap
hit stops the loop and reports; it never continues past one.

Two shapes. One session when the backlog fits a usage window. A host timer firing a fresh session
per batch when it does not — and `/v-loop` builds that runner and hands you the commands rather than
installing it, because the permission classifier refuses `crontab` edits and refuses to spawn
`claude -p` from Bash.

**A case is done when the verifier passes and when the work the verifier cannot see is finished.**
A verifier reads what it reads: `bin/doc-lint.sh` never sees frontmatter, so a document defect there
produces no finding. Each such clause of the definition of done names the written rule it cites, and
that also binds enumeration — a backlog built from the verifier alone answers how much the tool can
see, not how much work there is.

**Who verifies depends on what the verifier is.** A command may be re-run by the agent that did the
work, with the orchestrator re-running it too and the two agreeing. A model always verifies in a
separate spawn, because a model grading its own work skews positive.

Rules binding every campaign agent whatever the adapter: `commands/v-loop/campaign-rules.md`. Device
adapter for a testing campaign: `prompts/on-device-e2e-campaign.md`. Decisions:
[[ADR-030-task-agnostic-campaign-engine]], and [[ADR-027-autonomous-test-fix-loop]] for the rules it
still owns. Worked example: `vault/campaigns/2026-09-15-0933-doc-corpus/`.

### 11.2 `/v-method` method files

`/v-method` answers a different question from the ladder. The ladder says how much ceremony one
change deserves; this says which stages a heavy task needs at all. It writes the method and runs no
stage, because a command that both chose the method and executed it would grade its own choice.

**It refuses three ways**, each naming what is missing: no written problem statement saying who the
output is for, no criterion expressible as `WHEN <trigger> THE SYSTEM SHALL <observable>`, and a task
that fits one rung of `/v-ask` → `/v-do` → `/v-work` → `/v-team`.

**Intake has one question with no safe default**: is the budget fixed, or are the criteria? A fixed
budget varies the scope and a fixed set of criteria varies the time, so one task promises one of
them. The method file records which, and what the other one lost.

**Routing keys on checkable task properties**, fourteen rows in `commands/v-method/routing.md`, each
carrying its method, that method's artifact and its stopping rule. A task firing no property gets the
fixed localise-repair-validate pipeline, which is the baseline an agent architecture has to beat. The
routing is a heuristic — no validated instrument maps a task description to a process — so the method
file keeps every property answer, including the ones that did not fire, for a later session to score.

**Every stage row carries five filled fields**: the command that runs it, the seats with the
affordance each owns, the tools that prove it, the exit evidence as a path or a command, and the kill
criterion naming the exact file and field its verdict is read from. Kill criteria are written before
the stage runs, and `bin/gate.sh verdict <plan> --run` produces each verdict rather than a model
judging it.

**The seam with `/v-pm`**: `/v-pm` owns what the product must do and splits it into sessions;
`/v-method` owns how to work on it and reads that session count without re-deriving it. A task whose
business logic is unclear runs `/v-pm` first. Stage rows stay coarser than session rows, and each
stage's own session does the work inside it.

Output template: `templates/method.md`, written to `_features/<feature>/method.md` in feature mode,
else `<project-vault>/plans/*.method.md`. No check reads a written method file yet, so the per-stage
field rules are prose — recorded in `vault/check-budget.md`. Decision:
[[ADR-029-methodology-command]].

---

## Session gates

`bin/gate.sh` refuses a session that cannot show its work. It runs at three points and a nonzero
exit stops the lifecycle rather than warning.

| when | subcommand | it refuses |
|---|---|---|
| ANALYZE, first thing | `config <repo>` | `VAULT.md` omits `dod_profile`, `test_command`, `lint_command` or `delivery_command`. `absent: <reason>` is legal; an omitted key is not |
| approval and close | `answers <plan>` | an answer the operator gave has no verdict, is broken, or is left out with no session that builds the rest |
| PROPOSE, before work items | `criteria <plan>` | no success criteria; a criterion whose check is not a committed executable; no criterion of `kind: delivery` |
| close, before staging | `all <plan> --phase close` | a criterion with no verdict, a declared identifier no code reads, a defect repair with no failing-before test |

**A criterion names a committed script, never a command typed into the plan.** `verdict --run`
executes it and writes the verdict and the captured output into the plan itself, so those two cells
are the only part a session never authors. Full contract: `vault/architecture/session-gates.md`.
Reasoning and the measurements behind it: `vault/decisions/ADR-026-mechanical-session-gates.md`.

`scripts/completion-hook.sh` blocks a turn end when a work item is marked done and its criterion has
no verdict. Turn it on with `install.sh --enable-gate`; silence it with `COMPLETION=off`.
`GATE=off` disables every check, whole-run only.

## 13. Cross-project feature workspaces (`/v-pm`)

`/v-pm` plans a feature read-only — in one repo or several — into a normalized `plan.md` split into
sessions, each with a brief and a run line. A multi-repo plan lives in `~/vault/_features/<feature>/`;
a single-repo plan in `<project-vault>/plans/<feature>/`. Each session runs through `/v-work` or
`/v-team`, whose Step 0 is `commands/_shared/feature-pickup.md`. The homes, layout, requirements
lifecycle, derived status, conversation protocol and latency contract are in
[docs/cross-project-workspaces.md](docs/cross-project-workspaces.md).

