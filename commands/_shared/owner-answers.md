# Shared module — the operator's answers

> Path note: `$VAULT_FRAMEWORK_PATH` is `${CLAUDE_PLUGIN_ROOT}` when that reads as an absolute path (plugin install), otherwise resolved per `vault-guide.md` §1.1.

Binding on every command that asks the operator a planning question, and on every session that builds
from a plan. `bin/answers.sh` does the file work; `bin/gate.sh answers` refuses.

**The operator's answer outranks the plan, the rules written from it, and every reviewer.** A session
builds it as given. When a session finds a contradiction, a bug or a better way, it asks with the change
question below and builds the recorded answer until the operator picks the change.

## What to run, and when

| moment | do |
|---|---|
| the operator answered a dialog | `bin/answers.sh record <plan>`, right after the answer. It copies the exact words from the transcript |
| the operator typed a decision, an order or a wish | `bin/answers.sh record <plan> --said "<some of the exact words>"`. The whole message is stored |
| a plan without sessions is written | cite each answer it builds in the `answers` cell of a success criterion that fails when the answer is ignored. One criterion may cite several |
| every other check of the plan passes | `bin/answers.sh new <plan>`, then the final reviewer, then `bin/answers.sh brief <plan>` for a plan with briefs |
| the approval gate | `bin/gate.sh answers <plan>`. Print every line that starts with `- ` as its own block under the decision |
| the close | `bin/answers.sh new <plan>`, then `bin/gate.sh all <plan> --phase close`. An owed answer without a met criterion stops it, and so does an answer of this session that nobody compared |

`new` prints typed messages that no entry holds. Record each one that decides something. Never write or
edit an entry by hand, and never record an agent's words.

Set `session_of` before the first `record`: a session of a master plan writes into the master's answers file,
so every other session reads the answer. There, run `bin/vault-sync.sh pull <vault>` before `record`. After it push the master plan, its answers file
and its verdict file by name. Everywhere else commit both files with the plan.

## The change question

Ask with `AskUserQuestion`, one answer per question, with the id in the text:

`You said on <date>, about <question>: "<exact words>" (<id>). I suggest <new behaviour>, because <reason>.`

Options, in this order: `Keep my answer` and `Change it: <new behaviour>`, each with what the operator
gains and gives up. Then run `record`. Only `Change it` replaces the old answer, and only
when the question holds the id and those exact words. When the operator typed
the change instead, add `--replaces <id>` to `record --said`. A bare yes to any other text changes nothing.

## The final reviewer

Start one fresh agent when no other edit is planned, and none when `new` prints `no answers on file`. It
runs at most twice for one approval. The second run judges only the ids that `check` still refuses, against the
changed text. An answer given after that gets one more run, for that answer alone. `<later plans>` is the file
that lists the plans after this one and their keys, or `none`. Its prompt, filled in:

```
You compare one plan with every answer its operator gave. Read whole: the answers files <files>, the plan
<plan>, its briefs and its requirements, and the list of later plans <later plans>. Fill <verdict file>: keep
its first line, then one line per id, six cells separated by tabs: id, verdict, plan line, words, builder,
receiver. Write `-` in a cell you leave empty. Change no other file.

The file lists the ids to judge. Compare every other answer with the plan too, and add a row only when the
plan breaks it.

His answers outrank the plan. An "agree", also a blank one, agrees to the text beside it. For every id,
compare his words with what the plan says will be built, or how things will behave:
- builds  the plan builds all of it, or all the words that its master or another plan hands to it. Those stand in
          the brief under `- build:`, or in the words cell of that plan's row. Give the plan line and the builder.
- part    the plan claims or needs it, and builds only some of it. Give the plan line, his words that are
          left out, the builder, and the receiver who builds the rest.
- breaks  the plan builds or leaves behind something that contradicts it. That counts when the answer belongs
          to a later plan too, or is a standing wish that nobody owns. Give the plan line and his words.
- later   another session or plan builds it, and nothing here contradicts it. Give the receiver.
- kept    it is about something else, and nothing here contradicts it.

An id in brackets is no evidence, and neither is a claim that something is covered: look for the words.
The plan line is copied exactly: the whole line, or at least 8 words in a row. His words are copied exactly;
join pieces that stand apart with "…". Never quote `## Open questions`, `## Open & deferred` or `## Answers`.
The builder is a session id of this plan, or `this` when the plan has no sessions. Then the plan line of
`builds` and `part` is the success criterion whose `answers` cell names the id. The receiver is a session id
or the `answers_key` of another plan, such as R4.

Write the file with a script or in several appends. Then run `<framework>/bin/answers.sh check <plan> --judged`
and correct your own rows until it names only real breaks and missing criteria. Return every `breaks` and `part`
row, worst first: the plan's file and line, his words, and one plain sentence on what differs. Say what you did
not read whole.
```

For each `breaks` row, change the plan and use the second run, or ask the change question. When the reviewer
misread the text, write `disputed: <reason>` in the row's receiver cell; the operator then sees both sides at
approval. Never change a verdict yourself. Correct a row only when the quoted line moved or a session id changed.

## Files

- **Answers:** `answers.md` beside a feature's `plan.md`, or `<plan>.answers.md` beside a single plan. The
  plan's `answers` key lists the files, as `[<path>, <KEY>=<path>]`. `KEY=` prefixes the ids of a file whose
  ids another file uses too. `new` adds the files of answers that other plans
  hand over or change. New answers go to the first path that is not the own file of a plan that hands answers
  to this one. `answers: none` means that nobody was asked.
- **Tables:** a table whose first cell holds an id is read too. Its `replaces` column names the ids a row
  replaces, as `<file>#<id>` for an id of another file. Anything that looks like an answer and cannot be read is
  refused.
- **Verdicts:** `<plan>.answers.tsv`, beside the plan. `new` adds the missing ids and keeps filled rows.
- **Owed:** a session owes each answer whose row in the master's verdict file names it as builder or
  receiver. A plan with `answers_key: R4` owes each answer that another plan's row hands to `R4`. Set the key
  as soon as other plans name this one; both must sit under the same `plans/` or `_features/` folder. An owed
  answer takes `builds` or `part`, and the words handed over may not be handed on.
- **Handing work from a session to a sibling or another plan:** write the row into the master's verdict file, then run
  `bin/answers.sh brief <master>`. The gate refuses until the master names the receiver.

## When the operator asks whether a plan follows the rules

Run `bin/gate.sh answers <plan>` and answer from its output: how many answers were checked, and each line
that starts with `- `. When it refuses, or the plan has no verdict file, the reply is "no, not checked yet".
Never answer from memory or from a review of something else.
