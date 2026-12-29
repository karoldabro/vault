# Step 3 — PROPOSE (panel loop)

> Path note: `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` when that reads as an absolute path (plugin install), otherwise resolved per `vault-guide.md` §1.1.

> **Writing to the user:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/communication.md` first — it governs every user-facing line produced here (answer first, no jargon, options carry their consequences, report exceptions not normality).

> **Writing a document:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/document-standard.md` first — it governs every file written here (one file one question, current truth only, no process inside a contract document; `bin/doc-lint.sh` enforces it).

Draft a plan, then run a **panel → synthesize → re-loop** until it converges. Critics work in parallel,
each through its own tool-grounded lens, and share state **only via the revised plan** (no agent-to-
agent messaging — independence is what makes the panel worth its cost). Do not write source code here.

**Hooks.** `pre_propose` fires once before this loop starts and `post_propose` once after it converges
(before the approval gate) — the internal critic **rounds are non-hookable**. See `vault-guide.md` §1.1.

---

## (a) Draft plan v0

Read `$VAULT_FRAMEWORK_PATH/commands/v-work/steps/03-propose.md` and run **§3a (engineering design) only** —
Serena orientation, impact scope, dependency-ordered implementation steps, test plan. **Skip
§3a.3** (the panel replaces ad-hoc agent dispatch) and **§3a.6** (the panel replaces the lite critic),
and **defer §3b** (vault-write dedupe) until after convergence.

**Run both front gates while drafting v0 — before the panel spawns:** §3a.0a **clarify** (surface the
assumptions the draft rests on and ask any plan-changing questions via `AskUserQuestion` now — cheaper
to resolve direction before three critics review a misunderstood task) and §3a.0b **external research**
(cite how the wild solves this; reconcile any contradicting consensus). Record both in the plan artifact
so critics can see them — an **unresearched design** or an **unsound assumption** is a legitimate
finding for a critic to raise (grounded by the missing citation / the untested assumption).

Instantiate `$VAULT_FRAMEWORK_PATH/templates/plan.md` into
`<project-vault>/plans/YYYY-MM-DD-HHMM-<slug>.md` and `$VAULT_FRAMEWORK_PATH/templates/trail.md` into
the sibling `<same-slug>.trail.md`. **Two files, two classes.** The plan carries the current state of
the design and is rewritten in place each round — it never accumulates a `Round 0` section, a draft
marker or a revision log. The trail carries everything about how the design got there. If `plans/`
doesn't exist, create it (warn once; add `add_folders: [plans]` to `VAULT.md` so it's recognised) —
don't halt.

**Architecture spec.** When the repo's `VAULT.md` declares an `arch_profile` other than `none`, read
`$VAULT_FRAMEWORK_PATH/commands/_shared/architecture-spec.md` and that one profile's files, `<name>.tsv`
and `<name>.md`, found in the repo's own `arch-profiles/` first and then in
`$VAULT_FRAMEWORK_PATH/arch-profiles/`. Instantiate `<name>.md` into the
sibling `<same-slug>.arch.md`, and set `arch_spec: <same-slug>.arch.md` in the plan's frontmatter (the
file name only, no folder). Replace every placeholder in the spec. Fill the spec before any work item
exists: work items follow from the structure, not the other way round. With no `arch_profile`, write
no spec and leave `arch_spec` empty.

**Master plan.** When the scope splits into two or more sessions that each write their own plan file,
append both sections of `$VAULT_FRAMEWORK_PATH/templates/master-plan.md`, Sessions first, after `## Sequencing & dependencies`
and fill them: it owns the table rules. A feature that spans repos, or needs its split reviewed, is
planned by `/v-pm` instead. When the task names one session of a master plan, set
`session_of: <absolute master plan path>#<session id>` in the plan's frontmatter, taking the file and
id from the task or from Step 0 (`commands/_shared/feature-pickup.md`).

## (b) Load + select critics

Use the pack + selected critics resolved in the ANALYZE addendum (`personas/_resolution.md`). Read each
selected persona file once (shared base + pack overlay composed). The critic cap, the business packs' own
default, and the raise rule are in `personas/_resolution.md` §2.

**`_shared/consumer.md` holds a guaranteed seat on this panel** (`_resolution.md` §2). Every other
lens reviews the mechanism; this one asks whether the agent, command or operator receiving the plan
can produce one correct output from the exact text the plan hands it. Drop it only when the change
creates no handoff at all, and say so in the trail. A triggered lens raises the cap rather than being
dropped, by the raise rule of `personas/_resolution.md` §2.

**`planning/goal-fit` holds a seat on a plan with `goal_fit: required`, and on a plan whose `session_of`
master has it** (`_resolution.md` §2). It reviews the plan that holds the goal tables.

## (b2) Plan-time probes

Runs when the plan names an `arch_spec`. Read `$VAULT_FRAMEWORK_PATH/commands/_shared/plan-probes.md` and follow its order: run
`bin/probe-panel.sh run --stage plan`, save the block, run
`bin/plan-probes.sh budget --critics <n> --rounds <n> --block <block> --out <out>`, and act on the tier. Keep the notes it prints
for the approval block.

## (c) Parallel critic spawn

One message, **multiple `Agent` calls** — one per selected persona, spawned as its `base_agent`
(fallback: `Explore` with the persona block as prompt). Critics are **read-only**. Each critic envelope:

- the **current plan** (its present state, from the artifact — not a diff and not a round history);
- the **task restatement + keywords** (ANALYZE);
- the **LOAD-CONTEXT digest** — indications, ADRs, conventions, **and (feature mode) the feature's
  `requirements.md` — its business rules (`REQ-NN`) + `## Variant & state rules` tables + glossary** (so
  critics and the test-design fan-out reason from the product's business logic, not just code);
- its **persona block verbatim** (mandate · bound analyzer · rubric · checklist);
- (tier `full` or `block-only`) the **plan-time probe block** saved in §(b2); a critic cites a row as `check: probe <id> <file>:<line>`;
- (R ≥ 1) the **prior round's merged findings**, so it sees what changed and whether its concern was
  addressed.

Instruct each critic to **run its bound analyzer first** and cite real signals — the persona interprets
tool output, it does not replace it.

**The `consumer` critic's envelope carries one extra instruction:** name the riskiest handoff this
plan creates, write out the **literal text its receiver gets** — not a description of it — then
produce **one real output** from it: one shot, one walk answer, one parsed value, one row. That text
and that output go in the finding's `check` field; they are its grounding. A description of the
handoff is not a dry run and grounds nothing.

Also put `_shared/communication.md` in every critic envelope, scoped to the **free-text** fields
(`issue`, `recommendation`): one sentence, plain words, no restated context. The schema itself is
machine-read and unaffected — but these strings are what §(e).8 may surface to the user, and a
subagent inherits neither the output style nor the dispatcher's binding line.

## (d) Finding schema (each critic returns)

```
PERSONA: <name>
VERDICT: APPROVE | APPROVE_WITH_NITS | REQUEST_CHANGES | BLOCK
FINDINGS:
  - id: <persona>-<n>
    severity: BLOCKER | MAJOR | MINOR | NIT
    grounding: confirmed | advisory      # confirmed = a concrete check backs it
    check: <analyzer output / test / grep / static rule that confirms it — or "none">
    target: <plan step # / area>
    issue: <one sentence>
    recommendation: <concrete plan change>
PROPOSED_TESTS:
  - id: <persona>-t<n>
    kind: unit | feature | integration | e2e | widget | golden
    target: <behavior / endpoint / widget>
    intent: <regression it guards>
    priority: must | should | nice
NEW_SINCE_LAST_ROUND: [<ids>]            # empty in round 0
```

**Grounding rule:** a finding may be `BLOCKER`/`MAJOR` and force a plan change **only if
`grounding: confirmed`**. `advisory` findings are recorded and surfaced but **never block convergence**
(this is the defense against the false-positive trust cliff). Each critic caps `PROPOSED_TESTS` at ~3,
targeting its highest-severity findings.

## (e) Synthesize + revise (inline, main loop — de-biased)

The synthesizer is itself an LLM-judge, so neutralise its known biases:

1. **De-bias:** rank findings **blind to which persona raised them**; randomize finding order (position
   bias); penalize verbose-but-empty findings. `grounding` is **critic-owned**: the synthesizer may not
   re-grade a finding's grounding downward to alter its blocking status.
2. **Dedupe / cluster** across personas (same step flagged twice → one cluster).
3. **Resolve conflicts** by surfacing the trade-off **explicitly** in the plan (e.g. perf cache vs
   security freshness). Irreconcilable → escalate to the user at the approval gate; **never silently
   pick a side.**
4. **Revise the plan:** apply confirmed BLOCKER/MAJOR recommendations; record MINOR/NIT and advisory as
   "Open trade-offs / deferrals" with rationale. Bump to v(R+1).
5. **Demote `PROPOSED_TESTS` to advisory test hints.** Design critics review *design*, not written tests,
   so their `PROPOSED_TESTS` are **not** authoritative — write them to the
   **`## Advisory test hints`** section of the **trail sidecar**, never to the plan. The §(f2) test-design fan-out is the **sole authoritative writer** of
   the Test backlog and reconciles these hints into it. (The §(d) schema still emits
   `PROPOSED_TESTS`; only their consumption changes.)
6. **Append** round R to the **trail sidecar of the caller's plan** (`plans/<slug>.trail.md` for
   `/v-team`, `plan.trail.md` for `/v-pm`; `## Findings & dispositions`
   and `## Metrics`), never to the plan: each finding's disposition (applied / deferred / rejected +
   reason) plus new confirmed blockers, findings-delta, per-persona overlap, confirmed-vs-advisory
   counts, previously-confirmed findings dropped this round (sycophancy flag) and token cost. The
   plan itself is **rewritten to the new current state** — a superseded step is deleted, not struck
   through. A critic-assigned `grounding: confirmed` BLOCKER/MAJOR dispositioned anything other than
   **applied** surfaces at the approval gate as a **minority flag** — regardless of relabeling.
7. **Copy the goal block.** When `planning/goal-fit` sat, replace the `runtime estimate` and
   `failure paths` rows of `## Goal fit` with its `GOAL_FIT:` rows, and every `## Goal cases` row with
   its `GOAL_CASES:` rows, word for word, whatever their grounding. `bin/goal-trace.sh` and the
   operator at approval are the only checks on the counts. A
   `session_of` plan whose change edits master rows rewrites the master's tables the same way.
8. **Cap what reaches the user.** The trail is written **to the sidecar**; the panel's own
   output is the single largest block of text this command can put in front of the user, and the
   Claude Code output style does **not** reach spawned subagents — so this step is the only place it
   is controlled. To the user, surface **only**: confirmed findings that changed the plan, one plain
   line each; plus every item §(e).3, §(e).6 and §(f) mark as escalation, minority flag, or capped
   convergence. Everything else — approvals, nits, advisory findings, per-round metrics, token
   costs — goes to the artifact and is never printed. Critics' free-text `issue` and `recommendation`
   fields are **user-facing prose** when surfaced: rewrite them per `_shared/communication.md` rather
   than pasting the schema.

## (f) Convergence — stop on ANY

1. **Round cap** — `team_max_rounds` (default **2**). Hard ceiling.
2. **No-new-blocking-findings** — a full round adds **no new confirmed BLOCKER/MAJOR**
   (`NEW_SINCE_LAST_ROUND` is only advisory / MINOR / NIT).

**Unanimous approval is NOT a stop condition by itself.** Cap hit with open confirmed blockers → stop
and flag the plan `CONVERGENCE: capped with N open blockers` for the approval gate. **Never loop past
the cap.** (Observability note: if round 2 routinely yields no new confirmed blocker on your projects,
set `team_max_rounds: 1` and make round 2 opt-in for high-risk work.)

## (f2) Test-design fan-out (generation only)

After the *design* plan converges (f) and before finalise (g), design the tests as a **first-class
generative activity** — split out of solution design. This sub-phase performs **no confirmation**: it
**only generates** (all confirmation is post-impl in the EXECUTE §5.3 testing loop — the generators bind no analyzer and
never seat on the critique panel). It is the **sole authoritative writer** of the Test backlog.

**Gating — fail open.** Run `(f2)` by default for any diff touching endpoints/handlers/migrations/business
logic. **Skip only** pure refactor/docs/formatting diffs, with a one-line note surfaced at the approval
gate (the happy-path bias this counters must not gate its own activation).

1. **Build the list of existing tests** of the files the plan touches, as `commands/_shared/testing-loop.md` §2
   "Before a test is added" says. That section also holds the rule for every row below.
2. **Spawn the generators** (parallel, one message — reuse only the spawn-and-merge skeleton of (c)+(e),
   not the grounding-gate/de-bias prose). Select them from the generator table of
   `personas/_shared/testing/design/README.md`: [[business-logic-cartographer]] (decision-table /
   state-transition / variant rules — the post-`type` case) and [[boundary-property-explorer]] (BVA/EP +
   property invariants) on every `(f2)`, plus each generator whose trigger the change hits, capped by
   `team_max_test_designers` (default 5). Each
   envelope: the converged design plan + LOAD-CONTEXT digest (**incl. the feature's `requirements.md` in
   feature mode — the `## Variant & state rules` decision/state tables are `business-logic-cartographer`'s
   primary input**) + the **advisory test hints** (the demoted design-critic `PROPOSED_TESTS`, read from
   the trail sidecar — see §(e) item 5) + the **path of the list of existing tests** + its persona block.
   A generator proposes a case only when no existing test checks that behaviour. For a case that one
   does check, it returns `covered by <file> :: <test> [<case>]` instead.
3. **Merge dossiers with cross-generator dedup.** Collapse same-branch error/partition intents emitted by
   more than one generator into a single backlog row (horizontal decorrelation is by intent, not output).
   Cases that make the same call become one row, a test with a table, its cases named in `intent`. Then
   compare the rows as §2 of `testing-loop.md` says: with each other and the tests the plan orders, so that
   one fault has one row, and with the existing tests. Open the nearest one, read what it asserts, and check
   each `covered by` the same way.
4. **Write the Test design dossier** into the plan artifact (decision tables, fault hypotheses,
   metamorphic relations, property invariants) and **populate the Test backlog** from it.
   **Traceability (mandatory):** every dossier artifact maps to ≥1 backlog row, a new test or a row with the
   disposition `covered by`, and each case that a dossier table names stands by name in a row, or beside the
   quoted words of the plan that order it. Generator entries are `advisory` until a bound critic confirms them
   in EXECUTE (routing table: `design/README.md`). **In
   feature mode, a backlog row grounded in a `requirements.md` rule echoes its `REQ-NN` in the `source`
   column** — this is the spec→backlog half of the id chain (the dossier half is written at capture,
   `04-execute-loop.md` §5.4a).

## (g) Finalise

Mark the plan `status: proposed` and set `process_record` to the sidecar filename. Run
`$VAULT_FRAMEWORK_PATH/bin/deliver.sh <repo> --plan --record <plan>`, which pins the delivery targets in
the plan's frontmatter. **`rounds` and
`convergence` are process state and live in the sidecar, not in the plan's frontmatter.** Then run
v-work `03-propose.md` **§3b dedupe** for the plan artifact and any implied feature/ADR docs, and run
`bin/doc-lint.sh <plan>` — a finding here means the plan is carrying something that belongs in the
sidecar. Fix it before the approval gate. Then run `$VAULT_FRAMEWORK_PATH/bin/gate.sh arch <plan>`:
exit 1 means the spec breaks its contract or the plan names no spec in a profiled repo, so fix it
now; exit 2 means a file could not be read, so stop and say so. Step 4 runs the same check again.
Then run `$VAULT_FRAMEWORK_PATH/bin/gate.sh master <plan>`. It is silent for an ordinary plan. For a
master plan, exit 1 names each defect, such as a dependency that lacks a contract row. For a plan with `session_of`, exit 1
names each contract whose producer is not `done`. Fix the tables or finish the producer first, and read
exit 2 as a file that could not be read. Then run `$VAULT_FRAMEWORK_PATH/bin/gate.sh goal <plan>`: exit 1
names an unowned goal case, a runtime estimate over the limit, or a missing `## Goal fit` field.

When step (b2) ran, run `$VAULT_FRAMEWORK_PATH/bin/plan-probes.sh verify <out>`, adding `<out>/auditor-<id>.tsv` for every auditor of `commands/_shared/plan-probes.md`'s `## Auditors` table that ran. Exit 1 prints `open:` rows: fix the spec and repeat step (b2), or list each row in the `Open` field so the operator can accept it. Exit 2 means step (b2) did not run.

**Compare the plan with every answer**, when the checks above ask for no further edit. Run
`$VAULT_FRAMEWORK_PATH/bin/answers.sh new <plan>` and the final reviewer, as
`$VAULT_FRAMEWORK_PATH/commands/_shared/owner-answers.md` says. A plan without questions needs it too, because
another plan may hand answers to it.

**Human page.** Run the `## Publish` routine of `$VAULT_FRAMEWORK_PATH/commands/_shared/human-plan.md`
on the plan, so the operator opens a link instead of a file. Exit 1 from its gate means the page or the link is wrong, so fix it now. A later edit to the
plan or the spec makes the page stale, so run the routine again before the approval gate.

---

## Required output — two layers

The converged plan and the test backlog are written **to the plan artifact**, the critique trail to
its **sidecar**. Only the decision is written **to the user**. Do not print either file to the
terminal.

### Layer 1 — to the user (≤15 lines, governed by `_shared/communication.md`)

Same shape as v-work `03-propose.md` — `Recommendation · Impact · Options · Assumed · Open · Ask` —
with the same omit-when-empty rule and the same **cuts good news, never warnings** carve-out.

Panel-specific rules for this layer:

- **Translate, never transcribe.** The user gets outcomes in plain words, not the panel's vocabulary.
  Never print `BLOCKER`, `MAJOR`, `advisory`, `grounding`, `persona`, `convergence`, `rounds`,
  `dedupe`, `fan-out` or `disposition` to the user. Say "must fix before this ships", "worth fixing",
  "verified", "a judgement call", "reviewer" — or describe the outcome and drop the term.
- **These always surface** (they are exceptions, not status): `CONVERGENCE: capped with N open
  blockers` — stated plainly, e.g. "the reviewers ran out of rounds with N things still open"; any
  **minority flag** (§(e) item 6); any irreconcilable trade-off the synthesizer escalated (§(e) item
  3); the goal line of `commands/v-pm.md` Step 4 for a master or `session_of` plan; and the `(f2)` skip note (§f2 gating) when test design was skipped, and the `note:` and `open:` lines of the plan-time stage (§(b2)), each in plain words in the `Open` field.
- **Say the reviewing happened; do not narrate it.** One line at most — how many reviewers, whether
  anything is still open. Never a round-by-round account.

### Layer 2 — to the plan artifact (not printed)

`plans/YYYY-MM-DD-HHMM-<slug>.md` — the converged plan: work items one row per **exact file path**
(never "the resources"), decisions, verified state, open work, research sources + takeaways, Test
design dossier, proposed test backlog, vault writes per §3b dedupe.

`plans/YYYY-MM-DD-HHMM-<slug>.trail.md` — the critique trail, per-round metrics, rejected
alternatives, and research that did not survive into the plan.

Name the plan path to the user in one line. Never require them to open it to decide. Do not name the
sidecar unless they ask why something was decided.

Mark PROPOSE `completed`, then proceed to the APPROVAL GATE.
