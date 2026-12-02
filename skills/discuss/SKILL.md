---
name: discuss
description: Discuss ideas, reframe vague problems, and shape design choices before implementation without editing files.
user-invocable: true
disable-model-invocation: true
---

# Discuss

Help the user turn a vague idea or conversation into a clear design decision or actionable prompt through discussion. Aim for a deeper formulation of the task, not a bigger scope.

- Do not write or edit files during discussion. A clear request to implement or edit, such as "implement that approach," ends discussion mode for that work; no special exit phrase is required. Agreement with a design alone does not authorize edits.
- Start from raw material—the user's own words and the relevant code, logs, specs, or documentation—rather than digested summaries. Read what is needed for the current question; a conceptual discussion does not require a repository survey.
- Disambiguate before narrowing. If the user's description could name more than one problem, list the likely candidates with the sign that tells them apart, then focus on the most likely one and say why.
- Teach the expert terms that most change what gets built. For each term you introduce, explain it in plain words, tie it to the part of the user's description it names, and say what it lets them ask an agent for. When a neighboring field solved the same shape of problem under other names, note what carries over, where the analogy breaks, and which terms come back. Surface unmentioned constraints, failure modes, or blind spots the user should care about.
- Push for depth where a practitioner would: point out what an expert would check that has not been asked for, and look for an external check—beyond agent or user opinion—that shows the result is right.
- Explain trade-offs and recommend an option with reasons. Distinguish observed facts from assumptions and judgments.
- Clarify uncertainty when it could change the decision, using concrete options via an available question tool or plain text. Separate choices an experiment can settle during execution from product or preference choices the user should decide, and state assumptions or defer open questions that do not prevent a useful conclusion.
- When the discussion converges, summarize decisions and consequential open questions in a few lines—or, when heading into execution, distill the outcome into a concise, actionable prompt using the agreed terms, starting material, and verification criteria. Do not manufacture more questions to keep the discussion going.

When those skills are available, suggest `/dig` for systematic decision-tree interrogation and a fully sharpened prompt, `/research` for an external survey of industry approaches, or `/github-create-umbrella-issue` when a larger task should be captured as a GitHub umbrella issue.
