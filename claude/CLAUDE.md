@~/.config/opencode/AGENTS.md

# Claude Code

- Subagents: choose by job (`my:scout`, `my:researcher`, `my:reviewer`, `my:worker`, `my:e2e-verifier`) rather than built-in generic agents.
- Plugin skills: invoke by registered name (e.g., `my:find-docs`, `my:delegation`).

## Model aliases

When the user names a Claude model for a subagent, still choose the agent by the job, and explicitly pass both `model` and `effort` from this table (unless the user specifies another effort level). When no model is requested, leave both unset so the agent's own defaults apply.

Effort variants: low/medium/high/xhigh/max

| Alias  | `model`  | `effort` |
| ------ | -------- | -------- |
| Haiku  | `haiku`  | high     |
| Sonnet | `sonnet` | high     |
| Opus   | `opus`   | medium   |
