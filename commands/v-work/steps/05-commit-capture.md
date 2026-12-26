# Step 5 — COMMIT + CAPTURE

> Path note: `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` when that reads as an absolute path (plugin install), otherwise resolved per `vault-guide.md` §1.1.

> **Writing to the user:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/communication.md` first — it governs every user-facing line produced here (answer first, no jargon, options carry their consequences, report exceptions not normality).

> **Writing a document:** Read `$VAULT_FRAMEWORK_PATH/commands/_shared/document-standard.md` first — it governs every file written here (one file one question, current truth only, no process inside a contract document; `bin/doc-lint.sh` enforces it).

Finalise: stage, commit, capture the session. This task stays `in_progress` until `/v-capture` has
actually run — never close out `/v-work` without it.

## 5.0 Definition of Done (before anything is staged)

**Run the close gate first. A nonzero exit stops the close.** `answers.sh new` prints what the operator said
and no file holds: record each decision (`$VAULT_FRAMEWORK_PATH/commands/_shared/owner-answers.md`), and build it.

```bash
$VAULT_FRAMEWORK_PATH/bin/answers.sh new <plan>
$VAULT_FRAMEWORK_PATH/bin/gate.sh all <plan> --phase close
```

It refuses while any success criterion has no verdict, is `NOT MET`, or claims `MET` with evidence
that names no command and no `path:line`. Add `--run` and the gate executes each `command` criterion
itself and compares the real exit code to what the plan claims. **Prefer `--run`.** A verdict a
script produced cannot be talked into existing, and a model asked to judge its own work agrees with
it — measured failure detection falls to roughly half.

A criterion the gate cannot run is decided by you, against the failing condition its row names.
There is no agent seat: no configuration of an LLM judge exceeds 0.65 AUROC at detecting a false
completion claim, because judges anchor on confident closing language.

When the gate passes and every work item is `DONE`, set the plan's `status: executed`: from then on no plan
hands it work.

Then read `$VAULT_FRAMEWORK_PATH/commands/_shared/definition-of-done.md` and work its checklist,
before §5.1 stages a single file. A gate that runs after the commit blocks nothing.

- The **baseline** applies to every session.
- The **feature-mode extension** applies only when this session has a Sessions row in a feature
  plan, resolved per `$VAULT_FRAMEWORK_PATH/commands/_shared/feature-pickup.md` §0.1 (the plan's
  `## Sessions`, or a legacy shard). A plain session has no such row and is **not** blocked by those
  lines — do not invent one.
- The **master-plan row** of a plan whose frontmatter names `session_of` is written after the code
  commit, in §5.1a, because its evidence is that commit.

Each line is `met`, `failed`, or `not-applicable` **with a reason**. Silence is not a pass, and a line
you cannot honestly assert is recorded as not-applicable rather than ticked. That distinction is the
whole point: four sessions in one feature were once closed as done against a code path that could
never run, because nothing asked for the evidence.

A `failed` line stops the close. Fix it, or take it to the user with what it would cost to fix — never
commit past it silently.

## 5.1 Code commit

Honor any carried `pre_commit` hook before staging.

```bash
git status
git diff --stat
```

Name each file you stage. `scripts/staging-hook.sh` refuses a directory-wide add, so this needs no
rule here beyond the reason: a sweep collects `.env`, credentials, generated files, and the work of
another session running in the same repo.

**Stage the plan artifact too** — `plans/<...>.md` from §3a Layer 2, plus its `<...>.trail.md`
sidecar when `/v-team` wrote one, its `<...>.answers.md` and its `<...>.answers.tsv`. A plan left unstaged is a
plan the next session cannot read.

Commit with a conventional message (`feat`/`fix`/`refactor`/`test`/`docs`/`chore`), and add a body
when the "why" is not obvious. Push the code repo only through `bin/deliver.sh`; the vault pushes
through `vault-sync.sh` in §5.1a.

**Delivery** ends §5.1. Run it as a background Bash call (`run_in_background`) and act on its exit
notification, because a gated push can outlast a foreground call:

```bash
$VAULT_FRAMEWORK_PATH/bin/deliver.sh <repo> --session <session plan>
```

Keep its last line, `evidence: ...`, for §5.1a. A rerun without `--continue` resumes: it reuses pushed
branches and open pull requests. Act on the exit:

- **0** — delivered, or nothing to deliver in a repo without `pr_targets`.
- **3** — a conflict. In the worktree it names, resolve the listed files and stage them with a pathspec,
  then run `pr_setup_command` and `test_command` there. Fix and rerun the tests at most 3 times. Then
  run `deliver.sh <repo> --session <session plan> --continue <target>`. When the tests cannot run, or
  still fail after the third try, add `--draft` and record `untested resolution <target>` or
  `failing resolution <target>` in the session plan's `## Open & deferred`.
- **1, 2, 4, 5, 6, 7** — record `pull request not opened: <reason>` in `## Open & deferred`, with the
  reason config, token, push refused, gated push, merge hook or origin unreadable. Exit 5 also records
  the two-step push command it printed. The close goes on.

When the vault lives inside the code repo, run `$VAULT_FRAMEWORK_PATH/bin/vault-unmerged.sh --pushed
<worktree>` after delivery. Exit 1 means a vault note is uncommitted, or committed on a branch with no
open pull request: commit it, push the branch and open the pull request before §5.4. `/v-capture` Step 5
runs the same check last.

After the commit lands (before `/v-capture`), honor any carried `post_commit` hook — e.g. "remind to
move the Jira ticket to In Review" (it never transitions anything itself; instruction-only). See
`vault-guide.md` §1.1.

## 5.1a Close the master-plan row (when the plan names `session_of`)

`done` means committed, so this runs after §5.1. Open the plan named before `#` in `session_of` (an
absolute path, or one beside the session plan) and close the row whose id follows `#`. A `/v-team`
master that is its own session plan is closed the same way, with the master as `<master>`.

**Goal cases first — a master with `goal_fit: required` only.** Before the row is set `done`, mark the
goal cases this session owns and built as passing. `pass` is the session's claim until the last run:

```bash
$VAULT_FRAMEWORK_PATH/bin/gate.sh goal close <master> <id> <case id>...
```

It refuses a case another session owns, a hand edit of another session's status, and any refusal of
`gate.sh goal`, such as a case row this session appended with no owner. **Exit 1 stops the close**: fix
the table, then run it again. Exit 2 means the master could not be read; stop as an error.

One routine writes a master row; `commands/_shared/feature-pickup.md` §0.3 claims a row with the same one:

```bash
$VAULT_FRAMEWORK_PATH/bin/vault-sync.sh pull <master's vault>
$VAULT_FRAMEWORK_PATH/bin/pm-plan.sh set <master> <id> status=done date=<today> "evidence=<line>"
$VAULT_FRAMEWORK_PATH/bin/vault-sync.sh push <master's vault> -m "close <id>" <master> <any brief this session appended>
```

When a warning of the pull names `<master>`, run neither `set` nor the push. Report the row as not
written, and put it in the session plan's `## Open & deferred` as `unpushed master row <id>`.

`<line>` is the delivery's last line, passed unchanged: `evidence: <sha>; branch: <name>;` and one
`<target> <url>` per opened pull request. `evidence: <sha>` alone is the line of a repo without
`pr_targets`; pass it the same way. Without a delivery line, it is the code commit sha. A session plan without `session_of` puts the line in the completion report.

Also write each success criterion's `verdict` and `evidence` whose `sessions` cell names this id and
whose other sessions are all `done`. Then run `$VAULT_FRAMEWORK_PATH/bin/gate.sh master <master>`.

Act on the push exit code; the routine never halts the close (`commands/_shared/vault-sync.md`):
- **0** — done.
- **1** — pull once more, re-run `set`, push again. A second failure goes into the session plan's
  `## Open & deferred` as `unpushed master row <id>`, and the close goes on.
- **4** — the master lives inside this repo's worktree. Commit the master file in a second commit with
  explicit paths: `chore(plan): close <id>`.
- **5** — the vault has no upstream. Commit it locally and say once that the row stayed on this machine.

A legacy shard row (no `plan.md`) is updated in the same way, by hand, in the shard.

**Last goal run — a master with `goal_fit: required` only.** After every close push, run the
command below; it decides whether this was the last open row, so never skip it on your own reading.
The run can take up to the plan's runtime limit, so start it as a background Bash call
(`run_in_background`) and wait for its exit notification; a foreground call dies after 10 minutes.

```bash
$VAULT_FRAMEWORK_PATH/bin/gate.sh goal last <master>
```

Act on its line:
- `goal: last run waits` or `goal: last run already running` — nothing was written; go on.
- `goal: last run passed` — the goal is met; say so in the completion report.
- `goal: last run failed` — put `/v-pm reconcile <master>` in the completion report's Follow-up: its
  gap loop turns the failing cases into new sessions.
- `goal: last run not run` — the goal script exited 2; put its repair and the same command in Follow-up.

After `passed`, `failed` or `not run`, the `last run` row changed: push it with the routine above,
`-m "goal last run" <master>`, and act on the push exit code as listed there.

**A finished master.** When no row of the master is `todo` or `doing`, and its goal run passed or it has no
`goal_fit`, set `status: executed` in the master and push it with the routine above. From then on no plan
hands it work.

## 5.1b Republish the master page (when §5.1a closed a row)

After §5.1a's pushes, run the `## Publish` routine of
`$VAULT_FRAMEWORK_PATH/commands/_shared/human-plan.md` on `<master>`. A refusal from its gate or a
failed publish never stops the close; each goes into the completion report in one line.

## 5.2 Vault sync (if applicable)

Unless carried `behaviour.vault_autosync` is `false`, commit and push the vault through the script —
never hand-rolled `git` (contract: `$VAULT_FRAMEWORK_PATH/commands/_shared/vault-sync.md`):

```bash
$VAULT_FRAMEWORK_PATH/bin/vault-sync.sh push <project-vault> -m "<what changed>" <touched vault paths>
```

Pass the paths this run actually touched. Exit 4 means the vault lives inside the code repo, so §5.1
already committed it — skip silently. Exit 3 (not a git repo) and 5 (no upstream, so the commit stayed
on this machine) each get one line in the completion report. A failure here never blocks §5.4.

`/v-capture` pushes again after it writes the session file, which is what carries the capture itself
to the remote; this step covers the vault docs written during EXECUTE.

## 5.3a Problems found and left unfixed

A failing, stale or plainly wrong thing this session found **outside the scope of the work it was
doing** shall be offered to the user as one line before the close: `Found outside this task's scope:
<one sentence>. File it as a report? (y/N)`. On a yes, `/v-report` writes it to `<vault>/reports/`;
on a no, drop it and never write. A problem inside the plan's own scope stays in that plan's
`## Open & deferred` section instead.

## 5.4 Capture session (mandatory)

Honor any carried `pre_capture` hook, then invoke `/v-capture` to write the session log — it dedupes vs
recent sessions, updates indexes, extracts ADR candidates, cross-links Refs. This is part of the
lifecycle already approved at the gate; it needs no fresh prompt.

`/v-capture` also runs two gates this step depends on — make sure they actually fire:

- **Feature dossier gate** — for every feature this session touched, capture decides CREATE (new
  domain, no dossier), UPDATE (contracts/gotchas/coupling changed), or SKIP (no durable knowledge),
  and reconciles `_feature-index.md`. Don't let it silently no-op.
- **Indication scan** — if a reusable working rule / pattern / standard surfaced, capture offers to
  promote it to `indications/` (gated by `behaviour.capture_indications`). Confirm the candidates.

## 5.5 Completion report

The last thing the user reads. Governed by `_shared/communication.md` — report **what changed and
what still needs them**, not that the normal things were normal.

**Always print:**

```
Summary: [what was implemented — 1–2 sentences]
Files: [N created, N modified — list]
Branch: [name] @ [short commit hash]
Vault: [docs written/updated, session file path]
```

**Print only when there is something to say** — omit the line entirely otherwise:

```
DoD: [only lines that failed or were waived, each with its reason — never the ones that passed]
Session row: [only in feature mode — id, new status, evidence recorded, any deviation noted]
Tests: [only when something FAILED or was skipped — never "all passing"]
Review: [only when there are warnings — never "PASS"]
Follow-up: [deferred items, open threads — omit when there are none]
Accepted since approval: [each `accepted:` line of the plan's Open & deferred written after the approval]
```

A green test run and a clean review are the expected outcome; saying so costs the user attention and
buys nothing. A **failure, a skip, a warning, or a deferred item is an exception and is always
reported**, however brief. If the whole run was clean, the report is four lines.

After `/v-capture` completes, honor any carried `post_capture` hook, then the `on_end` hook (also fired
on early termination — gate rejection or abort). Mark COMMIT + CAPTURE `completed` — only after
`/v-capture` has run.
