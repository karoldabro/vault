---
type: vault-config
tags: [config]
---

# VAULT.md — per-repo vault configuration

Optional. Put it at the code repo root. Every vault command reads it first and folds it into the run.
Delete it to fall back to the global default (`~/vault/<slug>/`). Edit the `key: value` lines below;
comments (`#`) are ignored.

## config
<!-- Where this repo's vault lives. Relative paths resolve against the repo root, so `./vault` keeps
     the vault inside the repository; an absolute path like `~/vault/givore` keeps it global.
     Omit vault_path entirely to use the global default `~/vault/<slug>/`. -->
vault_path: ./vault
# framework_path: ~/workspace/vault   # override the global framework install (rarely needed)
slug: {{slug}}

## structure
<!-- Declarative tweaks to the standard folder set. All optional. -->
# add_folders: [runbooks]              # extra folders to scaffold + treat as vault dirs
# rename: {indications: conventions}   # local aliases for standard folders
# optional: [research, legal]          # folders that may be absent without a warning

<!-- The closed list of surfaces an indication may be scoped to — one value per real surface, no
     synonyms. `indications/_index.md`'s `scope` column is filtered against it when /v-cr loads the
     project's rules, so a row naming an undeclared surface is silently unreachable. Declare it and
     `bin/doc-lint.sh` (INDEX3) flags drift; omit it and the check does not run.
     A single-repo project needs only `repo` and `cross-repo`. -->
# indication_scopes: [api.example.com, app.example.com, mobile, cross-repo]

## behaviour
<!-- Bounded toggles the lifecycle honors. All optional; defaults shown. -->
# load_context_extra: [runbooks]       # folders Step 2 loads beyond the defaults
capture_indications: true              # run the indication-candidate scan at capture time
# suggest_rename: true                 # step 1 surfaces a `/rename <slug>` for you to paste (default: on)
# vault_autosync: true                 # pull the vault before reading it, commit + push after writing
                                       # (default: on). Only bites when the vault is a git repo OUTSIDE
                                       # this code repo — an in-repo vault rides the code commit.
                                       # Set false to keep committing the vault by hand.

## definition of done
<!-- How this repo runs its own checks, written by bin/vault-init.sh and confirmed by you.
     `bin/gate.sh config` refuses at the FIRST step of a session when a key is omitted.
     `absent: <reason>` is legal: a tool this repo does not have is a fact, and recording it is what
     stops the next session assuming the question was settled.
     Profiles: `code` (tests, lint, duplication, documented interface) or `ai-instructions`
     (observable in real output, tooling present, exercised by a real run). -->
dod_profile: {{dod_profile}}
test_command: {{test_command}}
lint_command: {{lint_command}}
delivery_command: {{delivery_command}}
<!-- Optional. Which architecture spec a `/v-team` plan must carry (contract:
     commands/_shared/architecture-spec.md). The value names a profile in `arch-profiles/`, this repo's
     own first and then the framework's. `code` (data model, interfaces, layers) and `harness` (file
     tree, load order, size budgets, config points) ship; add a project type by adding a `<name>.tsv`
     and `<name>.md` pair to this repo's `arch-profiles/`. `none`: no spec is required. An absent line
     means `none`, so no existing repo is refused for lacking it. -->
# arch_profile: none
<!-- Optional. Where a session's work goes at close. bin/deliver.sh reads these keys from origin's
     default branch, never from a working tree, so they act only once committed there. `{branch}` is the
     session branch. Absent pr_targets: no branch is cut and the close pushes nothing.
     Examples: trunk `main={branch}` · one integration branch `develop={branch}` · three environments
     `develop=dev-{branch}, staging=stg-{branch}, master={branch}-master`. -->
# pr_base: main                        # the branch sessions start from; must be origin's default branch
# pr_targets: main={branch}            # <target>=<pattern>, ...: one pull request into each target
# pr_protected: release                # names a session branch may never take, beside base and targets
# pr_setup_command: pnpm install --frozen-lockfile   # run in a delivery worktree before tests or merge hooks
# pr_drift_warn: 20                    # a pull request carrying more base commits says so in its description

## probes
<!-- Which `probes/registry.tsv` `stack` ids this repo treats as applicable, written by
     `bin/vault-init.sh` and confirmed by you. Auto-detected from marker files at onboarding; edit by
     hand to add a stack the detector missed or drop one that doesn't apply here (an analyzer not
     installed, or a false-positive marker). Omit the key, or leave it empty, to fall back to every
     row's own `detect` cell alone — the behavior of every repo onboarded before this key existed. -->
stack_packs: {{stack_packs}}

## hooks
<!-- Per-project, per-step instruction (prose only; never run as a shell command, there is no `run:`
     syntax). Both /v-work and /v-team honor them: read once at step 1, carried through the run. The 14
     phases are on_start, pre_/post_analyze, pre_/post_load_context, pre_/post_propose,
     pre_/post_execute, pre_/post_commit, pre_/post_capture, and on_end. Full contract and precedence
     in vault-guide.md §1.1. -->
# on_start: "This repo tracks work in Jira (project VAULT). If the task names a ticket, fetch it via the Jira MCP first."
# post_commit: "Remind me to move the Jira ticket to In Review (don't transition it automatically)."

## plugins
<!-- Framework plugins this repo opts into: one flat scalar, comma-separated, ONE line only. A
     plugin's own required keys are enforced here and nowhere else, so registering a plugin on the
     machine never refuses a repo that did not ask for it.
     Whitespace after a comma is fine. A SECOND `plugins:` line is refused — only the first is read,
     so a second one would drop that plugin's keys in silence.
     A plugin's init point writes this line itself during vault-init; edit it by hand only to opt out.
     Contract: vault/architecture/plugin-extension-contract.md. -->
# plugins: vault-quality-gates, some-other-plugin

## tools
<!-- Per-project tool guidance (suggestion, not a gate). Lets the lifecycle fetch ticket context from
     the tracker this repo actually uses. See tool-playbook.md §6. -->
# task_tracker: jira                   # jira | asana | linear | github-issues | none
# task_tracker_mcp: <jira mcp server>  # which MCP to query
# task_tracker_key: VAULT              # Jira project key / Asana project gid / repo
# guidance: "Fetch the ticket's description + acceptance criteria before proposing."

<!-- /v-team multi-agent persona config (all optional). Selects which critic personas review the
     plan + diff. Auto-detected from the stack if omitted. See personas/_resolution.md. -->
# project_type: api-laravel            # api-laravel | nuxt | flutter | marketing | sales | seo | support | business | startup-eval
# personas:
#   use: api-laravel                   # explicit pack (defaults to project_type); a LIST seats multiple
#                                      # packs — use: [sales, marketing] — first entry = primary pack
#                                      # (dev + business packs must not mix; _resolution.md §1)
#   add: [./vault/personas/billing-domain.md]   # custom persona files (repo-relative)
#   skip: [skeptic]                    # drop a persona by id
# team_max_rounds: 2                   # plan-critique loop cap
# team_max_parallel_critics: 3         # critics selected per change (hard max 5; business packs default 4, §2.2)
# team_max_review_rounds: 2            # code-review loop cap (§5.2)
# team_max_test_designers: 5           # generators in the PROPOSE (f2) test-design fan-out
# team_max_test_rounds: 3              # testing-loop cap (commands/_shared/testing-loop.md)
# team_max_test_writers: 2             # test writers per testing round (hard max 3)
# session_max_changes: 15              # brief rows two sessions may hold together before the planner must
#                                      # merge them; a glob row counts once (templates/master-plan.md)
