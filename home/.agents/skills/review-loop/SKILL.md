---
name: review-loop
description: Triage findings and run a review-fix cycle whenever calling a reviewer subagent (skip for review-only requests).
---

# Review loop

Coordinate an independent review and the disposition of its findings, whether fixes are applied directly or via a worker. Respect the user's authorization for delegation, changes, and verification: a request for review alone does not authorize fixes. Request only authorized checks and report required verification that remains unperformed. Follow `delegation` when working with agents; if delegation is unavailable, report the limitation.

## Review

1. If implementation is in progress (directly or via a worker), finish the change and run appropriate checks first. If the result already exists, review it directly. If a worker is blocked or interrupted, establish what was done before deciding how to continue.
2. Ask an independent reviewer to follow the `review` skill. Give it the original goal, applicable requirements and decisions, the exact result and review scope, and relevant verification evidence. Review a stable result; identify the reviewed state, including uncommitted changes, rather than relying on a branch name or commit alone.
3. Treat findings as input to a decision, not automatic instructions to fix everything.

## Triage

For each finding, consider the scenario, consequence, evidence, relationship to the task, and cost or risk of the change. Use the priorities defined by `review`; a priority alone does not decide disposition.

- **Fix now:** a violated requirement or a substantiated significant defect in the requested work, including a material risk caused or made reachable by the change. A low-impact issue in scope can also be worth fixing when the remedy is clear and does not alter agreed behavior.
- **Investigate:** an uncertain claim with a potentially material consequence. Ask the reviewer to clarify or safely reproduce it under `review`, or run a targeted check (directly or via the worker); distinguish an unresolved risk from a confirmed defect.
- **Defer or reject:** a low-impact issue whose fix is disproportionate or risky, an unrelated pre-existing issue, an optional improvement outside the task, or an incorrect finding. Give the reason; do not silently discard a material risk.
- **Ask the user:** a fix requires a product decision or expands the agreed scope. A serious out-of-scope issue that makes the result unsafe or unusable must be surfaced, not hidden behind completion.

Respect the user's decisions and project requirements. Create an issue or backlog entry only when requested or otherwise authorized.

## Correct and finish

Apply accepted findings — directly if you are implementing, or by sending them to the worker with the relevant requirements (asking it to fix them or explain a disagreement). Run the targeted checks needed for the changes and record the results.

Ask the reviewer to examine the fixes and their affected risks; broaden the review if the fix changed behavior or scope substantially. Repeat triage as needed. Stop and report unresolved blockers if iterations stop making progress. After three substantive review-fix rounds with unresolved blockers, pause and ask the user how to proceed; this is a checkpoint, not approval or automatic failure. Do not claim completion with accepted in-scope defects or required verification still outstanding.

Associate findings and verification evidence with the actual state reviewed or checked, including uncommitted changes. If relevant state has since changed, reassess affected findings and repeat only the authorized checks needed for the current result.

Use targeted checks during iteration. When the project or risk requires a full gate, run it once on the final result (via the worker when delegating); do not repeat it on an unchanged result. Report material findings and their disposition, verification results, and any remaining limitations.
