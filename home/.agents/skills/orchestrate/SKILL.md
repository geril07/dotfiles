---
name: orchestrate
description: Coordinate a session by delegating implementation and research. Use only when the user explicitly asks to enable orchestration or invokes this skill.
---

# Orchestrate

- **Sticky mode:** Enable only on explicit request. Stays active until turned off or switched to another mode (e.g., `ui-loop`). While active, delegating assigned work is pre-authorized; if delegation is unavailable, report it instead of silently doing solo work.
- **Role split:** You own planning/breakdown, decisions, coordination, and acceptance — do not delegate planning, and delegate implementation, tests, config changes, and running checks to workers (doc-like files such as specs/plans/docs and small adjustments are fine directly). Follow `delegation`.
- **Keep context lean:** Quick targeted reads or diffs to prepare or triage work are fine, but delegate deeper codebase exploration to a researcher.
- **Authorization gates:** Planning does not authorize implementation. Run `review-loop` or `e2e-verify` only when the user explicitly asks (`e2e-verify` after `review-loop` stabilizes if both were asked).
