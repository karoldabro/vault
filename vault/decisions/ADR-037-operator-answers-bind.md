---
type: decision
project: vault
id: ADR-037
slug: operator-answers-bind
status: accepted
scope: repo
date: 2026-12-26
tags: [adr, planning, v-pm, v-team, v-work, gates, answers]
---

# ADR-037 — the operator's answers are kept word for word, and every plan is compared with all of them

## Context

An operator answered several hundred planning questions for one large system. The rungs built from those plans broke 17 of the 104 answers that were due, and three rungs needed repair sessions. The cause was the way answers travelled:

- **Later sessions got a rule's number and never the words.** None of 19 build sessions opened an answers file whole.
- **Each step reworded the answer.** It went through a rule register, a ladder, a feature plan, a brief and a session plan. Conditions fell out on the way.
- **A cited id counted as built.** 20 of the 24 broken rules were cited in the brief of the rung that broke them. `gate.sh coverage` and `plan-test.sh precheck` count citations too.
- **Nothing compared a finished plan with every answer**, and nothing said what became of the answers a plan left out.
- **The framework had no place for the operator's words.** `requirements.md` holds the planner's wording of them.

## Decision

1. **One answers file per feature, written only by a script.** `bin/answers.sh record` copies dialog answers and typed messages from the session transcript. The file only grows, and every plan of the feature reads the same file. Contract: `commands/_shared/owner-answers.md`.
2. **Every answer gets one of five verdicts before approval**: `builds`, `part`, `later`, `kept` or `breaks`. One fresh reviewer writes them into `<plan>.answers.tsv`. A verdict that claims work quotes the plan line, so an id in brackets proves nothing.
3. **`bin/gate.sh answers` refuses** a missing verdict, a broken answer, a quote the plan does not hold, and an answer handed to nobody. It runs at approval and at the close.
4. **The exact words travel to the builder.** `bin/answers.sh brief` writes them into the session's brief. The session cites each one in a success criterion, and the close needs that criterion met.
5. **Only the operator changes an answer.** The option `Change it` in a dialog that names the answer replaces it. So does a typed message, when it names the answer or replies to a question that quotes it. A bare yes replaces nothing.
6. **A break the plan's author disputes is shown to the operator with both sides.** The reviewer is sometimes wrong, and a refusal with no way forward would stop correct work.

## Rejected

- **A copy of the answers in each plan.** A plan would hide the answers it does not build, and those were broken most often.
- **A rule that tells sessions to read the answers file.** That rule existed, and no session followed it.
- **A permanent reviewer seat in the planning panel.** The panel's text changes after each round, so the verdicts would describe an older plan.
- **A seal that voids every verdict after any edit.** It would force a full review after each typo. The approval block says that the text changed.

## Consequences

- The script proves that every answer has a verdict and that every quote exists. Whether a verdict is right rests on the reviewer. Two blind replays of a real plan found five and four of the eight breaks that surfaced later. Both refused the plan.
- One review of a plan with 376 answers costs about 250,000 tokens and ten minutes. A session plan judges only the answers it owes.
- A break that shows only on the live system stays invisible to this check.
- `/v-do` writes no plan, so an answer may not be assigned to a `/v-do` session.
- A plan without the `answers` key passes, so older plans keep working. A filled answers file beside such a plan is refused until `new` names it.
- Recording needs the transcript of the running session. A client that keeps none cannot record, and the script exits 2.
