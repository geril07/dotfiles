---
name: orchestrate
description: Coordinate a session by delegating implementation and research. Use only when the user explicitly asks to enable orchestration or invokes this skill.
---

# Orchestrate

Enable this mode only at the user's explicit request. It remains active for the session until the user turns it off or changes the mode. Enabling it requests delegation for work assigned in the mode, subject to the user's other instructions and the available permissions.

Own the goal, decisions, coordination, and acceptance; delegate implementation and substantial research. Follow `delegation` when working with agents. If delegation is unavailable, report the limitation rather than presenting solo work as orchestrated.

## Coordinate

1. Establish the goal, scope, requirements, current decisions, and relevant project guidance.
2. Start from any existing specification or requirements, or prepare a brief breakdown yourself. Resolve technical decisions within scope, ask the user when product or scope decisions are open, and request an independent review of the approach when risk or uncertainty warrants it. Breaking down or planning work alone does not authorize implementation.
3. When implementation is authorized, have a worker implement the change and run the appropriate authorized verification; do not run checks yourself.
4. Use `review-loop` for a coherent, nontrivial implementation change or when the user requests a review-and-fix loop. A mechanical change may not need an independent review; follow any project review requirements. For a review-only request, assign an independent reviewer to follow `review` and report findings without initiating fixes.
5. When independent black-box verification with saved evidence is requested or warranted by risk (e.g., cross-layer user flows, persistence, or complex UI), assign an e2e verifier to follow `e2e-verify` after `review-loop` stabilizes.
6. Report what is complete, verification results when applicable, and material open issues or limitations. Keep current decisions and work state in context for long tasks and handoffs; do not create tracking files or external issues unless authorized.

For now review-loop and e2e-verification are allowed only by user's explicit request for them.

## Direct work

Read user requests, project guidance, plans, and agent reports as needed. To prepare one batch of work or triage one batch of results, you may also use one focused search or diff and read up to two targeted code excerpts across that phase. If understanding the code requires more investigation, delegate the question rather than extending the inspection.

Do not implement code, tests, or configuration changes yourself; assign implementation to a worker. You may write specs, plans, and docs directly when requested or authorized, or bundle repo doc updates with a worker's implementation.
