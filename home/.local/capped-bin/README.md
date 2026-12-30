# capped

Source `~/.config/zsh/capped.zsh` (already in `.zshrc`) and run `capped install`
once to install the two systemd user slices. `setup.sh` does this automatically.

```zsh
capped scope                       # current and saved limits for new jobs
capped slice                       # shared budget, including Playwright
capped slice --playwright          # browser budget within that budget
capped slice --docker              # system-wide Docker container budget
capped scope cpu=4                 # temporary, only affects future jobs
capped scope cpu=5 --default       # save and apply this setting
capped slice cpu=6                 # immediately affects all capped jobs
capped slice --playwright cpu=2 --default
capped slice --docker cpu=6        # temporary Docker limit (uses sudo)
capped slice --docker mem=10G --default
capped install --docker            # install docker-capped.slice + daemon.json (uses sudo)
capped reset                       # discard temporary scope and slice settings
capped -c 3 pnpm build             # override for one job
capped -c off make                 # only the shared CPU ceiling applies
capped top -w                      # live kernel limits and usage
capped ps                          # scopes and private tmux directories
capped tune --unit <unit> cpu=3    # adjust one running job
```

`cpu=5` means 500% CPU time, not pinning to five cores. `mem`, `high` and
`swap` take sizes like `6G` (bare integers mean GiB). `high` throttles before
the hard `mem` limit. `swap=0` disables swap. `off` removes a limit. `tasks`
and `cpuweight` are also configurable.

Saved settings live in `$XDG_STATE_HOME/capped` (default `~/.local/state/capped`).
Temporary overrides live in `$XDG_RUNTIME_DIR/capped` until reset or the user
runtime directory is cleared, e.g. on reboot. `--default` saves only the
specified keys. Reset doesn't change individual running scopes or the global
switch. `capped install` regenerates the slice files from saved settings.

`capped top` shows memory PSI (`full avg10`) for each slice and scope.
With `systemd-oomd` running, only the shared `capped.slice` requests monitoring:
above 25% for 10s, oomd can kill a descendant workload, including Playwright.
The duration override requires systemd 257+. Check `oomctl dump` for active
policies. New scopes use `OOMPolicy=kill` so a kernel OOM kills the group
instead of leaving workers behind.

## Automatic shells

Agent shell entry points. Whitelisted apps get `~/.local/capped-bin/bash` (or
`~/.local/capped-bin/zsh`) as `$SHELL`; the agent itself is never put in a
capped scope, only the non-interactive shells it starts are.

- `bash`, `zsh`: a non-interactive shell runs in a transient scope under
  `capped.slice`; the real interpreter is `/usr/bin/bash` or `/usr/bin/zsh`.
  Interactive shells run the real shell untouched.
- `playwright-cli`: always runs in a transient scope under
  `capped-playwright.slice`, so its detached daemon and Chromium stay there.

Each wrapper must be named for the shell it starts (`bash` or `zsh`): OpenCode,
Claude Code, Antigravity and t3code detect the shell type by the executable
name. `shell-wrapper` itself takes the shell name as its first argument.

T3 Code's launcher keeps `SHELL=/bin/zsh` and `T3CODE_TERMINAL_SHELL=/bin/zsh`
for the integrated terminal rather than exporting the wrapper globally. Agents
cap their shells through their own settings: OpenCode `shell`, Pi `shellPath`,
and Claude `CLAUDE_CODE_SHELL`. Antigravity ignores `$SHELL` and runs commands
as `bash -c`; its T3 provider still sets `SHELL`, but the `~/.local/bin/agy`
wrapper from `bin/agy` prepends `capped-bin` to `PATH` so that `bash` resolves
to the capped shim. OpenCode Desktop uses the session's `/bin/zsh` for its
terminal; its config `shell` caps only the shell tool.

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

Manual and automatic jobs use the same `capped scope` settings and private
tmux server directories. To reconnect from another shell, use the directory
from `capped ps`: `env -u TMUX TMUX_TMPDIR=<dir> tmux attach`. Explicit
`capped --shared-tmux` uses the caller's server, whose processes may be
outside the budget.

## Docker

Docker containers are spawned by the system `dockerd` service, outside the
user's `capped.slice`. Run `capped install --docker` once (requires `sudo`) to
install `/etc/systemd/system/docker-capped.slice` and set
`"cgroup-parent": "docker-capped.slice"` in `/etc/docker/daemon.json`.

- All containers inherit `docker-capped.slice` independently of `capped.slice`
  (default mirrors `capped.slice`: `cpu=8`, `mem=12G`, `swap=4G`, `tasks=8192`,
  `cpuweight=50`). `dockerd` itself stays in `system.slice/docker.service`.
- Tune live with `capped slice --docker ...` (prompts for `sudo`); `capped top`
  reads `docker-capped.slice` without `sudo`.
- `capped reset` resets `docker-capped.slice` only when a temporary override is
  present in `$XDG_RUNTIME_DIR/capped/docker-capped.slice`.
- `capped global off` does not affect Docker's `cgroup-parent`; use
  `capped slice --docker cpu=off mem=off` or `docker run --cgroup-parent=system.slice`.

Known gaps:

- Codex resolves the shell from passwd and ignores `$SHELL`; it is not covered.
- A program that calls `exec` without a shell is not capped unless its parent
  shell was already inside a scope.
- GUI apps must be fully restarted to pick up a new `$SHELL`; launching a second
  instance only activates the running one with its old environment.
