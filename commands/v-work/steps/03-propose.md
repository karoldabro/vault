# Step 3 — PROPOSE

> Path note: `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` when that reads as an absolute path (plugin install), otherwise resolved per `vault-guide.md` §1.1.

> **Writing to the user:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/communication.md` first — it governs every user-facing line produced here (answer first, no jargon, options carry their consequences, report exceptions not normality).

> **Writing a document:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/document-standard.md` first — it governs every file written here (one file one question, current truth only, no process inside a contract document; `bin/doc-lint.sh` enforces it).

Two parts, **engineering first**: design the change (3a), then list the vault writes it produces
(3b). Design before implementing — do not write code in this step.

**Hooks:** honor carried `pre_propose` before designing / `post_propose` after (fires **before** the
approval gate) — loaded once at step 1 §1.4, never re-read `VAULT.md` (contract: vault-guide §1.1).

---

## 3a — Engineering design

### 3a.0a Understand & clarify (before designing)

Do not design until the task is unambiguous — jumping to a plan on a half-understood task is the most
expensive mistake in the lifecycle. Before §3a.1:

1. **State it back.** Write your understanding of the goal in your own words, plus the **assumptions**
   you are relying on (data shape, scope boundaries, who the user is, explicit non-goals).
2. **List open doubts.** Direction, technology/library choice, scope edges, data model, UX, backward-
   compat — anything the ANALYZE restatement + LOAD CONTEXT did not settle.
3. **Route each doubt:**
   - Answerable from vault / code / §3a.0b research → **answer it yourself**; don't ask.
   - One of its answers hits an owner topic → **ask the user** via `AskUserQuestion` and **wait for the
     answer** (batch all such questions into one call; lead each with a recommended option). Do not
     design, draft, or proceed past an unanswered owner question.
   - Every other doubt → decide it and record the default, as the owner-topic rule says.
4. **Record each answer** as soon as the plan file exists, in the operator's exact words, and build it as
   given: `$VAULT_FRAMEWORK_PATH/commands/_shared/owner-answers.md`.

#### The ask gate — decide *whether* to ask before deciding *how*

Ask only when an answer would hit an owner topic. The topics and the rule for settling every other
question are in `$VAULT_FRAMEWORK_PATH/commands/_shared/owner-topics.md`.
**If you cannot name the consequence of each option, you do not understand the choice well enough to
ask about it** — go find out, then ask or decide.

#### How to shape the question (full rules: `_shared/communication.md`)

- **One decision per question. Two to four options.** Never an open-ended prompt.
- **Every option states what the user gains and what they give up.** An option without its
  consequence is unanswerable — this is the single most common defect.
- **Recommended option first**, labelled as the recommendation.
- **Stem: two sentences maximum, no jargon, no section coordinates.** Long stems measurably degrade
  the answer. Never assume the user has read a file, a plan, or an earlier gate — gloss anything you
  reference, in the question itself.
- Options must be **mutually exclusive** and comparable on the same terms.

A badly framed question does not come back as "I don't know" — it comes back as a confident wrong
answer that is indistinguishable from a real decision. That is worse than not asking.

**An owner question halts the lifecycle** — the clarify gate **always waits** for the user. Doubts that
hit no owner topic never reach this gate; they were decided in step 3. Those recorded defaults are still
**flagged at the approval gate** so they can be corrected there.

### 3a.0b External research (ground the design; reduce hallucination)

Before committing to an approach, research how this problem is solved in the wild. **Your prior is
weaker than the accumulated experience of practitioners who already solved this** — treat your first
instinct as a hypothesis to test against the internet, not a conclusion.

**Gate — run for genuinely novel choices only:** a new library/tool/framework selection, a new
architecture or schema design, an unfamiliar problem domain, or an external integration this repo
hasn't done before. **Skip for:** work following established repo/vault patterns (most feature work
on a familiar stack), refactors, docs, formatting, mechanical renames — note the skip in one line.
If a novel choice surfaces mid-design after you skipped, run the gate then for that choice.

1. **Search** (`WebSearch` / `WebFetch`; for big or open questions spawn `deep-research`,
   `tool-evaluator`, or `trend-researcher`): the same/similar problem, common solutions and reference
   implementations, known pitfalls and anti-patterns, and the community-default library or tool.
2. **Take contradiction seriously.** If credible sources converge on a **different** tool or approach
   than your draft, that outweighs your instinct. Either **adopt it**, or record a **written reason**
   for keeping your approach (a constraint the sources don't know about). Silently ignoring a strong
   contradicting consensus is not allowed — surface the reconciliation at the approval gate.
3. **Cite.** Record the key sources (title + URL + one-line takeaway) so the design is auditable, not
   asserted.
4. **Fallback.** `WebSearch` unavailable → note it, proceed on vault + reasoning, and flag the design
   `research: unavailable` at the approval gate (weaker, not blocked). Full rules:
   `$VAULT_FRAMEWORK_PATH/tool-playbook.md` §7.

### 3a.1 Activate Serena + locate code (if code changes)

```
check_onboarding_performed() → activate_project()
list_memories()
```

Read Serena memories matching the Step-1 keywords (project-specific *code* conventions). Vault
guidelines from `features/·processes/·architecture/` were already loaded in §2.3b — don't duplicate.

Locate relevant code by symbol, not whole file — `get_symbols_overview()`, `find_symbol(...,
include_body=false)`, `find_referencing_symbols()`. Understand existing patterns before proposing:
how are similar classes/components structured, what base classes/traits/utilities are reused, what
naming conventions and test layouts apply. If Serena is installed but down, surface it and fall back
to Glob/Grep/LSP (don't silently read whole files). If Serena is not installed, use Glob/Grep and say
nothing. Playbook §4.

### 3a.2 Impact scope

Determine: files to create vs modify · tests affected · DB migrations / schema changes · queue jobs,
events, listeners involved · API docs to update · config changes · coupled projects (from §2.1)
affected.

### 3a.3 Assign agents — architecture first

Design at the right level before writing code. Spawn specialists whose domain matches the work;
architecture agents before implementation agents. Independent sections → spawn in one message so they
run concurrently; serialise only on hard dependencies (schema before service layer).

| Work type | Agent | When |
|-----------|-------|------|
| System/DB/service design | `system-architect` | First for any new module |
| API, backend logic, validation | `backend-architect` | Backend implementation |
| Components, state, layout | `frontend-developer` / `frontend-architect` | UI work |
| Mobile features | `mobile-app-builder` | iOS/Android/React Native |
| LLM / ML integration | `ai-engineer` | AI features |
| Auth, permissions, input handling | `security-engineer` | Security-sensitive surfaces |
| Profiling, bottlenecks | `performance-engineer` | Performance work |
| Large refactors, tech debt | `refactoring-expert` | Restructuring |
| Complex bug diagnosis | `root-cause-analyst` | Evidence-based investigation |
| Writing/fixing tests | `test-writer-fixer` | All test work (also Step 4) |
| Pre-commit review | `deploy-review-panel` | BIG scope, before COMMIT |

### 3a.3a Success criteria — the gate that must pass before work items exist

**Write the plan's `## Success criteria` table now, and run the gate on it. A nonzero exit stops
this step.** Planning cannot start against an unstated target: a plan with no criteria closes
against whatever it happened to produce.

```bash
$VAULT_FRAMEWORK_PATH/bin/gate.sh criteria <plan>
```

Each row says what must become true, and who can decide it. `how` is `command` (a shell command the
gate itself runs), `artifact` (a path and what must appear in it), or `observed` (a named procedure the operator follows).

**`observed` is legitimate.** Not every criterion is a command, and forcing one produces a check
that accepts the cases it should reject. It carries two extra things or the gate refuses it: what an
observer would see that makes it **fail**, and `no-command: <why no detector exists>`.

**One row must be `kind: delivery`** — a run of the real system through the path this change serves. Not
a fixture, not a unit test. This is the row that catches a component which passed its own tests and
was never wired into anything. A plan with nothing to run declares `no-runtime: <reason>` in
frontmatter instead, and says so at the approval gate.

Every criterion must be reachable from the work items that follow: §3a.4 fills each row's `covers`
cell with the criterion ids it advances.

### 3a.4 Implementation steps (dependency-ordered)

Numbered, ordered **schema/models → services/logic → controllers/routes → views/components → tests**.
Each step specifies: **File** (exact path), **Action** (class/method/logic summary), **Tool** (`Edit`,
`Write`, or a Serena symbol edit per `$VAULT_FRAMEWORK_PATH/tool-playbook.md` §4), **Pattern** (which existing pattern it follows, from 3a.1).

### 3a.5 Test plan

For each new/changed unit: **type** (unit = pure logic; feature/integration = endpoints, jobs, DB,
middleware; delivery = critical journeys), **scenarios** (happy path + edge cases + error paths + data
integrity), **file location** (project's test conventions).

Build the list of existing tests of the touched files and write each case as a row of the plan's
`## Test backlog`, as `$VAULT_FRAMEWORK_PATH/commands/_shared/testing-loop.md` §2 "Before a test is added"
says: a new test, new cases of an existing table, or `covered by` an existing test. (`/v-team` names only
types, scenarios and locations here; its `(f2)` builds the list and writes the rows.)

Two design moves keep this off the happy path (the heavyweight generative version is `/v-team`'s PROPOSE
`(f2)` fan-out — here it is a checklist):
- **Variant/type-dependent logic → a decision table.** When behaviour or required params change by a
  type/variant/flag (e.g. `post.type` = text|poll|link), enumerate the conditions × values and write one
  case per rule in the table of one test, not just the default path.
- **Name the fault for each happy path.** For every pass-case, name one fault that would break it (bad
  input, missing precondition, partial failure) and add the negative/error case it reveals, unless an
  existing test covers it.

### 3a.6 Lite critic (single-pass, read-only — `/v-work` only)

One adversarial pass on the draft plan, **without** `/v-team`'s panel loop. This is the middle rung:
a second opinion should not require the full critic panel. (`/v-team` skips this section — its panel
loop replaces it.)

**Run when** the plan spans >2 files, carries open trade-offs or stated-default assumptions, or the
user asked for a second opinion. **Skip** (one-line note) for single-file or mechanical changes.

1. Spawn **exactly one read-only critic** (single `Agent` call): if a persona pack resolves
   (`personas/_resolution.md` §2), pick the single most relevant lens for this change; else a generic
   `Plan`/`Explore` agent with critic instructions. Envelope: draft plan + task restatement +
   LOAD-CONTEXT digest. Findings use `/v-team`'s schema (severity + `confirmed`/`advisory` grounding).
2. **Ask the four handoff questions, whichever lens you picked.** For everything this plan creates
   — a file, a field, a marker, a report, a prompt, a row on a choice surface — who asks for it, who
   writes it, who reads it, and what happens when it is absent or malformed. `/v-work` writes no plan
   artifact, so `bin/doc-lint.sh` never sees this work and the critic is the only thing that asks.
   An unanswerable end — a binding nothing requires, a report no seat must read — is a `confirmed`
   finding when the missing surface is shown. The plan's `## Artifact lifecycles` table is where the
   answers land, and `bin/doc-lint.sh` checks that they are there but not that they are true — that
   part is this critic's. Full lens: `personas/_shared/consumer.md`.
3. Apply `confirmed` BLOCKER/MAJOR recommendations to the plan; record everything else as open
   trade-offs for the approval gate. **One pass — never re-loop here.**
4. If the critique surfaces panel-worthy risk (architecture, schema, auth, billing, cross-repo
   contract), don't loop — say so and suggest escalating to `/v-team`.

---

## 3b — Vault writes

Run dedupe for each candidate vault file **before** listing it:

1. Extract slug + keywords.
2. Grep `decisions/`, `features/`, `sessions/`, `indications/`, `processes/`, `architecture/` for the
   slug and keywords.
3. Overlap with an existing doc `>60%` → mark `UPDATE existing` instead of `CREATE`.

Heavy dedupe-vs-recent-sessions and index reconciliation is handled at capture time by `/v-capture` —
here just name what will be written.

---

## Required output — two layers

The design is written **to the plan artifact**. Only the decision is written **to the user**. These
are different documents; do not print the artifact to the terminal.

### Layer 1 — to the user (≤15 lines, governed by `_shared/communication.md`)

```
Recommendation: [what you will do and why — ≤3 lines]
Impact: [N files created/modified · migrations · API changes · coupled projects affected]
Options: [small table on shared columns — each row states what it gains and what it costs.
          Drop any option that loses on every column. Recommended option first.]
Assumed: [the defaults the recommendation rests on — from §3a.0a]
Open: [unresolved trade-offs · anything you could not verify]
Ask: [one line]
```

**Omit any line with nothing to say** — no "skipped", no "not available", no "none", no "0 findings".

**The omit rule cuts good news, never warnings.** These are exceptions and are **always** surfaced, however
brief, even when everything else is dropped:
- `research: unavailable` (§3a.0b.4 — the design is weaker and the user must know);
- a stated safe-default assumption (§3a.0a — it is a guess the user can still correct);
- a skipped gate or step, and any tool that was down and fell back;
- any open blocker or unreconciled contradicting consensus (§3a.0b.2);
- for a plan with `session_of`, the master's goal line in the form of `commands/v-pm.md` Step 4.

**Never ask for approval without the `Impact` line.** Approving a change means authorizing that blast
radius; a summary that hides it converts the gate into a rubber stamp. Run
`$VAULT_FRAMEWORK_PATH/bin/deliver.sh <repo> --plan --record <plan>` and copy its `Impact:` line into
the `Impact` line: it pins the targets the close pushes to.

### Layer 2 — to the plan artifact (not printed)

Instantiate `$VAULT_FRAMEWORK_PATH/templates/plan.md` into
`<project-vault>/plans/YYYY-MM-DD-HHMM-<slug>.md`. `/v-work` runs no panel, so there is
**no trail sidecar** here — the lite critic's findings and dispositions go in the plan's own
`## Open & deferred`, and `process_record` stays empty. If `plans/` does not exist, create it (warn once; add
`add_folders: [plans]` to `VAULT.md` so it is recognised) — do not halt.

When Step 0 picked up a feature session, set `session_of: <absolute plan path>#<id>` in the plan's
frontmatter, and keep the success criteria Step 0 copied into `## Success criteria`. A relative path
into another vault does not resolve, so the path is always absolute. `/v-work` seats no goal reviewer:
when `bin/gate.sh goal <plan>` refuses because the master's goal tables are missing or incomplete, stop
and tell the operator to run `/v-pm reconcile <feature>` on the master to write them.

The artifact carries: research sources + takeaways · Serena memories read · lite-critic findings and
dispositions · work items (one row per exact file path) · `## Artifact lifecycles` · test plan (type
+ scenarios + location) · vault writes (CREATE/UPDATE per §3b dedupe, with match counts) · index
updates (`_moc.md` / `_feature-index.md` / `decisions/_inventory.md`).

Run `bin/doc-lint.sh <plan>` **and** `bin/gate.sh all <plan> --phase approve` before the approval
gate, and fix what either reports. doc-lint checks the document is well formed; the gate checks the
session did the work the document claims. Fix what they report. `PLAN2` fires when the
plan has work items and no `## Artifact lifecycles` table, which is the only mechanical check that
sees `/v-work` work at all — the lite critic in §3a.6 is optional and this is not.

**Then compare the plan with every answer.** When only refusals of `answers` are left, run
`bin/answers.sh new <plan>` and the final reviewer, as `$VAULT_FRAMEWORK_PATH/commands/_shared/owner-answers.md`
says, and run the gate again. Print every line of `bin/gate.sh answers <plan>` that starts with `- ` under
the decision, outside its 15 lines.

Name the plan path to the user in one line. They are never required to open it to decide.

Before marking complete, honor any carried `post_propose` hook (surface + apply). Mark PROPOSE
`completed`.
