# Shared helpers for capped-bin wrappers. POSIX sh.

_capped_strip_path_dir() {
  _capped_old=$PATH
  PATH=
  while [ -n "$_capped_old" ]; do
    case $_capped_old in
      *:*) _capped_item=${_capped_old%%:*}; _capped_old=${_capped_old#*:} ;;
      *) _capped_item=$_capped_old; _capped_old= ;;
    esac
    if [ -n "$_capped_item" ] && [ "$_capped_item" = "$1" ]; then
      continue
    fi
    if [ -n "$PATH" ]; then
      PATH=$PATH:$_capped_item
    else
      PATH=$_capped_item
    fi
  done
  export PATH
}

_capped_id() {
  if command -v systemd-id128 >/dev/null 2>&1; then
    systemd-id128 new
  else
    printf '%s-%s\n' "$$" "$(date +%s)"
  fi
}

_capped_has_systemd() {
  command -v systemd-run >/dev/null 2>&1 &&
    command -v systemctl >/dev/null 2>&1 &&
    systemctl --user show-environment >/dev/null 2>&1
}

_capped_state_dir() {
  printf '%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}/capped"
}

_capped_global_off() {
  [ -n "${CAPPED_GLOBAL_OFF:-}" ] && return 0
  [ -e "$(_capped_state_dir)/global-off" ]
}
