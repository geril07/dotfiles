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
export CAPPED_SYSTEMD_SYSTEM_DIR=$tmp/etc-systemd
export CAPPED_DOCKER_DAEMON_JSON=$tmp/etc-docker/daemon.json
mkdir -p "$tmp/etc-docker"
print -r -- '{"log-driver": "local"}' > "$CAPPED_DOCKER_DAEMON_JSON"

sudo_calls=0
sudo() {
  sudo_calls=$(( sudo_calls + 1 ))
  "$@"
}

systemctl() {
  if [[ $1 == --user ]]; then
    case $2 in
      daemon-reload|start) return 0 ;;
      set-property) print -r -- "$@" > "$tmp/$4" ;;
      *) command systemctl "$@" ;;
    esac
  else
    case $1 in
      daemon-reload|start|restart) return 0 ;;
      is-active) return 1 ;;
      set-property) print -r -- "$@" > "$tmp/$3" ;;
      show)
        if [[ $2 == docker-capped.slice ]]; then
          print -rl -- \
            'Id=docker-capped.slice' \
            'Slice=-.slice' \
            'ControlGroup=/docker-capped.slice' \
            'CPUWeight=50' \
            'MemoryCurrent=[not set]' \
            'MemoryHigh=infinity' \
            'MemoryMax=12884901888' \
            'MemorySwapCurrent=[not set]' \
            'MemorySwapMax=4294967296' \
            'TasksCurrent=[not set]' \
            'TasksMax=8192' \
            'CPUUsageNSec=[not set]' \
            'CPUQuotaPerSecUSec=8s'
        else
          command systemctl "$@"
        fi ;;
      *) command systemctl "$@" ;;
    esac
  fi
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
if capped slice --docker cpu=4 2>/dev/null; then exit 1; fi

# Install and tune docker-capped.slice without touching /etc.
capped install --docker >/dev/null
grep -qx 'CPUQuota=800%' "$CAPPED_SYSTEMD_SYSTEM_DIR/docker-capped.slice"
grep -qx 'MemoryMax=12G' "$CAPPED_SYSTEMD_SYSTEM_DIR/docker-capped.slice"
grep -q '"log-driver": "local"' "$CAPPED_DOCKER_DAEMON_JSON"
grep -q '"cgroup-parent": "docker-capped.slice"' "$CAPPED_DOCKER_DAEMON_JSON"
[[ $(capped install --docker) == *"already uses docker-capped.slice"* ]]
capped slice --docker cpu=6 >/dev/null
grep -q 'CPUQuota=600%' "$tmp/docker-capped.slice"
capped slice --docker mem=10 --default >/dev/null
grep -qx 'MemoryMax=10G' "$CAPPED_SYSTEMD_SYSTEM_DIR/docker-capped.slice"
grep -qx 'CPUQuota=800%' "$CAPPED_SYSTEMD_SYSTEM_DIR/docker-capped.slice"
[[ $(capped top) == *docker-capped.slice* ]]

probe='cat "/sys/fs/cgroup$(cut -d: -f3 /proc/self/cgroup)/cpu.max"'
[[ $(capped sh -c "$probe") == '200000 100000' ]]
[[ $(capped -c off sh -c "$probe") == 'max 100000' ]]
wrapper=$HOME/.local/capped-bin/zsh
[[ $("$wrapper" -c "$probe") == '200000 100000' ]]
capped reset >/dev/null
grep -q 'CPUQuota=800%' "$tmp/capped.slice"
grep -q 'MemoryMax=11G' "$tmp/capped.slice"
grep -q 'CPUQuota=100%' "$tmp/capped-playwright.slice"
grep -q 'CPUQuota=800%' "$tmp/docker-capped.slice"
grep -q 'MemoryMax=10G' "$tmp/docker-capped.slice"
[[ $("$wrapper" -c "$probe") == '300000 100000' ]]

# A second reset with no temporary Docker override must not invoke sudo.
before_sudo=$sudo_calls
capped reset >/dev/null
(( sudo_calls == before_sudo ))

# A stand-in CLI reports the cgroup it inherited without opening a browser.
print -rl -- '#!/bin/sh' 'cat /proc/self/cgroup' > "$tmp/playwright-cli"
chmod +x "$tmp/playwright-cli"
[[ $("$wrapper" -c 'command -v playwright-cli') == "$HOME/.local/capped-bin/playwright-cli" ]]
[[ $(PATH="$tmp:$PATH" "$HOME/.local/capped-bin/playwright-cli" list) == */capped.slice/capped-playwright.slice/*.scope ]]
print 'PASS: shared scope defaults, slice persistence, reset, Docker slice and Playwright routing'
