---
description: Multi-agent persona-critique dev lifecycle. Drafts a plan, runs parallel project-specific critics (tool-grounded) that propose design fixes + tests, loops to convergence, then implements with a code-review panel loop.
argument-hint: [task description]
---

> **Framework root:** `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` whenever that reads as an absolute path (plugin install). Otherwise take it from the repo's `VAULT.md` `framework_path` key, then `~/vault/_global/config.md`, then the default `~/workspace/vault`. Every `$VAULT_FRAMEWORK_PATH/...` path below resolves under it.

> **Writing to the user:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/communication.md` first — it governs every user-facing line produced here (answer first, no jargon, options carry their consequences, report exceptions not normality).

> **Writing a document:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/document-standard.md` first — it governs every file written here (one file one question, current truth only, no process inside a contract document; `bin/doc-lint.sh` enforces it).

> **Spawning an agent:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/agent-conduct.md` first — it binds every agent spawned here (read the whole source before summarizing it, lead the report with what is unresolved, write artifacts before reporting them, every count carries its command).

# /v-team — persona-critique development lifecycle

Heavier sibling of `/v-work` for **BIG / high-stakes work**. Same vault-first lifecycle, but PROPOSE
and EXECUTE run **panel loops**: a set of project-specific persona critics review in parallel, each
through its own tool-grounded lens, proposing design fixes **and tests**; a synthesizer revises; the
panel re-runs until convergence. The same personas then review the implementation diff.

Thin dispatcher — each step is loaded on demand. Reuses `/v-work` steps 01/02/05 verbatim; only
PROPOSE and EXECUTE get looped variants. `/v-team` therefore **depends on `/v-work` being installed**
(both ship in the same framework repo).

**`/v-team` is the escalation, not the default.** Use `/v-work` for routine work — it has a single-pass
**lite critic** (`03-propose.md` §3a.6) when you want a second opinion, at a fraction of the cost. A
`/v-team` run spawns about **10 to 46 agents**: 2 to 5 test designers (`team_max_test_designers`), 3 to 5 code-review critics over up
to 2 rounds, up to 2 test writers and 3 testing reviewers over up to 3 rounds, 1 pruner of unneeded tests,
and up to 3 bug-return review rounds. Its token cost has not been re-measured at that size; before the testing loop existed, a
run cost about 2× a `/v-work` session and delivered the **same ~79% completion rate** (June–July 2026). Reach for it
only when a wrong design decision is **expensive to reverse** — architecture, schema, auth, billing,
cross-repo contracts — not because you want *a* second opinion.

---

## Tools — preferred, force when present (never gating)

Identical to `/v-work` — vault grep and Serena (when present) are the token-saving backbone; plus the **Agent** tool for the critic panel (parallel spawn). Canonical health-check +
fallback table and full rules: `$VAULT_FRAMEWORK_PATH/tool-playbook.md`. Persona resolution:
`$VAULT_FRAMEWORK_PATH/personas/_resolution.md`.

**Per-project hooks + tools.** A repo's `VAULT.md` can attach `hooks` (per-phase instructions) and
`tools` (task-tracker MCP guidance), read once at step 1 and carried through the run — `pre_/post_propose`
and `pre_/post_execute` fire at the panel-loop outer boundary (rounds non-hookable). Contract:
`$VAULT_FRAMEWORK_PATH/vault-guide.md` §1.1.

---

## On start: create task list

Use `TaskCreate` to add one task per step (below). Mark `in_progress` when starting, `completed` when
done — the list is the enforcement mechanism, do not skip a step. COMMIT + CAPTURE is `completed` only
after `/v-capture` has run.

1. ANALYZE
2. LOAD CONTEXT
3. PROPOSE (panel loop)
4. APPROVAL GATE
5. EXECUTE (implement, code-review loop, testing loop)
6. COMMIT + CAPTURE

**If the task names a feature session** — `<absolute plan path>#<id>`, or a `<feature>` with an
optional `S<n>` — **prepend a Step 0 — FEATURE PICKUP task** (below); otherwise skip it.

---

## Step 0 — FEATURE PICKUP (only when the task names a feature session)
Read `$VAULT_FRAMEWORK_PATH/commands/_shared/feature-pickup.md` and execute it **before Step 1**. It
resolves the `/v-pm` plan, refuses a session whose dependencies are not `done`, claims the row, loads
the brief as the task, picks up threads addressed to this repo, and runs the contracts-drift check. A
refusal there ends the session. No feature session named → skip Step 0 entirely.

## Step 1 — ANALYZE
Read `$VAULT_FRAMEWORK_PATH/commands/v-work/steps/01-analyze.md`, then execute. Its §1.1a runs
`bin/gate.sh config` and stops the session on a nonzero exit — do not skip past it.
**v-team addendum:** also Read `$VAULT_FRAMEWORK_PATH/personas/_resolution.md`, resolve the persona
pack, and **select the critics for this change** (§2 there). Append one line to the ANALYZE output:
`Personas: <pack> → [selected names]   (skipped: ...)`. Mark ANALYZE `completed`.

## Step 2 — LOAD CONTEXT
Read `$VAULT_FRAMEWORK_PATH/commands/v-work/steps/02-load-context.md`, then execute. Mark LOAD CONTEXT `completed`.

## Step 3 — PROPOSE (panel loop)
Read `$VAULT_FRAMEWORK_PATH/commands/v-team/steps/03-propose-loop.md`, then execute. The design panel converges
first, then sub-phase **(f2)** fans out the generative test-design group (`personas/_shared/testing/
design/`) to author the Test design dossier + Test backlog (test design is split out of solution
design). Mark PROPOSE `completed`.

## Step 4 — APPROVAL GATE

**Run the kill criterion first, before the decision is written:**

```bash
$VAULT_FRAMEWORK_PATH/bin/gate.sh coverage <plan>
```

Exit 1 means a success criterion has no work item aimed at it, so this session has no route to a
target the operator set. Set the plan's frontmatter `status: failed`, tell the operator which
criterion nothing reaches, and **stop there** — the approval gate has nothing to offer. Exit 2 means
the plan's tables were unreadable; stop as an error and say so, since an unreadable plan is a defect
in the document rather than a verdict on the work.

**Then check the architecture spec:** `$VAULT_FRAMEWORK_PATH/bin/gate.sh arch <plan>`. Exit 1 means the
spec is missing or breaks its contract: fix it, then present. Exit 2 means a file could not be read:
stop as an error. The check passes silently in a repo whose `VAULT.md` declares no `arch_profile`.

**Then check the master plan tables:** `$VAULT_FRAMEWORK_PATH/bin/gate.sh master <plan>`. Exit 1 means a dependency has no contract row, or a contract the session consumes has a producer that is not `done`: fix the table or finish the producer, then present. Exit 2 means a file could not be read: stop as an error. The check passes silently for an ordinary plan.

**Then check the goal:** `$VAULT_FRAMEWORK_PATH/bin/gate.sh goal <plan>`. For a master plan, or a plan
with `session_of`, exit 1 means a goal case has no owning session, the runtime estimate is over the
limit, or a `## Goal fit` field is missing: fix the master, then present. An older master without
`goal_fit: required` prints one note and passes. The decision prints the goal line in the form of
`commands/v-pm.md` Step 4.

**Then check the operator's answers:** `$VAULT_FRAMEWORK_PATH/bin/gate.sh answers <plan>`. Exit 1 names each
answer the plan skips or breaks: fix the plan, or ask the change question of
`$VAULT_FRAMEWORK_PATH/commands/_shared/owner-answers.md`. Exit 2 means a file could not be read: stop as an
error. Print every line that starts with `- ` under the decision, outside its 15 lines.

**Then check the human page:** `$VAULT_FRAMEWORK_PATH/bin/gate.sh human <plan>`. Exit 1 means the page
is missing, stale or not linked: run the `## Publish` routine of
`$VAULT_FRAMEWORK_PATH/commands/_shared/human-plan.md`, then re-run the gate. The decision you present
names the page link in one line.

A gate whose conditions are written after the evidence arrives is a rubber stamp. This one is
computed from the plan the operator is about to be shown.

**STOP. Present the decision. Do not proceed until the user explicitly approves.** Approval covers
the whole lifecycle **through capture** (Step 6).

**Present the decision, not the plan.** The converged plan and test backlog live in the artifact;
the critique trail lives in its sidecar. What the user reads is the **≤15-line** block from `03-propose-loop.md` §"Required
output — Layer 1": `Recommendation · Impact · Options · Assumed · Open · Ask`. Name the artifact path
in one line; never require opening it to decide.

**Always surface, in plain words** (these are exceptions, not status — they survive every cut):
- a capped convergence with open blockers — say "the reviewers ran out of rounds with N things still
  open", not `CONVERGENCE: capped`;
- any minority flag and any trade-off the synthesizer could not reconcile;
- the `(f2)` skip note when test design was skipped;
- any stated safe-default assumption, so it can still be corrected here.

**Never present an option without its consequence, and never ask for approval without the `Impact`
line** — approving authorizes everything it touches. The `Impact` line carries the `Impact:` line
that `03-propose-loop.md` §(g) printed.

- Approval ("looks good", "go", "yes", "approved") → set `status: approved` in the plan's frontmatter, then Step 5
- Feedback → record it (`commands/_shared/owner-answers.md`), revise the plan (re-loop if needed), run the final
  reviewer for that answer, present again
- Rejection ("no", "cancel") → end; mark remaining tasks `deleted`

## Step 5 — EXECUTE (three loops)
Read `$VAULT_FRAMEWORK_PATH/commands/v-team/steps/04-execute-loop.md`, then execute. It runs three loops with
separate owners: implement (production code and the static check), the code-review loop (design), and
the testing loop (`commands/_shared/testing-loop.md`). Mark EXECUTE `completed`.

## Step 6 — COMMIT + CAPTURE
Read `$VAULT_FRAMEWORK_PATH/commands/v-work/steps/05-commit-capture.md`, then execute.
**v-team addendum:** also stage/commit **every** artifact: `plans/<...>.md` (the plan) and its siblings
`plans/<...>.trail.md` (the process record), `plans/<...>.answers.md` and `plans/<...>.answers.tsv`.
The in-repo vault check of §5.1 (`bin/vault-unmerged.sh --pushed`) binds here too: the plan, its
trail and every note must sit on a pushed branch with an open pull request before capture ends.
Mark COMMIT + CAPTURE `completed` — only after `/v-capture` has run.

---

## Notes

- **Depends on `/v-work`.** Steps 01/02/05 resolve at `$VAULT_FRAMEWORK_PATH/commands/v-work/steps/...`.
  If that path is missing, the framework root resolved wrong — re-check it (header above) and re-install
  the plugin, or re-run `install.sh` for a symlink install.
- Critics are **read-only** and **tool-grounded**: a finding blocks convergence only when a concrete
  check confirms it; unconfirmed observations are `advisory` (recorded, never blocking).
- The loop **never stops on unanimous approval alone** — only on the round cap or no-new-blocking-
  findings (false-convergence guard). Caps are hard; a cap hit with open blockers escalates to the user.
- Never write source code in Step 2. Vault-first means no premature source reads.
- The v0 draft runs both PROPOSE front gates (§3a.0a **clarify** + §3a.0b **online research**) **before**
  the panel spawns — resolve direction and ground the approach first, so critics review a well-understood,
  research-backed plan. An unresearched design or an unsound assumption is a legitimate critic finding.
- If no persona pack resolves, `/v-team` degrades gracefully to `/v-work`-with-a-panel (see
  `personas/_resolution.md` §1, fallback item 4) — warn once, never halt.
- **Feature mode** (`/v-team <feature> [S<n>]` or `/v-team <plan>#<id>`): Step 0 connects the
  session to one session of a `/v-pm` plan. See `commands/_shared/feature-pickup.md` and
  `vault-guide.md` §13.
