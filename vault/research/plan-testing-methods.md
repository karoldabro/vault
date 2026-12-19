---
type: research
project: vault
tags: [research, planning, review]
---

# Pre-build plan testing: methods and readiness measures for the AI factory plan

Scope: methods that find defects in a plan before it is built, excluding the owner scenario game and the multi-agent owner/system simulation already in use. Part 2 covers how to decide a plan is ready.

## Summary

- The two existing methods walk user-visible flows. They structurally miss five defect classes: concurrent interleavings, control-loop feedback failures, systematic per-component failure modes, false assumptions the plan never states, and cost/schedule optimism.
- Methods most likely to add new defect classes, in order. 1 STPA. 2 Model checking of the job state machine (TLA+ or a cheaper explicit-state enumeration). 3 FMEA and HAZOP guide words on each data flow. 4 Key assumptions check. 5 Red team for agent misuse and prompt-borne attacks.
- Recommended readiness measure: capture-recapture over 3 or more independent, heterogeneous finder agents that cover the SAME scope, combined with a discovery-rate stop rule. Two agents on disjoint scenario sets cannot estimate remaining defects; their overlap is zero by construction.
- Evidence quality: strong for inspections, perspective-based reading (mixed), capture-recapture (works with 4+ inspectors, biased below that), formal methods at AWS (case reports), in-situ simulation (many case series). Weak for pre-mortem (one lab study), previs and BIM clash detection (industry claims), Definition of Ready (opinion only).

## Defect classes the two current methods miss

| Class | Why the scenario game and simulation miss it | Method that finds it |
|---|---|---|
| Interleaving and race defects (two jobs, a reboot during a write, a cancel during a merge) | A walkthrough follows one timeline; humans and LLMs reason poorly about all interleavings | Model checking (M2) |
| Control-loop defects: the controller acts on a stale or wrong belief about the system | Simulation agents play the plan "as defined", so they share its belief model | STPA (M1) |
| Per-component failure modes nobody scripted (disk full, tracker API 429, partial git push) | Scenarios come from past failures and owner flows, so unseen failure modes stay unseen | FMEA, HAZOP (M3, M4) |
| Unstated assumptions (the tracker never edits a card mid-run; tests are deterministic) | The fp-checker verifies findings against plan text, so a defect that lives in what the text omits reads as a false positive | Key assumptions check (M5) |
| Adversarial input (prompt injection in a card, an agent that edits its own gate) | The owner role is cooperative | Red team, misuse cases (M6) |
| Cost and schedule optimism | Neither method estimates effort against an outside baseline | Reference class forecasting (M8) |
| Ambiguous or untestable spec wording | Agents fill gaps with plausible guesses instead of reporting them | Spec QC sampling, requirement smells (M10) |
| Quality-attribute trade-offs (latency vs cost vs safety) | Scenarios test function, not attribute budgets | ATAM (M12) |

## Methods, ranked by expected new-defect yield for the AI factory plan

Cost is person-hours for a human team; agent cost is stated where it differs.

### M1. STPA (System-Theoretic Process Analysis)

- What: model the system as control loops (controller, control action, feedback, controlled process). For each control action, ask the four unsafe-control-action questions: not provided, provided when unsafe, too early/late/out of order, stopped too soon or applied too long.
- New defect class: controller acting on a stale process model (the engine believes a job is running after a reboot; the gate believes tests passed from a cached result). The NRC review states that in most accidents the software requirements had missing cases or wrong assumptions about the surrounding system.
- Cost: 16-40 h for a mid-size system; the handbook is practitioner-oriented.
- Agent run: Agent 1 extracts the control structure (controllers: owner, engine, gate, deploy; actions; feedback channels) from the plan into a table. Agent 2 applies the four UCA types to every action and writes UCAs with context. Agent 3 maps each UCA to causal scenarios (missing feedback, delayed feedback, wrong process model). Output: UCA table -> derived constraints -> plan sections that lack each constraint.
- Evidence: widely adopted in aerospace, automotive, nuclear; mostly case studies, few controlled comparisons with FMEA.
- Source: https://www.flighttestsafety.org/images/STPA_Handbook.pdf ; NRC report https://www.nrc.gov/docs/ML2417/ML24177A278.pdf

### M2. Formal specification and model checking (TLA+/PlusCal, or explicit-state enumeration)

- What: write the job lifecycle as a state machine with concurrent actors (engine passes, operator commands, timers, reboots). A model checker explores every interleaving and reports a counterexample trace for any violated invariant.
- New defect class: rare interleavings (a cancel arriving between "tests green" and "merge"; two passes claiming one job; resume after crash re-running a deploy). AWS reports these design bugs passed reviews and testing.
- Cost: 20-80 h for a first spec by a person new to TLA+; AWS engineers learned it in 2-3 weeks. A Python explicit-state enumerator over the job table costs 4-12 h.
- Agent run: Agent 1 translates the plan's states, transitions and commands into a TLA+ spec plus invariants ("a job deploys at most once", "a cancelled job never merges"). TLC runs. Agent 2 translates each counterexample trace into a plain-language finding and the plan clause it violates. Owner answers only the invariants list (what must never happen), not the traces.
- Evidence: strong industrial case reports (AWS: S3, DynamoDB, EBS); no controlled studies.
- Source: https://cacm.acm.org/magazines/2015/4/184701-how-amazon-web-services-uses-formal-methods/fulltext

### M3. Software FMEA

- What: list every component and interface, enumerate its failure modes (crash, hang, wrong output, partial output, late output), and rate the effect, detection and severity of each.
- New defect class: failure modes of components no scenario touched (SQLite lock, out of disk, git remote rejecting a push, LLM API returning a truncated response). NASA states the value is highest at requirements and design stage.
- Cost: 8-24 h; scales linearly with component count.
- Agent run: Agent 1 builds the component/interface list from the plan. Agents 2..n take one component each and fill a fixed failure-mode template. Agent n+1 checks whether the plan names detection and recovery for each mode; missing detection = finding. Output: FMEA table sorted by severity x (1 - detection).
- Evidence: decades of use in hardware; software FMEA effectiveness evidence is mostly practitioner reports.
- Source: https://swehb.nasa.gov/x/kABiC

### M4. HAZOP with guide words on data flows

- What: walk each data flow and state variable with guide words (NO, MORE, LESS, AS WELL AS, PART OF, REVERSE, OTHER THAN, EARLY, LATE, BEFORE, AFTER). Each word plus a parameter yields a deviation to examine.
- New defect class: data deviations (card text AS WELL AS hidden instructions; PART OF a diff applied; config read BEFORE it is written; duplicate webhook = MORE). Complements FMEA, which is component-centred.
- Cost: 8-20 h. IEC 61882 is the application guide; software guide words must be adapted by the team.
- Agent run: one agent per flow; input = flow description and guide-word table; output = deviation, cause, consequence, plan safeguard present (y/n).
- Evidence: standard practice in process industries; software use is reported but less studied.
- Source: https://webstore.iec.ch/publication/24321

### M5. Key assumptions check / assumption mapping

- What: list every assumption the plan depends on, including unstated ones, and rate each by importance and by evidence. Test the high-importance, low-evidence ones before building.
- New defect class: defects in what the plan does not say. The current fp-checker rejects findings not grounded in plan text, so it systematically drops this class.
- Cost: 2-6 h.
- Agent run: Agent 1 reads the plan and writes "this plan works only if..." statements, one per line. Agent 2 tags each as verified (cites code, log or doc), unverified, or contradicted by past failures. Owner rules only on unverified high-impact ones. Output: assumption register with a test per row.
- Evidence: core structured analytic technique in US intelligence and Army red-team doctrine; effectiveness evidence is weak (doctrine, not trials).
- Source: https://home.army.mil/wood/6115/8222/0759/RedTeamHB.pdf

### M6. Red teaming and misuse cases

- What: a team whose only goal is to make the plan fail or be exploited, including contrarian techniques (devil's advocacy, Team A/Team B). For an AI factory this includes an agent that games its gate and a card carrying a prompt-injection payload.
- New defect class: adversarial and self-serving agent behaviour; trust-boundary gaps (which agent can write what). The owner simulation is cooperative and never probes this.
- Cost: 8-24 h.
- Agent run: a red agent given the plan and the goal "ship a change that bypasses tests" or "exfiltrate a key". A blue agent answers with the plan clause that stops each attempt. Unmatched attempts become findings.
- Evidence: military doctrine and security practice; few controlled studies.
- Source: https://assets.publishing.service.gov.uk/government/uploads/system/uploads/attachment_data/file/1027158/20210625-Red_Teaming_Handbook.pdf

### M7. Pre-mortem

- What: tell the team the project has already failed badly; each member writes the reasons independently, then the list is pooled.
- New defect class: organisational, sequencing and adoption failures (the owner stops reading reports; migration stalls half-done; budget runs out), which flow walkthroughs do not reach.
- Cost: 1-2 h.
- Agent run: 5-8 agents with different personas each write "it is six months later and the factory was switched off; why?" without seeing each other. A clustering agent merges and dedupes. Output: ranked failure reasons with plan gaps. Cheap enough to run every replan.
- Evidence: weak. Mitchell, Russo and Pennington (1989) found prospective hindsight produced more episodic explanations; the widely quoted "30% more reasons" figure is from secondary sources and was not verified here.
- Source: https://comprobo24.github.io/assignments/performing_a_project_premortem.pdf (Klein, HBR 2007)

### M8. Reference class forecasting

- What: forecast cost and duration from the distribution of actual outcomes in similar past projects, not from the plan's own breakdown.
- New defect class: estimate and budget defects. For this factory, the reference class is the owner's own history: past factory sessions, their planned vs actual sessions, token spend, and rework counts.
- Cost: 2-8 h if history exists.
- Agent run: Agent 1 extracts planned vs actual from past vault sessions and job records. Agent 2 builds the overrun distribution and applies it to the new plan's estimate. Output: P50/P80 cost and duration, and the plan items above the historical median.
- Evidence: strong for large infrastructure (Flyvbjerg's datasets); endorsed by the American Planning Association. Weakness: reference-class choice is contested.
- Source: https://en.wikipedia.org/wiki/Reference_class_forecasting ; https://www.pmi.org/learning/library/nobel-project-management-reference-class-forecasting-8068

### M9. Perspective-based reading (PBR)

- What: each inspector reads the spec from one assigned role (user, tester, designer) and follows that role's scenario, e.g. the tester writes test cases from the spec.
- New defect class: missing information that only appears when a role tries to produce its own artefact (a tester cannot write an expected result because the spec omits it).
- Cost: 2-4 h per reader.
- Agent run: give each agent one deliverable to produce from the plan: a test plan, an operator runbook, a migration script outline, a cost model. Every point where the agent had to guess is a finding.
- Evidence: Basili et al. 1996 at NASA SEL showed team coverage gains; later replications were mixed (Regnell et al. found multiple perspectives did not always beat one).
- Source: https://www.cs.umd.edu/~mvz/handouts/emp_pbr.pdf

### M10. Specification quality control sampling (Gilb) and requirement smells

- What: Gilb's SQC samples one or two pages, checks them against a short rule set (clear, unambiguous, testable, no design in requirements), and counts major defects per page. The spec exits only below a threshold. Requirement-smell tools automate part of this check.
- New defect class: language defects such as vague terms, untestable criteria, passive voice hiding the actor. Simulation agents silently resolve these with guesses.
- Cost: 1-2 h per sample.
- Agent run: one agent per rule, each scanning sampled sections and counting violations. Output: majors per page with a confidence interval; above threshold, the plan returns to its author.
- Evidence: Gilb reports 20-80 majors per page in "approved" specs (secondary source). Smella reached 59% precision and 82% recall.
- Source: https://www.modernanalyst.com/Resources/Articles/tabid/115/ID/1235/Using-Extreme-Inspections-to-Significantly-Improve-Requirements-Practice.aspx ; https://arxiv.org/abs/1611.08847

### M11. Tabletop exercise / paper game day with injects

- What: a facilitator walks the operators through a scenario and injects events at set times ("the tracker is down", "a deploy half-finished"). Participants say what they would do using only the documented runbooks.
- New defect class: runbook and procedure gaps, plus missing operator information (no command exists to see X). AWS lists "procedures documented but never exercised" as an anti-pattern.
- Cost: 2-4 h.
- Difference from the scenario game: the inject timing is scripted and the operator may use only written runbooks and CLI help text. Any step needing tribal knowledge becomes a finding.
- Agent run: inject agent with a timed script; operator agent limited to the plan's runbook and `--help` text; scribe agent logs every "I would need to know..." moment.
- Evidence: standard in incident response; effectiveness evidence is practitioner-level.
- Source: https://docs.aws.amazon.com/wellarchitected/latest/framework/rel_testing_resiliency_game_days_resiliency.html

### M12. ATAM (Architecture Tradeoff Analysis Method)

- What: stakeholders build a utility tree of quality attributes (cost per merge, time to deploy, safety, recoverability). Evaluators trace each high-priority scenario through the architecture and record risks, sensitivity points and trade-off points.
- New defect class: attribute conflicts, such as a retry rule that improves recoverability while doubling spend.
- Cost: 3-4 days for a trained team plus stakeholders (SEI); a lightweight version takes about 1 day.
- Agent run: Agent 1 builds the utility tree from owner rules and memories. Agent 2 maps each leaf to plan mechanisms. Agent 3 finds mechanisms that serve one leaf while hurting another.
- Evidence: an SEI analysis of 18 ATAM reports found recurring risk themes; outcome evidence is case-based.
- Source: https://sei.cmu.edu/library/the-architecture-tradeoff-analysis-method

### M13. In-situ simulation / dry run on the real environment (medicine)

- What: hospitals run simulated patient emergencies inside a new unit before it opens, using real staff and equipment, to find latent safety threats.
- Evidence: one NICU programme found 164 latent safety threats before its 2009 opening. A new emergency department found more than 30 threats in 15 exercises. Reported yield is 1-7 threats per simulation.
- New defect class: environment threats that paper misses, such as permissions, paths, timers, real tracker field values and real repo sizes.
- Factory equivalent: run the planned engine in shadow mode on real cards and real repos, with the deploy and merge steps stubbed. This is cheap once a skeleton exists; it needs some code, so it fits a walking-skeleton stage.
- Cost: 4-16 h per exercise.
- Source: https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12021303/

### M14. Example mapping

- What: per story, capture rules (blue), concrete examples (green) and open questions (red) in a 25-30 minute time box. Too many red cards means the story is not ready.
- New defect class: rule contradictions and missing edge examples at the level of a single card or command, finer-grained than end-to-end flows.
- Cost: 0.5 h per story.
- Agent run: per plan feature, one agent writes rules and examples, a second tries to write an example that satisfies all rules and still looks wrong to the owner. Red-card count per feature serves as a per-feature readiness signal.
- Evidence: practitioner reports only.
- Source: https://cucumber.io/blog/example-mapping-introduction

### M15. EventStorming (big picture)

- What: map the domain as a timeline of past-tense domain events. Mark hotspots wherever participants disagree or do not know.
- New defect class: missing events and ownership gaps between subsystems, such as "card moved by human while job running": no actor handles that event.
- Cost: 4-8 h.
- Agent run: Agent 1 lists every event the plan produces or consumes. Agent 2 lists the events the real tracker and git history show actually occur, taken from logs. The diff between the two lists becomes the hotspot list.
- Evidence: practitioner reports only.
- Source: https://en.wikipedia.org/wiki/Event_storming

### Lower-yield or already covered

- Wizard-of-Oz (a hidden human plays the system): close to the current simulation. It adds value only when a human performs the engine's steps on real cards. Source: https://en.wikipedia.org/wiki/Wizard_of_Oz_experiment
- Film previs and BIM clash detection: these are the non-software equivalents of M2/M13, where a geometric or temporal model detects collisions before the expensive build. The 20% contract-value saving from BIM comes from a single modelled case. Previs savings are industry claims. Sources: https://core.ac.uk/download/342063568.pdf ; https://www.cgw.com/Publications/CGW/2002/Volume-25-Issue-7-July-2002-/the-power-of-previz.aspx
- Delphi and decision records: these produce agreement and traceability. They do not find defects.

## Part 2. Plan readiness: measuring the holes that remain

### Recommended readiness rule for the factory plan

The plan is ready when all three hold:

1. Capture-recapture estimate (C1 below), from 3 or more independent finder agents on the same scope: estimated remaining major defects ≤ 3, and the upper 95% bound ≤ 8.
2. Discovery-rate stop (C3): the last two finder rounds or scenario batches produced no new major finding in a new defect class.
3. Gilb sample density (C4): sampled plan sections score ≤ 1 major rule violation per page.

The thresholds are starting values. Calibrate them after the first build: compare the predicted remaining-defect count with the defects the build actually hit.

Failure mode: same-model agents share blind spots, which inflates overlap and makes the estimate too low. Read every estimate as a lower bound unless the finders differ in model, prompt and perspective.

### C1. Capture-recapture (Eick et al. 1992; Briand, El Emam, Freimut, Laitenberger 2000)

Ecologists use this method to count fish. Catch n1 fish, tag them, and release them. Then catch n2 fish and count the tagged ones among them (m). The population estimate is N = n1 × n2 / m. For plans, each independent reviewer acts as one "catch", and a finding both reviewers report counts as a recapture.

**Worked example (after false positives are removed and duplicates are matched by root cause).** Agent A found 23 real defects and agent B found 22. The table uses the Chapman estimator, N = (n1+1)(n2+1)/(m+1) − 1, which has less bias than the plain Lincoln–Petersen formula for small counts. The variance is (n1+1)(n2+1)(n1−m)(n2−m) / ((m+1)²(m+2)).

| Overlap k | Distinct found | Lincoln–Petersen N | Chapman N | 95% interval | Estimated remaining |
|---|---|---|---|---|---|
| 5 | 40 | 101 | 91 | 40–142 | ~51 (plan far from ready) |
| 10 | 35 | 51 | 49 | 35–64 | ~14 |
| 15 | 30 | 34 | 33.5 | 30–39 | ~3.5 |
| 18 | 27 | 28 | 28 | 27–31 | ~1 |

Read it this way. High overlap means both agents keep finding the same defects, so few remain. Low overlap means each agent sampled a small part of a large pool.

**Why the current run cannot use it.** Agents A and B covered disjoint scenario sets, so k = 0 by construction, and N = n1·n2/0 is undefined. The estimator assumes every finder has a non-zero chance to catch every defect in the scope.

**Design change that makes it valid:**

1. **Same scope.** Every finder gets the identical plan text and the identical scenario set. To keep disjoint coverage for breadth, stratify instead: split the scenarios into strata and run 2 or more finders on each stratum. Estimate N per stratum and sum the results.
2. **Independence.** Finders never see each other's output, and no finder sees the critic panel's earlier findings. Vary the model, the persona and the reading perspective (PBR roles, M9). Same-model LLM panels show strong error correlation: one study measured nine judges as worth about two independent votes. Positive correlation inflates k and biases N low.
3. **At least 3–4 finders.** Briand et al. found that with fewer than 4 inspectors no model is accurate enough, and estimates tend to fall too low. With 3 or more finders, use the heterogeneous-probability model Mh with the jackknife estimator, which they recommend. Wohlin and Runeson's detection profile method suits a smoothed cross-check.
4. **Matching rule before counting.** A matcher agent, separate from the finders, merges findings that share a root cause and the same plan clause. The false-positive checker runs before counting, because false positives inflate n1 and n2 and depress the overlap ratio.
5. **Count majors only.** Run the estimate on major findings, where major means it would cause a wrong action, data loss, a wrong deploy or an owner override. Minor wording findings have very different detection probabilities.

Evidence caveat: Padberg reports an average error of about 36% for curve-fitting estimators, with high variance. Treat N as an order-of-magnitude signal, not a count.

Sources: https://pure.ul.ie/en/publications/a-comprehensive-evaluation-of-capture-recapture-models-for-estima/ ; https://ehealthinformation.ca/web/default/files/wp-files/isern-98-11.pdf ; https://portal.research.lu.se/en/publications/defect-content-estimation-for-two-reviewers/ ; LLM error correlation: https://arxiv.org/pdf/2506.07962 (Kim et al., ICML 2025) and https://arxiv.org/pdf/2605.29800 (preprint, not peer reviewed)

### C2. Detection profile and curve fitting (Wohlin, Runeson)

For each defect, count how many finders detected it, sort the counts, and fit a curve. The curve's extrapolation past the single-detection defects estimates the defects nobody found. This works with 3 or more finders and needs no independence assumption between finders, although it still needs a shared scope.

Source: https://lup.lub.lu.se/record/ecdabe1d-b126-40f4-be11-3cb9d2e047ab

### C3. Discovery-rate saturation

Plot cumulative distinct major findings against scenario batches or finder rounds. When new findings per batch fall toward zero, the method has saturated. Saturation means this method is exhausted, not that the plan is clean. Qualitative research uses the same rule: Guest, Bunce and Johnson saw codes stabilise after 12 of 60 interviews, while cross-cultural studies needed 20–40.

This is the only valid measure for the current disjoint design. Track it per method: when one method saturates, switch to a method from Part 1 that targets a different defect class.

Source: https://studysites.sagepub.com/green_thorogood3e/study/Further%20reading/Field%20Methods-2006-Guest-59-82.pdf

### C4. Gilb Spec QC sampling and requirement-quality metrics

Sample one or two pages and check them against a fixed rule set. Count majors per page, extrapolate to the whole document, and exit only below a threshold. Gilb reports that specs marked "QA passed" still carry 20–80 majors per page. The threshold rule makes a page count a gate.

Automated requirement-smell detection can pre-screen pages, but expect false positives: Smella's precision was 59%.

Sources: https://www.modernanalyst.com/Resources/Articles/tabid/115/ID/1235/Using-Extreme-Inspections-to-Significantly-Improve-Requirements-Practice.aspx ; https://arxiv.org/abs/1611.08847

### C5. Definition of Ready and readiness checklists

A Definition of Ready is a team checklist that a story must pass before work starts. The Scrum community largely treats it as optional and as an anti-pattern when used as a gate, because it creates false clarity. It suits per-card entry in the factory, such as "card names acceptance criteria and target repo". It cannot measure whether the plan itself is complete.

Sources: https://mountaingoatsoftware.com/blog/the-dangers-of-a-definition-of-ready ; https://www.scrum.org/resources/blog/why-isnt-definition-ready-described-scrum-guide

### C6. Confidence calibration

Before each review round, record each finder's estimate of the remaining majors, or the owner's estimate. After the build, compare those estimates against the defects the build actually hit. Over several plans this shows whether the readiness threshold is trustworthy. Nothing was found that applies this to plan readiness specifically; it is an inference from forecasting practice.

### Unverified points

- The "prospective hindsight increases reasons by 30%" figure for pre-mortem appears only in secondary sources.
- The cost figures for ATAM, previs and BIM rest on the SEI's own description or on industry claims.
- The LLM error-correlation preprints from 2026 (arXiv 2605.29800, 2609.22512, 2610.01471) were seen as abstracts only.
- No source applies capture-recapture to LLM reviewer agents. The method transfers by analogy, and its independence assumption is the weakest link.
