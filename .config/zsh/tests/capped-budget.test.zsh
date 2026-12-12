#!/usr/bin/env zsh
# Requires the installed wrappers and a running systemd user manager.
set -e
source "${0:A:h:h}/capped.zsh"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/cap.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
export XDG_STATE_HOME=$tmp/state XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
ln -s "$XDG_RUNTIME_DIR/systemd" "$tmp/systemd"
ln -s "$XDG_RUNTIME_DIR/bus" "$tmp/bus"
export XDG_RUNTIME_DIR=$tmp
unset CAPPED_SCOPE CAP_ACTIVE

# Exercise install/reset without mutating either shared slice.
systemctl() {
  case $2 in
    daemon-reload|start) return 0 ;;
    set-property) print -r -- "$@" > "$tmp/$4" ;;
    *) command systemctl "$@" ;;
  esac
}

capped install >/dev/null
capped slice cpu=6 >/dev/null
capped slice mem=11 --default >/dev/null
grep -q 'CPUQuota=600%' "$tmp/capped.slice"
grep -qx 'CPUQuota=800%' "$XDG_CONFIG_HOME/systemd/user/capped.slice"
capped slice --playwright cpu=1 --default >/dev/null
grep -qx 'CPUQuota=100%' "$XDG_CONFIG_HOME/systemd/user/capped-playwright.slice"
capped scope cpu=3 --default >/dev/null
capped scope cpu=2 >/dev/null
if capped scope cpu=invalid 2>/dev/null; then exit 1; fi

probe='cat "/sys/fs/cgroup$(cut -d: -f3 /proc/self/cgroup)/cpu.max"'
[[ $(capped sh -c "$probe") == '200000 100000' ]]
[[ $(capped -c off sh -c "$probe") == 'max 100000' ]]
wrapper=$HOME/.local/capped-bin/zsh
[[ $("$wrapper" -c "$probe") == '200000 100000' ]]
capped reset >/dev/null
grep -q 'CPUQuota=800%' "$tmp/capped.slice"
grep -q 'MemoryMax=11G' "$tmp/capped.slice"
grep -q 'CPUQuota=100%' "$tmp/capped-playwright.slice"
[[ $("$wrapper" -c "$probe") == '300000 100000' ]]

# A stand-in CLI reports the cgroup it inherited without opening a browser.
print -rl -- '#!/bin/sh' 'cat /proc/self/cgroup' > "$tmp/playwright-cli"
chmod +x "$tmp/playwright-cli"
[[ $("$wrapper" -c 'command -v playwright-cli') == "$HOME/.local/capped-bin/playwright-cli" ]]
[[ $(PATH="$tmp:$PATH" "$HOME/.local/capped-bin/playwright-cli" list) == */capped.slice/capped-playwright.slice/*.scope ]]
print 'PASS: shared scope defaults, slice persistence, reset and Playwright routing'
