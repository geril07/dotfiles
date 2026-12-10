# capped-bin

Agent shell entry point. Whitelisted apps get `~/.local/capped-bin/zsh` as
`$SHELL`; the agent itself is never put in a capped scope, only the
non-interactive shells it starts are.

- `zsh`: a non-interactive shell runs in a transient scope under `capped.slice`.
  Interactive shells run the real zsh untouched.
- `playwright-cli`: always runs in a transient scope under
  `capped-playwright.slice`, so its detached daemon and Chromium stay there.

The wrapper must stay named `zsh`: OpenCode, Claude Code, Antigravity and t3code
detect the shell type by the executable name. The real interpreter is still
`/usr/bin/zsh`.

Global off switch: `capped global off` creates
`~/.local/state/capped/global-off`; `capped global on` removes it, and
`capped global status` shows the state. `CAPPED_GLOBAL_OFF=1` does the same for
one launch. When it is set, the wrapper and the Playwright shim run the real
binary without a scope. It affects new shells only; existing scopes keep their
limits. `capped ...` is explicit and ignores the switch.

Nested shell scopes are prevented by `CAP_ACTIVE`; an active capped scope also
sets `CAPPED_SCOPE`, so `capped` does not nest another one.

Inside a capped scope the shim directory stays first on `PATH`, so a nested
`zsh` re-enters the shim (which then `exec`s the real shell) and
`playwright-cli` still reaches its own slice even when the caller has a real
one earlier on `PATH`.

Limits are read from these environment variables when set:

```text
CAPPED_CMD_MEMORY_HIGH=5G
CAPPED_CMD_MEMORY_MAX=6G
CAPPED_CMD_MEMORY_SWAP_MAX=2G
CAPPED_CMD_CPU_QUOTA=500%
CAPPED_CMD_TASKS_MAX=4096

CAPPED_PLAYWRIGHT_MEMORY_HIGH=3G
CAPPED_PLAYWRIGHT_MEMORY_MAX=4G
CAPPED_PLAYWRIGHT_MEMORY_SWAP_MAX=1G
CAPPED_PLAYWRIGHT_CPU_QUOTA=200%
CAPPED_PLAYWRIGHT_TASKS_MAX=1024
```

The aggregate budgets live in `capped.slice` and `capped-playwright.slice`,
installed by `capped install`. `capped.slice` also has `CPUWeight=50`, so the
whole agent workload yields to other user slices under contention; `CPUQuota`
is the hard ceiling.

Known gaps:

- Codex resolves the shell from passwd and ignores `$SHELL`; it is not covered.
- A program that calls `exec` without a shell is not capped unless its parent
  shell was already inside a scope.
- GUI apps must be fully restarted to pick up a new `$SHELL`; launching a second
  instance only activates the running one with its old environment.
