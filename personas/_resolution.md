# Persona resolution & critic selection

How `/v-team` decides **which persona pack** to load and **which critics** to spawn for a change. Read
in the ANALYZE addendum (after `01-analyze.md`), so the result is recorded before the propose loop.

---

## 1. Resolve the pack (first hit wins)

1. **`VAULT.md` `personas.use`** — explicit pack name **or list** (`use: [sales, marketing]`) → load
   each `$VAULT_FRAMEWORK_PATH/personas/<name>.md`. A list seats multiple packs for a multi-domain
   project; the **first entry is the primary pack** — its architect takes the single architect seat
   (§2.2). **Dev and business packs must not mix in one list** — a repo that is both runs separate
   sessions per deliverable type (dev §2 and business §2.2 selection have different caps and
   default-ins; no cross-regime precedence is defined, by design).
2. **`VAULT.md` `personas` absent but `project_type` set** → load `personas/<project_type>.md`.
3. **Auto-detect** by repo-root marker (reuse `01-analyze.md` §1.3 stack detection):
   - `composer.json` (+ Laravel deps) → `api-laravel`
   - `nuxt.config.{ts,js}` → `nuxt`
   - `pubspec.yaml` → `flutter`
   - else `package.json` framework deps as a tiebreak.
   Non-dev packs (`marketing`, `sales`, `seo`, `support`, `business`, `startup-eval`) have **no repo
   marker** — they resolve only via `personas.use` / `project_type` (opt-in by design).
4. **Fallback** — nothing resolves → warn once and fall back to v-work's single-shot agent dispatch
   (`03-propose.md` §3a.3) + `deploy-review-panel` at review time. `/v-team` then behaves like
   `/v-work`-with-a-panel rather than failing. **Never halt** (tool-playbook ethos).

Then compose the pack: load each `use_shared` persona from `personas/_shared/<id>.md` — an id may be
**group-qualified** `<group>/<id>`, resolving to `_shared/<group>/<id>.md` (e.g. `business/data-evidence`
→ `_shared/business/data-evidence.md`) — apply the pack's overlay (analyzer + extra checklist), and load
the stack-local personas. Apply `VAULT.md` `personas.add` (merge repo-relative custom persona files) and
`personas.skip` (drop by `id`). Under multi-pack seating a shared critic (skeptic, business/data-evidence)
loads **once**; its effective overlay is the **union** of the seated packs' bindings, each binding running
against its own pack's deliverable surface — never a silent single-pick.

---

## 2. Select critics for THIS change

More personas ≠ more signal (correlated critics collapse to ~2 effective votes). Select the **most
relevant, decorrelated** set, capped by `team_max_parallel_critics` (default 3, hard max 5; **business
packs default 4** — see §2.2). `/v-cr` uses none of this section, §2.1 or the cap: it seats by §2.4.

- **Architect persona(s): always in** — they own structure and reuse.
- **`consumer`: always in on the PROPOSE panel** — plan critique only, never a relevance pick and
  never dropped by the cap (`_shared/consumer.md`). It owns the one question the mechanism lenses do
  not: can the agent, command or operator on the receiving end produce one correct output from the
  exact text this plan hands it. It takes the seat `correctness` would take, which the next bullet
  already makes optional for plan critique. Drop it only when the change creates no handoff at all —
  no new artifact, field, marker, report, prompt or choice-surface row — and note the drop in the trail.
- **`planning/goal-fit`: always in on the PROPOSE panel of a plan with `goal_fit: required`, or a plan
  whose `session_of` master has it** (`_shared/planning/goal-fit.md`). It reviews the plan that holds
  the goal tables. It raises
  `team_max_parallel_critics` by one and is never dropped; at the hard max of 5 it takes the seat of
  the lowest-priority triggered lens, recorded in the trail.
- **`correctness` (bug-hunter): default-in for diff review** — `/v-team`'s code-review loop
  reviews *existing code's behaviour*, where logic/edge/null/race bugs are the highest-value findings
  (`_shared/correctness.md`). For pure plan critique (no diff yet) it is optional. Decorrelated from
  `skeptic` (assumptions) and `quality` (cleanliness) — see that file's Output note.
- **Diff review seats architect, `quality` and `correctness` by default** (`/v-team` §5.2 code-review
  loop) — the senior-developer panel: reuse, simpler solutions, packages and patterns
  (`quality`), logic against the business rule (`correctness`), structure (architect). Under `/v-team`
  every lens reads the static output and judges only what no tool reports
  (`commands/_shared/critic-panel.md` §(a) Static output).
- **Add the 1–2 lenses the change most implicates** — derive from the Step-1 keywords / impact scope:
  auth·tenant·permission·upload → `security`; query·index·list·job·report → `performance`;
  refactor·duplication·new-module → `quality`; contract·endpoint·filter·response → integration architect.
  On a PROPOSE panel only, a pack whose `use_shared` lists `planning/agent-systems` seats it when the
  §2.3 agent-systems condition holds.
- **`skeptic`: add only on high-risk changes** — auth, billing/payments, migrations, multi-tenant
  boundaries, deletion/data-loss paths, or anything touching a coupled-repo contract.
- If selection would exceed the cap, keep architect + the highest-relevance lenses; note the dropped
  ones in the critique trail (no silent truncation). **Never drop architect, `consumer`, or the lens
  the change's own keywords triggered.** The one raise rule: each lens a trigger adds beyond the default
  seats (architect + `consumer` on a plan panel; architect + `quality` + `correctness` on diff review)
  raises `team_max_parallel_critics` by one for that run, up to the hard max of 5, recorded in the
  trail — dropping a triggered `security` lens on an auth change to fit a cap is the worse trade.

Record the outcome in the ANALYZE output — multi-pack seating joins pack names with `+`:
```
Personas: <pack> → [Software Architect, security, performance]   (skipped: quality, skeptic)
Personas: sales+marketing → [Deal Strategist, Outreach & Sequencing, data-evidence, skeptic]   (skipped: ...)
```

### 2.1 Testing-critic group (test-touching changes)
When the change **adds or modifies test files** — path globs `*test*`, `*spec*`, `tests/`, `__tests__/`,
`*.test.*`, `*_test.*` (stack-appropriate) — or the task itself is test-writing, select critics from the
**testing group** at `personas/_shared/testing/` (loader resolves `_shared/testing/<id>.md`, not the flat
`_shared/`). The same cap applies (`team_max_parallel_critics`, default 3).

- **Default pick:** `test-behaviorist` + `assertion-auditor` + the one lens the diff most implicates —
  collaborators/mocks → `test-double-critic`; stateful/async/time → `flakiness-sentinel`; new branches →
  `edge-case-hunter`; new or failing harness/framework code → `test-harness-critic`.
- **`test-behaviorist` keeps its seat in every testing loop**, whatever else the cap drops: no other lens
  looks for tests that are not needed.
- **Drop `test-double-critic`** if its mandatory mock-density metric can't be produced on the stack
  (grounding rule — a metric-less double-critic is advisory-only, so it doesn't earn a panel seat).
- Mixed diffs (production + test code): keep the production-code critics for the source change and add
  **one** testing critic for the test change, `test-behaviorist`, still within the cap; note the trade-off
  in the trail.
- **The testing group replaces the mechanism lenses, never the `consumer` seat.** On a PROPOSE panel
  for test-writing work the seat still holds: the test plan is itself a handoff to the session that
  writes the tests, and a backlog row naming no exact target path is a blank nobody fills.
- See `personas/_shared/testing/README.md` for the lens table, decorrelation boundaries, and per-stack
  analyzer overlays.

#### 2.1a Test-design generators (PROPOSE) + the system-domain-expert seat (EXECUTE)
- **Generators** (`personas/_shared/testing/design/`) are **not critics** and are **never selected into a
  panel**. They fan out in the PROPOSE sub-phase `(f2)` to author the test plan; see that group's
  `README.md` for the generator↔critic contract.
- **`system-domain-expert`** is a critic seat for the EXECUTE testing loop, grounded in the repo's own
  `indications/`+`features/` rules. **Seat it whenever the PROPOSE `(f2)` fan-out ran** (i.e. a business-
  logic-touching change) — **regardless of the test-file glob above**, because new untested business logic
  has no test files in the diff at selection time yet is exactly the case this seat exists to catch. It is
  a **priority pick** within the cap for business-logic-heavy changes (variant/type params, state
  machines, billing/permission rules).

### 2.2 Business-pack critic selection (non-dev packs)
For the business family (`marketing`, `sales`, `seo`, `support`, `business`, `startup-eval`), the dev
keyword table above doesn't apply. Business packs default `team_max_parallel_critics: 4`; multi-pack
seating (N≥2 packs) uses the hard max 5. **Seat priority order (deterministic):**

1. **Primary pack's architect** — ONE architect seat total, even multi-pack (the primary pack is the
   **first `personas.use` entry**; single definition, used only for this seat). Other seated packs'
   architects compete as ordinary relevance picks.
2. **Guaranteed domain lens** — family-wide ≥1, chosen by the trigger table below **across ALL seated
   packs** (it need not belong to the primary pack). Never dropped.
3. **`consumer`** — the deliverable's receiver. A proposal is read by a buyer, an SOP by the operator
   who runs it, a brief by the writer who fills it. Same guarantee and same drop condition as the dev
   panel (§2): dropped only when the deliverable hands nothing to anyone.
4. **`business/data-evidence`** — when the deliverable carries decision-driving numbers (spend,
   pricing, forecast, funnel, market size). Relevance-gated, not default-in.
5. **`skeptic`** — on high-stakes work (budget/spend commitment, pricing/positioning change,
   market-entry/launch bet, auto-send flows, legal exposure). For `startup-eval`, every go/no-go memo
   and sizing doc IS high-stakes → skeptic default-in there.
6. Remaining seats fill by relevance (other domain lenses, other packs' architects).

Over cap → drop from the bottom of this order (relevance extras first); **never** the guaranteed lens,
the primary architect, or `consumer`. Note drops in the critique trail (no silent truncation).

**Trigger table — one trigger selects ONE lens** (cross-pack double-votes are a selection bug):
outreach/sequence → Outreach & Sequencing · proposal-instance/deal → Proposal & Pricing (sales) ·
pricing-model/tiers/discount-policy → Unit Economics & Pricing (business) · ICP/qualification → ICP &
Qualification · go-no-go/sizing/validation-plan → startup-eval lenses · KB/deflection → KB & Deflection ·
escalation/churn-save → Churn & Escalation · reply/macro → Support Quality & Voice · content-brief →
Content & E-E-A-T · technical-audit/migration → Technical SEO · AI-visibility/GEO → AI Visibility (GEO) ·
SOP/process → Ops & Process · contract/privacy → Legal & Compliance · spend/campaign → Paid Media ·
press/community → PR & Community · copy/brand-asset → Brand & Copy · organic-social/content-calendar →
Social & Content · activation/funnel/retention → Conversion & Retention · localization/store-ad-policy →
Market & Compliance. A deliverable matching **no** trigger falls through to a relevance pick — the
guarantee still holds: seat the most relevant domain lens, never zero.

**Cross-pack suppression:** a declared-overlap light lens is suppressed when its deep pack is seated —
e.g. marketing's *SEO & Discoverability* never seats alongside the `seo` pack; sales' *Proposal &
Pricing* cedes pricing-model triggers to business's *Unit Economics & Pricing* when both are seated;
marketing's *Paid Media* cedes the spend-math **recompute** to `business/data-evidence` when a business
pack is co-seated (keeping the paid-specific judgment: bid-strategy adequacy, incrementality-vs-
attribution, creative significance, ad-platform policy).

### 2.3 Planning-group selection (`/v-pm`)
A `/v-pm` planning panel seats from `personas/_shared/planning/` plus `consumer` and `skeptic`, and
never from a stack or business pack. The tier from intake sets the cap; the tier table and the cap
precedence live in `personas/_shared/planning/README.md`.

1. **Always seated:** `planning/solution-architect`, `planning/lazy-dev`, `consumer`.
   `planning/goal-fit` also sits on every plan with `goal_fit: required`, which the feature template
   writes, and raises the tier's cap by one.
2. **Seated on a trigger, in this priority order:**
   - `planning/agent-systems` when the product makes an LLM call at runtime for its users: a prompt,
     tool, MCP surface, retrieval, judge or learning loop that runs in the product, not in Claude Code;
   - `planning/harness-engineer` when the deliverable is developer tooling for Claude Code: commands,
     step files, critic prompts, hooks, gates or tool definitions, or the repo's `VAULT.md` declares
     `arch_profile: harness`;
   - `planning/system-integration` when two or more systems, repos or external services are in scope;
   - `planning/security-architect` on auth, permissions, personal data, payments, a public endpoint,
     an upload or a webhook;
   - `planning/delivery-planner` when the plan has two or more sessions;
   - `planning/codebase-fit` when the plan changes an existing repo rather than starting one;
   - `planning/future-scope` when the plan stores new data or exposes a new contract;
   - `skeptic` on the high-risk list of §2.
3. Over cap → drop from the bottom of the trigger list and note each drop in the trail. Never drop the
   three always-seated lenses or `planning/goal-fit`.

Record the outcome as `Personas: planning → [solution-architect, lazy-dev, consumer, …]   (skipped: …)`.

### 2.4 `/v-cr` review seats
A `/v-cr` review seats the five lenses of `personas/_shared/review/`, in this priority order:
`review/change-impact`, `review/test-gap`, `review/architecture-fit`, `review/pattern-conformance`,
`review/intent-trace`. Their boundaries and evidence rules live in that group's `README.md`.

1. **intent-trace** seats only when step 2 fetched a task or the PR body is non-empty. Otherwise its seat
   is free.
2. **Two lenses may join, and no other:** `correctness` on the high-risk list of the `skeptic` bullet in
   §2, and `security` on the auth keywords of §2 (auth, tenant, permission, upload). A joining lens takes
   the free seat first, then replaces the lowest-priority seat still held. It never replaces
   change-impact or test-gap.
3. The cap is five seats. `team_max_parallel_critics` does not apply.
4. A resolved pack's architect persona becomes the architecture-fit overlay and takes no seat.

`/v-cr` step 3 prints the outcome as `Panel: review → [change-impact, test-gap, architecture-fit, pattern-conformance, intent-trace]   (joined: …, replaced: …)`.

---

## 3. base_agent fallback
Each persona declares a `base_agent`. If that Claude Code agent is unavailable in the install, spawn a
generic `Explore` agent with the persona block as the prompt overlay. Never skip a selected critic for
want of its preferred base agent.
