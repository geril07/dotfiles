## Model aliases

When the user names a model by alias, use this table. Pass it to `subagent` as `model: "provider/model#variant"`.
An alias in the request counts as an explicit model request.
The alias selects only the model. Choose the agent by the job: researcher for research, worker for implementation, and so on. Use `general` only when the user names it.
Use the default thinking level below unless the user specifies another level.
When no model is requested, leave `model` unset so the configured agent default applies.

| Alias    | Model                             | Default thinking |
| -------- | --------------------------------- | ---------------- |
| Luna     | `openai/gpt-6-luna`               | xhigh            |
| Astra    | `openai/gpt-6.3-astra`            | medium           |
| Deepseek | `opencode-go/deepseek-v4.1-flash` | high             |
