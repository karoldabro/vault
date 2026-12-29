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
slug: vault

## structure
<!-- Declarative tweaks to the standard folder set. All optional. -->
add_folders: [plans]                   # /v-team plan artifacts
optional: [research]                   # standard-optional folder in use: LLM-collaboration pattern catalog
# add_folders: [runbooks]              # extra folders to scaffold + treat as vault dirs
# rename: {indications: conventions}   # local aliases for standard folders
# optional: [research, legal]          # folders that may be absent without a warning

## behaviour
<!-- Bounded toggles the lifecycle honors. All optional; defaults shown. -->
# load_context_extra: [runbooks]       # folders Step 2 loads beyond the defaults
capture_indications: true              # run the indication-candidate scan at capture time
# suggest_rename: true                 # step 1 surfaces a `/rename <slug>` for you to paste (default: on)

## definition of done
<!-- How this repo runs its own checks. `bin/gate.sh config` refuses at the first step of a session
     when a key is OMITTED. `absent: <reason>` is legal and is the honest answer when a tool does not
     exist here — a missing duplication detector is a fact worth recording. A silently skipped line is
     how the next session comes to believe a question was settled.
     Profiles and what each line means: commands/_shared/definition-of-done.md. -->
dod_profile: code
test_command: ./tests/run.sh tests/unit
lint_command: ./bin/doc-lint.sh --changed
delivery_command: ./bin/gate.sh verdict <plan> --run && ./bin/gate.sh all <plan> --phase close
# The product of this repo is instructions and scripts, so its plans carry the harness spec
# (contract: commands/_shared/architecture-spec.md).
arch_profile: harness

## probes
<!-- Which `probes/registry.tsv` `stack` ids this repo treats as applicable. Rows of the stacks `any` and
     `harness` always apply, and this repo has no other stack, so the key stays empty: every row's own
     `detect` cell decides. Contract: commands/_shared/probe-kit.md. -->
stack_packs:

## hooks
<!-- Per-project, per-step INSTRUCTION (prose only — never run as a shell command). 14 phases:
     on_start · pre_/post_analyze · pre_/post_load_context · pre_/post_propose · pre_/post_execute ·
     pre_/post_commit · pre_/post_capture · on_end. Contract + precedence: vault-guide.md §1.1.
     This framework repo declares none (no external tracker); examples are commented in templates/VAULT.md. -->

## plugins
<!-- Framework plugins this repo opts into: one flat scalar, comma-separated, ONE line only. A
     plugin's keys are required here and nowhere else. A plugin's init point writes this line during
     vault-init; edit it by hand only to opt out. See vault/architecture/plugin-extension-contract.md.
     This repo opts into none — it is the framework, not a consumer of one. -->

## tools
<!-- Per-project tool guidance (task-tracker MCP, etc.). Suggestion, not a gate. See tool-playbook.md §6.
     This repo declares none — it has no external task tracker. -->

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
# team_max_review_rounds: 2            # diff-review loop cap
