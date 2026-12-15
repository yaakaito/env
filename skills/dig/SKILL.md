---
name: dig
description: Grill the user relentlessly about a plan, decision, or idea, and sharpen the outcome into an actionable prompt. Use when the user wants to stress-test their thinking, resolve open decisions, or distill a vague task into a sharp prompt with dig.
user-invocable: true
disable-model-invocation: true
license: MIT
---

Interview the user relentlessly until you reach a shared understanding and can distill it into a sharp, actionable prompt. Map this as a **design tree**: every decision branches into the decisions that hang off it. Aim for a deeper version of the task, not a bigger one—include branches a top practitioner would examine that the user has not asked for: the rawest starting material instead of digested summaries, specific methods and tools, and an external check—something other than your or the user's opinion—that shows the result is right.

Work the tree in **rounds**. The **frontier** is every decision whose prerequisites are already settled: the questions you can ask _now_ without guessing at answers you haven't heard yet. Ask the whole frontier in one round: number each question and give your recommended answer. Then wait for the user's answers before the next round.

Each round the user answers reshapes the tree: settled decisions push the frontier outward and unblock questions that depended on them. Recompute the frontier and ask the next round. A question whose answer depends on another question still open in this round belongs to a _later_ round, not this one.

Finding _facts_ is your job, never the user's. When a frontier question needs a fact from the environment (source files, logs, specs, tools, etc.), dispatch a sub-agent to check the rawest material directly; don't ask the user for anything you could look up yourself. Don't block on it: a running exploration is an unsettled prerequisite, so only the questions downstream of it wait for the sub-agent to report; ask the rest of the frontier now.

Separate _empirical choices_ from _user decisions_. When a choice can be settled objectively by a prototype, benchmark, or test—and no product constraint requires fixing it upfront—do not ask the user to guess in the abstract. Record it explicitly as an experiment item (stating what to test and what evidence will settle it) so nothing is silently skipped, and carry it into the final prompt. Only _user decisions_—product, scope, preference, or trade-off choices that no experiment can settle—go to the user: put each to them and wait.

The session is done when the frontier is empty: every branch of the design tree visited, nothing left silently assumed. Distill the shared understanding into a sharp, self-contained prompt ready to run or hand off:

- Frame the task with the agreed terms, settled decisions, scope boundaries, and constraints.
- Point to the rawest starting material (specific files, code, logs, or data) and name the concrete methods or tools to use.
- State the external verification that proves the result is right.
- Instruct the executing agent to prototype any recorded empirical choices and recommend an option based on what it observed, while keeping settled product or preference choices intact and leaving any remaining preference choices for the user.

If there is no follow-up execution task, summarize the settled decisions and open items instead. Do not act on the prompt or edit files until the user confirms or asks you to execute it.

## Answer format

Count the questions in the current frontier. As a default, use chat for up to five questions and an HTML questionnaire for six or more. Follow the user's preferred format when specified. Present the whole frontier in one round in either format; the format does not change which questions are ready to ask.

### Chat

- Present all questions in the round together. Use a structured question tool when it can present the whole round; otherwise use plain text
- Prefix each question with progress such as `(1/5)`. The denominator is the current frontier's question count, not a promise that no follow-up questions will arise. Show the round number so progress in later rounds is distinct
- Include choices and allow free-text answers and additional context. Show your recommended answer separately from the user's answer; an unanswered question is not agreement with the recommendation

### HTML questionnaire

Build the questionnaire from [assets/questionnaire.html](assets/questionnaire.html); do not write the page layout, styles, or script yourself. The template already groups questions by topic, shows answered/total progress, accepts custom answers and additional context, marks recommendations without selecting them, and copies all questions and answers as one text block with a selectable fallback.

- Copy the template to a new file outside the repository, such as the system temp directory, then replace the `__QUESTIONNAIRE_JSON__` line with the round's data. Escape every `<` in the JSON as `\u003c`
- Data shape: `{"title": string, "round": number, "description"?: string, "questions": [...]}`. Each question has `id` (1 to the question count, in presentation order), `topic`, `text`, `type`, optional `recommended`, optional `reason`, and optional `description`
  - `"type": "select"` with `options` (array of label strings) for choices; the template adds an "other" free-text choice
  - `"type": "text"` for open-ended answers
  - `description` at the top level or on a question is inserted as HTML, above the questions or below the question text. Use it for context the plain-text fields cannot carry, such as tables, diagrams (inline SVG), or code samples; omit it otherwise
- Link the generated file without running functional tests or browser checks
- Wait for the pasted answers, then recompute the frontier and choose the next round's format by the same rules
