---
name: delegation
description: Delegate and coordinate work with subagents. Use when assigning or following up on delegated work, with or without orchestration.
---

# Delegation

Use the delegation and communication mechanisms available in the environment, within the user's authorization. Asking for one agent or task does not itself enable orchestration, authorize additional agents, or authorize work beyond that task. Use a specialized subagent matching the role when available; otherwise use a general-purpose subagent with the role's constraints and applicable skill (e.g., `review`, `e2e-verify`). If the user specifically requested an agent that is unavailable, report the limitation rather than silently substituting another.

## Assign

Give each agent a self-contained goal, exact target and scope, constraints, relevant decisions and sources, and observable completion criteria. Pass the user's task-specific instructions and any useful focus or response format. Reference the agent's role and applicable skills instead of repeating their general instructions.

Fresh agents do not have the parent's conversation. Include the context and current work state they need, point to relevant files by path, and ask for findings as paths and line references when appropriate. If a specification or reference file already exists, pass its path as the source of truth rather than rewriting it from memory. Pass agreed load-bearing artifacts (ASCII wireframes, diagrams, schemas, contracts, exact copy) verbatim or by file path — never paraphrase them into prose. Split work in parallel only where it is independent; assign one owner to overlapping edits or shared interfaces.

## Follow up

Respond to questions and blockers, and relay changed decisions to affected agents. Use the available communication method; if an agent cannot be contacted mid-run, account for the change when its result arrives. Continue an existing agent when appropriate and supported; otherwise brief a new one.

Assess each result against the goal, evidence, and actual work state. An agent's report alone is not proof of completion. Ask for clarification or appropriate verification when needed, and report material limitations. Before claiming the task complete, account for every required delegated result; report pending, failed, or unavailable work and its impact. A progress update may be sent while work is still running.
