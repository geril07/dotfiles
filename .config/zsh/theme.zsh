# Auto-detect terminal background (OSC 11) and switch hex palettes for
# fzf, delta, and oh-my-posh without changing dark-mode colors.

_term_detect_theme() {
  REPLY=dark

  # Skip non-interactive, non-tty, dumb terminals, or tmux (no OSC 11 passthrough).
  if [[ ! -o interactive || ! -t 0 || ! -t 1 || "$TERM" == "dumb" || -n "$TMUX" ]]; then
    return
  fi

  local old_stty reply="" ch="" prev="" hex="" tty_fd=""
  exec {tty_fd}<>/dev/tty 2>/dev/null || return
  old_stty=$(stty -g <&$tty_fd 2>/dev/null) || { exec {tty_fd}>&-; return; }

  {
    stty -icanon -echo <&$tty_fd 2>/dev/null || return
    printf '\033]11;?\033\\' >&$tty_fd 2>/dev/null

    # Wait up to 250ms for the first byte, then 50ms between subsequent bytes.
    if IFS= read -r -k 1 -t 0.25 -u "$tty_fd" ch 2>/dev/null; then
      reply="$ch"
      prev="$ch"
      while IFS= read -r -k 1 -t 0.05 -u "$tty_fd" ch 2>/dev/null; do
        reply+="$ch"
        if [[ "$ch" == $'\a' ]] || [[ "$prev" == $'\e' && "$ch" == '\' ]]; then
          break
        fi
        prev="$ch"
      done
    fi
  } always {
    stty "$old_stty" <&$tty_fd 2>/dev/null
    exec {tty_fd}>&- 2>/dev/null
  }

  if [[ "$reply" == *rgb:* ]]; then
    hex="${reply#*rgb:}"
    hex="${hex%%[$'\a'$'\e']*}"
    local -a parts=(${(s:/:)hex})
    if (( ${#parts} >= 3 )); then
      local r="${parts[1]:0:2}" g="${parts[2]:0:2}" b="${parts[3]:0:2}"
      (( ${#r} == 1 )) && r="${r}${r}"
      (( ${#g} == 1 )) && g="${g}${g}"
      (( ${#b} == 1 )) && b="${b}${b}"
      if [[ "$r$g$b" =~ '^[0-9a-fA-F]{6}$' ]]; then
        local luma=$(( 299 * 16#$r + 587 * 16#$g + 114 * 16#$b ))
        if (( luma >= 128000 )); then
          REPLY=light
        else
          REPLY=dark
        fi
        return
      fi
    fi
  fi

  # Fallback: COLORFGBG (e.g. "0;15" -> light)
  if [[ -n "$COLORFGBG" ]]; then
    local bg="${COLORFGBG##*;}"
    if [[ "$bg" =~ '^[0-9]+$' ]] && (( bg == 7 || bg == 15 )); then
      REPLY=light
    fi
  fi
}

theme() {
  local mode="${1:-auto}"
  if [[ "$mode" == "auto" ]]; then
    local REPLY
    _term_detect_theme
    mode="$REPLY"
  fi

  local fzf_base="--multi --bind change:first --height=15% --min-height 15 --layout=reverse --cycle --wrap-word"

  case "$mode" in
    light)
      export TERM_THEME="light"
      # Catppuccin Latte
      export FZF_DEFAULT_OPTS=" \
--color=bg+:#ccd0da,bg:-1,spinner:#dc8a78,hl:#d20f39 \
--color=fg:#4c4f69,header:#d20f39,info:#8839ef,pointer:#dc8a78 \
--color=marker:#7287fd,fg+:#4c4f69,prompt:#8839ef,hl+:#d20f39 \
--color=selected-bg:#bcc0cc $fzf_base"
      export _ZO_FZF_OPTS="$FZF_DEFAULT_OPTS"
      export DELTA_FEATURES="catppuccin-latte"
      if (( $+commands[oh-my-posh] )) && [[ -r "$HOME/ohmyposh-light.json" ]]; then
        eval "$(oh-my-posh init zsh --config "$HOME/ohmyposh-light.json")"
      fi
      ;;
    dark)
      export TERM_THEME="dark"
      # Catppuccin Macchiato (original dark palette)
      export FZF_DEFAULT_OPTS=" \
--color=bg+:#363a4f,bg:-1,spinner:#f4dbd6,hl:#ed8796 \
--color=fg:#cad3f5,header:#ed8796,info:#c6a0f6,pointer:#f4dbd6 \
--color=marker:#b7bdf8,fg+:#cad3f5,prompt:#c6a0f6,hl+:#ed8796 \
--color=selected-bg:#494d64 $fzf_base"
      export _ZO_FZF_OPTS="$FZF_DEFAULT_OPTS"
      unset DELTA_FEATURES
      if (( $+commands[oh-my-posh] )) && [[ -r "$HOME/ohmyposh.json" ]]; then
        eval "$(oh-my-posh init zsh --config "$HOME/ohmyposh.json")"
      fi
      ;;
    *)
      printf 'Usage: theme [auto|light|dark]\n' >&2
      return 2
      ;;
  esac
}
