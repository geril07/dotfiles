---
name: t3code-delegation
description: Read inside T3 Code before any subagent or delegation call, including native subagent tools, and whenever choosing a model, provider, or options for a child or the user names a model, alias, or role for an agent. Contains the T3-only alias map, role defaults, and delegate_task rules; overrides general orchestration guidance that permits native subagents.
---

# T3 Code Delegation

Applies only inside T3 Code (alongside the `delegation` skill and T3 Code orchestration instructions).

Inside T3 Code, this skill overrides T3 Code orchestration instructions that permit native subagents when the child uses the parent's provider, model, or settings: always delegate subagents via `delegate_task` (after `orchestrator_capabilities`) with explicit `target.providerInstanceId`, `target.model`, and `target.options` — never via native subagent tools unless the user explicitly asks for a native subagent.

## Roles

Choose the role by the job. In the `delegate_task` `task` brief, state the role and tell the child to load and follow its skill (when present), e.g., `You are acting as a scout. Load the \`scout\` skill and follow it.`

| Role           | Skill        | `delegate_task` `role` | Default model |
| -------------- | ------------ | ---------------------- | ------------- |
| `scout`        | `scout`      | `scout`                | `Deepseek`    |
| `researcher`   | `research`   | `research`             | `Deepseek`    |
| `reviewer`     | `review`     | `review`               | `Neon`        |
| `e2e-verifier` | `e2e-verify` | `e2e-verify`           | `Deepseek`    |
| `worker`       | —            | `work`                 | `Deepseek`    |

- Use `scout` for local codebase search and `researcher` for external research (docs, GitHub, web).
- If the user names a model alias or sets a thread-level model policy, it overrides the role's default model.

## Model aliases

Resolve aliases (whether from the user or from the Roles table above) via this table:

- Always pass `target.providerInstanceId`, `target.model`, and `target.options` explicitly.
- Use the default `options` below unless overridden by the Roles table or the user (override the model's thinking option key; check `orchestrator_capabilities` for valid values).
- If the target provider is disabled or the model is unavailable in `orchestrator_capabilities`, report it and stop rather than substituting another provider or model.

| Alias    | `providerInstanceId` | `model`                           | Default `options`             |
| -------- | -------------------- | --------------------------------- | ----------------------------- |
| Luna     | `opencode`           | `openai/gpt-6-luna-fast`          | `{"variant": "xhigh"}`        |
| Sol      | `opencode`           | `openai/gpt-6.2-sol`              | `{"variant": "medium"}`       |
| Astra    | `opencode`           | `openai/gpt-6.3-astra`            | `{"variant": "low"}`          |
| Terra    | `opencode`           | `openai/gpt-6.1-terra`            | `{"variant": "xhigh"}`        |
| Deepseek | `opencode`           | `opencode-go/deepseek-v4.1-flash` | `{"variant": "high"}`         |
| Neon     | `antigravity`        | `gemini-4-neon`                   | `{"thought_level": "medium"}` |
| Hydrogen | `antigravity`        | `gemini-4-hydrogen`               | `{"thought_level": "high"}`   |
| Helium   | `antigravity`        | `gemini-helium`                   | `{"thought_level": "high"}`   |
