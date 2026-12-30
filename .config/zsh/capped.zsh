# Both interactive commands and the non-interactive wrapper load this module.
# Read overrides on each launch so already-running clients see changes.
_capped_load() {
  case $1 in
    scope) budget=(cpu 5 high off mem 6G swap 2G tasks 4096 cpuweight off) ;;
    capped.slice|docker-capped.slice) budget=(cpu 8 high off mem 12G swap 4G tasks 8192 cpuweight 50) ;;
    capped-playwright.slice) budget=(cpu 2 high off mem 4G swap 1G tasks 1024 cpuweight off) ;;
  esac
  local file key value
  saved_file=${XDG_STATE_HOME:-$HOME/.local/state}/capped/$1
  runtime_file=${XDG_RUNTIME_DIR:-/run/user/$UID}/capped/$1
  for file in "$saved_file" "$runtime_file"; do
    if [[ -f $file ]]; then
      while IFS='=' read -r key value; do
        [[ -n $key && -n ${budget[$key]} ]] || return 1
        budget[$key]=$value
      done < "$file" || return
    fi
    if [[ $file == $saved_file ]]; then
      saved=( "${(@kv)budget}" )
    fi
  done
}

_capped_size() {
  local v=$1
  if [[ $v == off || $v == 0 ]]; then
    print -r -- infinity
  elif [[ $v == <-> ]]; then
    print -r -- "${v}G"
  else
    print -r -- "$v"
  fi
}

_capped_swap_size() {
  local v=$1
  if [[ $v == off ]]; then
    print -r -- infinity
  elif [[ $v == 0 ]]; then
    print -r -- 0
  elif [[ $v == <-> ]]; then
    print -r -- "${v}G"
  else
    print -r -- "$v"
  fi
}

_capped_cpu() {
  local q=$1
  if [[ $q == off || $q == 0 ]]; then
    print -r -- ''
  elif [[ $q == <1->% ]]; then
    print -r -- "$q"
  elif [[ $q == <-> ]]; then
    print -r -- "$(( q * 100 ))%"
  else
    print -u2 "capped: invalid CPU quota: $q (use 8, 800%, or off)"
    return 1
  fi
}

# systemd prints byte counts; infinity and [not set] mean something else.
_capped_human_bytes() {
  local v=$1 suffix
  local -i base w t
  if [[ -z $v || $v == '[not set]' ]]; then
    print -r -- '-'
    return
  elif [[ $v == infinity ]]; then
    print -r -- 'inf'
    return
  elif [[ $v != <-> ]]; then
    print -r -- "$v"
    return
  fi
  if (( v >= 1073741824 )); then
    base=1073741824; suffix=G
  elif (( v >= 1048576 )); then
    base=1048576; suffix=M
  elif (( v >= 1024 )); then
    base=1024; suffix=K
  else
    print -r -- "$v"
    return
  fi
  w=$(( v / base ))
  t=$(( (v % base) * 10 / base ))
  if (( t == 0 || w >= 10 )); then
    print -r -- "${w}${suffix}"
  else
    print -r -- "${w}.${t}${suffix}"
  fi
}

# Integer tenths to "5" or "5.6".
_capped_tenths() {
  local -i t=$1
  (( t < 0 )) && t=0
  if (( t % 10 == 0 )); then
    print -r -- "$(( t / 10 ))"
  else
    print -r -- "$(( t / 10 )).$(( t % 10 ))"
  fi
}

# Live CPU ceiling from the unit's quota; the kernel enforces the same number.
_capped_quota_cores() {
  local v=$1 part
  local -i us=0
  if [[ -z $v || $v == '[not set]' || $v == infinity ]]; then
    print -r -- 'off'
    return
  fi
  for part in ${(s: :)v}; do
    case $part in
      *ms) us=$(( us + ${part%ms} * 1000 )) ;;
      *min) us=$(( us + ${part%min} * 60000000 )) ;;
      *h) us=$(( us + ${part%h} * 3600000000 )) ;;
      *s) us=$(( us + ${part%s} * 1000000 )) ;;
      *) print -r -- "$v"; return ;;
    esac
  done
  _capped_tenths $(( us / 100000 ))
}

_capped_print_props() {
  local line k v
  while IFS= read -r line; do
    if [[ -z $line ]]; then
      print -r -- ''
      continue
    fi
    k=${line%%=*}
    v=${line#*=}
    case $k in
      MemoryCurrent|MemoryHigh|MemoryMax|MemorySwapCurrent|MemorySwapMax)
        v=$(_capped_human_bytes "$v") ;;
    esac
    print -r -- "$k=$v"
  done
}

_capped_tmux_dir() {
  print -r -- "${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/capped-tmux-${1%.scope}"
}

# Include jobs started before the scope prefix changed.
_capped_units() {
  local u
  local -a out=()
  for u in ${(f)"$(systemctl --user list-units 'capped-*.scope' 'agent-*.scope' --state=active --no-legend --plain 2>/dev/null | awk '{print $1}')"}; do
    [[ "$(systemctl --user show "$u" -p Description --value 2>/dev/null)" == capped\ * ]] && out+=( "$u" )
  done
  (( ${#out} )) && print -r -l -- "${out[@]}"
}

_capped_current_unit() {
  local state_dir=${XDG_CACHE_HOME:-$HOME/.cache}/capped

  if [[ -n $CAPPED_SCOPE ]] && systemctl --user is-active --quiet "$CAPPED_SCOPE"; then
    print -r -- "$CAPPED_SCOPE"
    return 0
  fi

  local -a units
  units=(${(f)"$(_capped_units)"})
  if (( ${#units} > 1 )); then
    print -u2 'capped: multiple active scopes; use --unit:'
    print -u2 -l -- "${units[@]}"
    return 1
  fi

  if [[ -r $state_dir/last ]]; then
    local u=$(<"$state_dir/last")
    if systemctl --user is-active --quiet "$u"; then
      print -r -- "$u"
      return 0
    fi
  fi

  if (( ${#units} == 1 )); then
    print -r -- "${units[1]}"
    return 0
  fi

  print -u2 'capped: no active capped scope'
  return 1
}

_capped_tune() {
  local unit=
  local -a props=()
  local q t

  while (( $# )); do
    case $1 in
      --unit)
        (( $# >= 2 )) || { print -u2 'capped tune: --unit requires a value'; return 2; }
        unit=$2; shift 2 ;;
      --) shift; break ;;
      mem=*) props+=( "MemoryMax=$(_capped_size "${1#mem=}")" ); shift ;;
      high=*) props+=( "MemoryHigh=$(_capped_size "${1#high=}")" ); shift ;;
      swap=*) props+=( "MemorySwapMax=$(_capped_swap_size "${1#swap=}")" ); shift ;;
      cpu=*) q=$(_capped_cpu "${1#cpu=}") || return; props+=( "CPUQuota=$q" ); shift ;;
      cpuweight=*)
        q=${1#cpuweight=}
        if [[ $q == off || $q == 0 ]]; then
          props+=( 'CPUWeight=' )
        elif [[ $q == <-> ]]; then
          props+=( "CPUWeight=$q" )
        else
          print -u2 "capped tune: invalid cpuweight: $q (use 1-10000 or off)"
          return 2
        fi
        shift ;;
      tasks=*) t=${1#tasks=}; [[ $t == off ]] && t=infinity; props+=( "TasksMax=$t" ); shift ;;
      *) print -u2 "capped tune: unknown property: $1"; return 2 ;;
    esac
  done

  if [[ -z $unit ]]; then
    unit=$(_capped_current_unit) || return
  fi
  [[ $unit != *.scope ]] && unit="${unit}.scope"
  systemctl --user is-active --quiet "$unit" || {
    print -u2 "capped tune: $unit is not active"
    return 1
  }

  if (( ${#props} == 0 )); then
    systemctl --user show "$unit" \
      -p Id,CPUWeight,MemoryCurrent,MemoryHigh,MemoryMax,MemorySwapMax,CPUQuotaPerSecUSec,TasksCurrent,TasksMax,OOMPolicy |
      _capped_print_props
    return
  fi

  systemctl --user set-property --runtime "$unit" "${props[@]}" || return
  systemctl --user show "$unit" \
    -p Id,CPUWeight,MemoryCurrent,MemoryHigh,MemoryMax,MemorySwapMax,CPUQuotaPerSecUSec,TasksCurrent,TasksMax,OOMPolicy |
    _capped_print_props
}

_capped_ps() {
  local -a units
  units=(${(f)"$(_capped_units)"})
  if (( ${#units} == 0 )); then
    print -r -- 'no active capped scopes'
    return 0
  fi
  local u d
  for u in "${units[@]}"; do
    d=$(_capped_tmux_dir "$u")
    if [[ -d $d ]]; then
      print -r -- "$u  (tmux: TMUX_TMPDIR=$d)"
    else
      print -r -- "$u"
    fi
  done
  print -r -- 'use: capped top, or capped tune --unit <unit>'
}

_capped_top_render() {
  local show_now=$1

  local -a slices=( capped.slice capped-playwright.slice )
  local -a scopes=( ${(f)"$(_capped_units)"} )
  scopes=( ${scopes:#} )
  local -a all=( "${slices[@]}" "${scopes[@]}" )
  local props=Id,Slice,ControlGroup,CPUWeight,MemoryCurrent,MemoryHigh,MemoryMax
  props+=,MemorySwapCurrent,MemorySwapMax,TasksCurrent,TasksMax,CPUUsageNSec,CPUQuotaPerSecUSec

  local -A d=()
  local out line u=
  out=$(systemctl --user show "${all[@]}" -p "$props" 2>/dev/null)
  for line in ${(f)out}; do
    if [[ -z $line ]]; then
      u=
      continue
    fi
    [[ $line == Id=* ]] && u=${line#Id=}
    [[ -n $u ]] && d[$u:${line%%=*}]=${line#*=}
  done

  local has_docker_slice=0
  local docker_unit_file=${CAPPED_SYSTEMD_SYSTEM_DIR:-/etc/systemd/system}/docker-capped.slice
  if [[ -f $docker_unit_file ]]; then
    has_docker_slice=1
    u=
    out=$(systemctl show docker-capped.slice -p "$props" 2>/dev/null)
    for line in ${(f)out}; do
      if [[ -z $line ]]; then
        u=
        continue
      fi
      [[ $line == Id=* ]] && u=${line#Id=}
      [[ -n $u ]] && d[$u:${line%%=*}]=${line#*=}
    done
  fi

  local -a e_unit=() e_indent=()
  local parent s
  for parent in "${slices[@]}"; do
    e_unit+=( "$parent" )
    e_indent+=( '' )
    for s in "${scopes[@]}"; do
      if [[ ${d[$s:Slice]:-} == $parent ]]; then
        e_unit+=( "$s" )
        e_indent+=( '  ' )
      fi
    done
  done
  for s in "${scopes[@]}"; do
    if [[ -z ${d[$s:Slice]:-} ]]; then
      e_unit+=( "$s" )
      e_indent+=( '  ' )
    fi
  done
  if (( has_docker_slice )); then
    e_unit+=( docker-capped.slice )
    e_indent+=( '' )
  fi

  local -i now_us=0 dt_us=0 delta
  local etime=${EPOCHREALTIME:-} frac
  if [[ -n $etime ]]; then
    frac=${etime#*.}
    frac=${frac[1,6]}
    while (( ${#frac} < 6 )); do
      frac+=0
    done
    now_us=$(( ${etime%%.*} * 1000000 + frac ))
  fi
  [[ -n $_capped_top_at && $_capped_top_at != 0 ]] && dt_us=$(( now_us - _capped_top_at ))

  local -a r_name=() r_cpu=() r_now=() r_w=() r_mem=() r_high=() r_swap=() r_tasks=() r_psi=()
  local cg psi kind avg rest
  local -i i
  local cpu mem memmax high swap swapmax tasks tasksmax weight now cpuns
  for (( i = 1; i <= ${#e_unit}; i++ )); do
    u=${e_unit[i]}
    cpu=$(_capped_quota_cores "${d[$u:CPUQuotaPerSecUSec]:-}")
    mem=$(_capped_human_bytes "${d[$u:MemoryCurrent]:-}")
    memmax=$(_capped_human_bytes "${d[$u:MemoryMax]:-}")
    high=$(_capped_human_bytes "${d[$u:MemoryHigh]:-}")
    swap=$(_capped_human_bytes "${d[$u:MemorySwapCurrent]:-}")
    swapmax=$(_capped_human_bytes "${d[$u:MemorySwapMax]:-}")
    tasks=${d[$u:TasksCurrent]:-}
    tasksmax=${d[$u:TasksMax]:-}
    [[ -z $tasks || $tasks == '[not set]' ]] && tasks=-
    [[ -z $tasksmax || $tasksmax == '[not set]' ]] && tasksmax=-
    weight=${d[$u:CPUWeight]:-}
    [[ -z $weight || $weight == '[not set]' ]] && weight=-

    now=-
    if (( show_now )); then
      cpuns=${d[$u:CPUUsageNSec]:-}
      if [[ $cpuns == <-> && -n ${_capped_top_prev[$u]:-} && $dt_us -gt 0 ]]; then
        delta=$(( cpuns - _capped_top_prev[$u] ))
        (( delta < 0 )) && delta=0
        now=$(_capped_tenths $(( delta / 1000 * 10 / dt_us )))
      fi
      [[ $cpuns == <-> ]] && _capped_top_prev[$u]=$cpuns
    fi

    r_name+=( "${e_indent[i]}${u}" )
    r_cpu+=( "$cpu" )
    r_now+=( "$now" )
    r_w+=( "$weight" )
    r_mem+=( "$mem/$memmax" )
    r_high+=( "$high" )
    r_swap+=( "$swap/$swapmax" )
    r_tasks+=( "$tasks/$tasksmax" )
    cg=${d[$u:ControlGroup]:-}
    psi=-
    if [[ -n $cg && -r "/sys/fs/cgroup$cg/memory.pressure" ]]; then
      while read -r kind avg rest; do
        if [[ $kind == full && $avg == avg10=* ]]; then
          psi="${avg#avg10=}%"
          break
        fi
      done < "/sys/fs/cgroup$cg/memory.pressure" 2>/dev/null
    fi
    r_psi+=( "$psi" )
  done

  local -i nw=4
  for u in "${r_name[@]}"; do
    (( ${#u} > nw )) && nw=${#u}
  done

  local gstate=on
  [[ -e $(_capped_global_file) || -n ${CAPPED_GLOBAL_OFF:-} ]] && gstate=off
  print -r -- "capped  global=$gstate  scopes=${#scopes}  $(date '+%H:%M:%S')"
  print -r -- ''
  if (( show_now )); then
    printf "%-${nw}s  %-5s  %-5s  %-6s  %-13s %-5s  %-11s %-7s %s\n" \
      UNIT CPU NOW WEIGHT MEM HIGH SWAP PSI TASKS
    for (( i = 1; i <= ${#r_name}; i++ )); do
      printf "%-${nw}s  %-5s  %-5s  %-6s  %-13s %-5s  %-11s %-7s %s\n" \
        "${r_name[i]}" "${r_cpu[i]}" "${r_now[i]}" "${r_w[i]}" \
        "${r_mem[i]}" "${r_high[i]}" "${r_swap[i]}" "${r_psi[i]}" "${r_tasks[i]}"
    done
  else
    printf "%-${nw}s  %-5s  %-6s  %-13s %-5s  %-11s %-7s %s\n" \
      UNIT CPU WEIGHT MEM HIGH SWAP PSI TASKS
    for (( i = 1; i <= ${#r_name}; i++ )); do
      printf "%-${nw}s  %-5s  %-6s  %-13s %-5s  %-11s %-7s %s\n" \
        "${r_name[i]}" "${r_cpu[i]}" "${r_w[i]}" \
        "${r_mem[i]}" "${r_high[i]}" "${r_swap[i]}" "${r_psi[i]}" "${r_tasks[i]}"
    done
  fi
  print -r -- ''
  print -r -- 'cpu: cores; now: cores used since last refresh; memory and swap: current/max; PSI: memory full avg10'

  (( now_us > 0 )) && _capped_top_at=$now_us
}

_capped_top() {
  local watch=0 interval=2
  while (( $# )); do
    case $1 in
      -h|--help)
        print -r -- 'usage: capped top [-w|--watch [SECONDS]] [-n|--interval SECONDS]'
        return 0 ;;
      -w|--watch)
        watch=1
        shift
        if [[ $1 == <-> ]]; then
          interval=$1
          shift
        fi ;;
      -n|--interval)
        (( $# >= 2 )) || { print -u2 'capped top: --interval requires a value'; return 2; }
        interval=$2
        shift 2 ;;
      *)
        print -u2 "capped top: unknown option: $1"
        return 2 ;;
    esac
  done

  if [[ $interval != <-> ]] || (( interval < 1 )); then
    print -u2 'capped top: interval must be a positive number of seconds'
    return 2
  fi

  typeset -gA _capped_top_prev=()
  typeset -g _capped_top_at=''
  zmodload zsh/datetime 2>/dev/null

  if (( ! watch )) || [[ ! -t 1 ]]; then
    _capped_top_render 0
    return
  fi

  (
    print -rn -- $'\e[2J\e[H'
    while true; do
      print -rn -- $'\e[H\e[J'
      _capped_top_render 1
      sleep "$interval"
    done
  )
  print -r -- ''
}

_capped_global_file() {
  print -r -- "${XDG_STATE_HOME:-$HOME/.local/state}/capped/global-off"
}

_capped_global() {
  local action=${1:-status}
  local file=$(_capped_global_file)
  case $action in
    off)
      mkdir -p -- "${file:h}" || return
      : >| "$file" || return
      print -r -- "capped: global off ($file)"
      ;;
    on)
      rm -f -- "$file" || return
      print -r -- 'capped: global on'
      ;;
    status)
      if [[ -e $file ]]; then
        print -r -- "capped: global off ($file)"
      elif [[ -n ${CAPPED_GLOBAL_OFF:-} ]]; then
        print -r -- 'capped: global off (CAPPED_GLOBAL_OFF in this shell)'
      else
        print -r -- 'capped: global on'
      fi
      _capped_ps
      ;;
    *)
      print -u2 'usage: capped global on|off|status'
      return 2
      ;;
  esac
}

_capped_stop() {
  local unit= all=0
  while (( $# )); do
    case $1 in
      --unit)
        (( $# >= 2 )) || { print -u2 'capped stop: --unit requires a value'; return 2; }
        unit=$2; shift 2 ;;
      --all) all=1; shift ;;
      *) print -u2 "capped stop: unknown option: $1"; return 2 ;;
    esac
  done

  local -a units

  if (( all )); then
    units=(${(f)"$(_capped_units)"})
    (( ${#units} )) || { print -r -- 'no active capped scopes'; return 0; }
  else
    if [[ -z $unit ]]; then
      unit=$(_capped_current_unit) || return
    fi
    [[ $unit != *.scope ]] && unit="${unit}.scope"
    systemctl --user is-active --quiet "$unit" || {
      print -u2 "capped stop: $unit is not active"
      return 1
    }
    units=( "$unit" )
  fi

  local u rc=0
  for u in "${units[@]}"; do
    if systemctl --user stop "$u"; then
      rm -rf -- "$(_capped_tmux_dir "$u")"
    else
      print -u2 "capped stop: failed to stop $u"
      rc=1
    fi
  done
  return $rc
}

_capped_props() {
  local -A b=( "$@" )
  local quota weight=${b[cpuweight]} tasks=${b[tasks]}
  quota=$(_capped_cpu "$b[cpu]") || return
  [[ $weight == off || $weight == 0 ]] && weight=''
  [[ $tasks == off ]] && tasks=infinity
  props=( "CPUQuota=$quota" "CPUWeight=$weight" "TasksMax=$tasks"
          "MemoryHigh=$(_capped_size "$b[high]")" "MemoryMax=$(_capped_size "$b[mem]")"
          "MemorySwapMax=$(_capped_swap_size "$b[swap]")" )
}

_capped_write() {
  local file=$1 tmp
  shift
  mkdir -p -- "${file:h}" || return
  tmp=$(mktemp "$file.XXXXXX") || return
  print -rl -- "$@" >| "$tmp" && mv -f -- "$tmp" "$file"
}

_capped_sudo() {
  if (( EUID == 0 )); then
    "$@"
  else
    sudo "$@"
  fi
}

_capped_sudo_write() {
  local file=$1 tmp rc
  shift
  tmp=$(mktemp) || return
  print -rl -- "$@" >| "$tmp" || { rm -f -- "$tmp"; return 1; }
  _capped_sudo install -d -m 755 -- "${file:h}" &&
    _capped_sudo install -m 644 -- "$tmp" "$file"
  rc=$?
  rm -f -- "$tmp"
  return $rc
}

_capped_install_docker() {
  _capped_budget docker-capped.slice install || return

  local daemon_json=${CAPPED_DOCKER_DAEMON_JSON:-/etc/docker/daemon.json}
  local tmp changed
  tmp=$(mktemp) || return
  changed=$(python3 - "$daemon_json" "$tmp" <<'PY'
import json, os, sys

src, dst = sys.argv[1], sys.argv[2]
data = {}
if os.path.exists(src):
    with open(src, 'r', encoding='utf-8') as f:
        raw = f.read().strip()
    if raw:
        data = json.loads(raw)
        if not isinstance(data, dict):
            sys.stderr.write(f'capped: {src} must contain a JSON object\n')
            sys.exit(1)

if data.get('cgroup-parent') == 'docker-capped.slice':
    print('unchanged')
    sys.exit(0)

data['cgroup-parent'] = 'docker-capped.slice'
with open(dst, 'w', encoding='utf-8') as f:
    json.dump(data, f, indent=2)
    f.write('\n')
print('changed')
PY
  ) || { rm -f -- "$tmp"; return 1; }

  if [[ $changed == unchanged ]]; then
    rm -f -- "$tmp"
    print -r -- "capped: $daemon_json already uses docker-capped.slice"
    return 0
  fi

  _capped_sudo install -d -m 755 -- "${daemon_json:h}" &&
    _capped_sudo install -m 644 -- "$tmp" "$daemon_json"
  local rc=$?
  rm -f -- "$tmp"
  (( rc == 0 )) || return $rc

  print -r -- "capped: updated $daemon_json (cgroup-parent=docker-capped.slice)"
  if systemctl is-active --quiet docker.service 2>/dev/null; then
    if [[ -t 0 ]]; then
      local reply=
      print -rn -- 'Restart docker.service now to apply? (Running containers will be stopped) [y/N] '
      read -r reply
      if [[ $reply == [yY] || $reply == [yY][eE][sS] ]]; then
        _capped_sudo systemctl restart docker.service || return
        print -r -- 'capped: restarted docker.service'
      else
        print -r -- "capped: run 'sudo systemctl restart docker.service' when ready"
      fi
    else
      print -r -- "capped: run 'sudo systemctl restart docker.service' to apply"
    fi
  else
    print -r -- 'capped: docker.service is not running; change will apply on next start'
  fi
}

_capped_budget() {
  local target=$1 action=$2 saved_file runtime_file key value arg
  shift 2
  local -A budget saved changes
  local -a props persistent temporary
  for arg in "$@"; do
    case $arg in
      --playwright) [[ $target == capped.slice ]] || return 2; target=capped-playwright.slice ;;
      --docker) [[ $target == capped.slice ]] || return 2; target=docker-capped.slice ;;
      --default) action=save ;;
      cpu=off|cpu=<->|cpu=<1->%|cpuweight=off|cpuweight=<0-10000>|tasks=off|tasks=<1->) ;;
      mem=*|high=*|swap=*)
        [[ ${arg#*=} == (off|infinity|<->|<->[KMGTPE]) ]] || {
          print -u2 "capped: invalid size: $arg"; return 2
        } ;;
      *) print -u2 "capped: invalid budget option: $arg"; return 2 ;;
    esac
    [[ $arg == *=* ]] && changes[${arg%%=*}]=${arg#*=}
  done
  _capped_load "$target" || return
  if [[ $action == reset ]]; then
    budget=( "${(@kv)saved}" )
  elif (( ! ${#changes} )) && [[ $action != install ]]; then
    printf '%-24s %-10s %s\n' "$target" current default
    for key in cpu high mem swap tasks cpuweight; do
      printf '%-24s %-10s %s\n' "$key" "$budget[$key]" "$saved[$key]"
    done
    return
  fi
  for key value in "${(@kv)changes}"; do
    budget[$key]=$value
    [[ $action == save ]] && saved[$key]=$value
  done
  for key in ${(ok)budget}; do
    persistent+=( "$key=$saved[$key]" )
    [[ $budget[$key] != $saved[$key] ]] && temporary+=( "$key=$budget[$key]" )
  done
  if [[ $target == docker-capped.slice ]]; then
    local unit_file=${CAPPED_SYSTEMD_SYSTEM_DIR:-/etc/systemd/system}/$target
    if [[ $action != (install|save) && ! -f $unit_file ]]; then
      print -u2 'capped: docker-capped.slice not installed; run `capped install --docker`'
      return 1
    fi
    if [[ $action == (install|save) ]]; then
      _capped_props "${(@kv)saved}" || return
      props+=( ManagedOOMMemoryPressure=kill ManagedOOMMemoryPressureLimit=25%
               ManagedOOMMemoryPressureDurationSec=10s )
      _capped_sudo_write "$unit_file" \
        '# Managed by capped install --docker and capped slice --docker --default' \
        '[Slice]' MemoryAccounting=yes "${props[@]}" || return
      _capped_sudo systemctl daemon-reload || return
    fi
    _capped_props "${(@kv)budget}" || return
    _capped_sudo systemctl start "$target" || return
    _capped_sudo systemctl set-property --runtime "$target" "${props[@]}" || return
  elif [[ $target != scope ]]; then
    if [[ $action == (install|save) ]]; then
      _capped_props "${(@kv)saved}" || return
      if [[ $target == capped.slice ]]; then
        props+=( ManagedOOMMemoryPressure=kill ManagedOOMMemoryPressureLimit=25%
                 ManagedOOMMemoryPressureDurationSec=10s )
      fi
      _capped_write "${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/$target" \
        '# Managed by capped install and capped slice --default' \
        '[Slice]' MemoryAccounting=yes CPUAccounting=yes "${props[@]}" || return
      systemctl --user daemon-reload || return
    fi
    _capped_props "${(@kv)budget}" || return
    systemctl --user start "$target" || return
    systemctl --user set-property --runtime "$target" "${props[@]}" || return
  fi
  if [[ $action == save ]]; then
    _capped_write "$saved_file" "${persistent[@]}" || return
  fi
  if (( ${#temporary} )); then
    _capped_write "$runtime_file" "${temporary[@]}" || return
  else
    rm -f -- "$runtime_file" || return
  fi
  _capped_budget "$target" show
}

_capped_usage() {
  print -r -- 'usage: capped [options] <command> [args...]'
  print -r -- '  -m, --mem SIZE      hard memory limit (0/off = unlimited)'
  print -r -- '      --high SIZE     soft limit (default: off)'
  print -r -- '      --swap SIZE     swap/zram limit (0 = no swap, off = unlimited)'
  print -r -- '  -c, --cpu QUOTA     CPU: 8 = 800%, off = unlimited'
  print -r -- '  -n, --name NAME     unit name suffix'
  print -r -- '      --slice SLICE   systemd slice (default capped.slice; --slice= = app.slice)'
  print -r -- '      --stop|--keep   stop or keep the scope after the command exits'
  print -r -- '      --shared-tmux   use the caller tmux server'
  print -r -- ''
  print -r -- '       capped install [--docker]'
  print -r -- '       capped tune [mem=SIZE] [high=SIZE] [swap=SIZE] [cpu=QUOTA|off] [cpuweight=N|off] [tasks=N] [--unit UNIT]'
  print -r -- '       capped scope [settings] [--default]                       # future jobs'
  print -r -- '       capped slice [--playwright|--docker] [settings] [--default] # shared budget'
  print -r -- '       settings: mem=SIZE high=SIZE swap=SIZE cpu=QUOTA cpuweight=N tasks=N'
  print -r -- '       capped reset   # discard temporary scope and slice settings'
  print -r -- '       capped top [-w [SECONDS]]'
  print -r -- '       capped ps'
  print -r -- '       capped stop [--unit UNIT] [--all]'
  print -r -- '       capped global on|off|status'
}

capped() {
  emulate -L zsh

  case $1 in
    -h|--help) _capped_usage; return 0 ;;
    install)
      if (( $# == 1 )); then
        _capped_budget capped.slice install && _capped_budget capped-playwright.slice install
      elif (( $# == 2 )) && [[ $2 == --docker ]]; then
        _capped_install_docker
      else
        return 2
      fi
      return ;;
    reset)
      (( $# == 1 )) || return 2
      _capped_budget scope reset || return
      _capped_budget capped.slice reset || return
      _capped_budget capped-playwright.slice reset || return
      if [[ -f ${XDG_RUNTIME_DIR:-/run/user/$UID}/capped/docker-capped.slice ]]; then
        _capped_budget docker-capped.slice reset || return
      fi
      return ;;
    tune) shift; _capped_tune "$@"; return ;;
    slice) shift; _capped_budget capped.slice runtime "$@"; return ;;
    scope) shift; _capped_budget scope runtime "$@"; return ;;
    top) shift; _capped_top "$@"; return ;;
    ps) shift; _capped_ps "$@"; return ;;
    stop) shift; _capped_stop "$@"; return ;;
    global) shift; _capped_global "$@"; return ;;
  esac

  local -A budget saved
  local saved_file runtime_file
  _capped_load scope || return
  local high=$budget[high] max=$budget[mem] swap=$budget[swap] cpu=$budget[cpu]
  local slice=capped.slice tmux_isolate=1 stop_on_exit=0
  local name=
  local high_set=0 max_set=0 swap_set=0 cpu_set=0 slice_set=0

  while (( $# )); do
    case $1 in
      -m|--mem)
        (( $# >= 2 )) || { print -u2 'capped: -m/--mem requires a value'; return 2; }
        max=$2; max_set=1; shift 2 ;;
      --mem=*) max=${1#--mem=}; max_set=1; shift ;;
      --high)
        (( $# >= 2 )) || { print -u2 'capped: --high requires a value'; return 2; }
        high=$2; high_set=1; shift 2 ;;
      --high=*) high=${1#--high=}; high_set=1; shift ;;
      --swap)
        (( $# >= 2 )) || { print -u2 'capped: --swap requires a value'; return 2; }
        swap=$2; swap_set=1; shift 2 ;;
      --swap=*) swap=${1#--swap=}; swap_set=1; shift ;;
      -c|--cpu)
        (( $# >= 2 )) || { print -u2 'capped: -c/--cpu requires a value'; return 2; }
        cpu=$2; cpu_set=1; shift 2 ;;
      --cpu=*) cpu=${1#--cpu=}; cpu_set=1; shift ;;
      -n|--name)
        (( $# >= 2 )) || { print -u2 'capped: -n/--name requires a value'; return 2; }
        name=$2; shift 2 ;;
      --name=*) name=${1#--name=}; shift ;;
      --slice)
        (( $# >= 2 )) || { print -u2 'capped: --slice requires a value'; return 2; }
        slice=$2; slice_set=1; shift 2 ;;
      --slice=*) slice=${1#--slice=}; slice_set=1; shift ;;
      --stop) stop_on_exit=1; shift ;;
      --keep) stop_on_exit=0; shift ;;
      --shared-tmux) tmux_isolate=0; shift ;;
      --) shift; break ;;
      -*) print -u2 "capped: unknown option: $1"; return 2 ;;
      *) break ;;
    esac
  done

  (( $# )) || { _capped_usage >&2; return 2; }
  [[ -n $max && -n $high && -n $swap && -n $cpu ]] || {
    print -u2 'capped: empty SIZE/QUOTA value'
    return 2
  }
  if [[ $slice == capped.slice && ! -f ${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/capped.slice ]]; then
    print -u2 'capped: shared budget not installed; run `capped install`'
  fi

  # An explicit max override also drops the soft limit unless --high was given.
  if (( max_set )) && (( ! high_set )); then
    high=off
  fi

  local -a props
  budget[mem]=$max budget[high]=$high budget[swap]=$swap budget[cpu]=$cpu
  _capped_props "${(@kv)budget}" || return

  # Already inside a capped scope: run in place, never nest another scope.
  if [[ -n $CAPPED_SCOPE ]] && systemctl --user is-active --quiet "$CAPPED_SCOPE"; then
    if (( max_set || high_set || swap_set || cpu_set || slice_set )); then
      print -u2 "capped: already inside $CAPPED_SCOPE; scope options ignored"
    fi
    if (( $+aliases[$1] || $+functions[$1] )); then
      zsh -ic "${(j: :)${(q)@}}"
    else
      "$@"
    fi
    return
  fi

  local -a run=()
  if (( $+aliases[$1] || $+functions[$1] )); then
    # systemd-run execs directly; reload startup-defined aliases/functions in a shell.
    run=( zsh -ic "${(j: :)${(q)@}}" )
  else
    run=( "$@" )
  fi

  local unit_id base
  unit_id=$(systemd-id128 new) || return
  base=${name:-$(basename -- "$1")}
  base=${base//[^a-zA-Z0-9_.-]/-}
  [[ -n $base ]] || base=cmd
  local unit="capped-${base}-${unit_id}"
  local unit_scope="${unit}.scope"

  local state_dir=${XDG_CACHE_HOME:-$HOME/.cache}/capped
  mkdir -p -- "$state_dir" || return
  print -r -- "$unit_scope" >| "$state_dir/last"

  props+=( "OOMPolicy=kill" "Delegate=yes" "TimeoutStopSec=15s" )

  local -a prop_args=()
  local p
  for p in "${props[@]}"; do
    [[ $p == *= ]] && continue
    prop_args+=( -p "$p" )
  done

  local -a slice_args=()
  [[ -n $slice ]] && slice_args=( --slice="$slice" )

  if (( tmux_isolate )); then
    local tmux_dir=$(_capped_tmux_dir "$unit")
    mkdir -p -- "$tmux_dir" || return
    chmod 700 -- "$tmux_dir" || return
    run=( env -u TMUX -u TMUX_PANE "TMUX_TMPDIR=$tmux_dir" "${run[@]}" )
  fi

  [[ -t 2 && -z $CAP_ACTIVE ]] && print -u2 "capped: ${unit_scope} (high $high, max $max, cpu $cpu)"

  systemd-run --user --scope --quiet --collect --expand-environment=no \
    --unit="$unit" \
    --description="capped ${1//\%/%%}" \
    --setenv="CAPPED_SCOPE=$unit_scope" \
    --setenv="PATH=${CAPPED_BIN_DIR:-$HOME/.local/capped-bin}:$PATH" \
    "${slice_args[@]}" "${prop_args[@]}" -- "${run[@]}"
  local rc=$?

  (( stop_on_exit )) && systemctl --user stop "$unit_scope" 2>/dev/null

  local cg
  # Check descendants too; the scope can disappear between the query and the read.
  if cg=$(systemctl --user show "$unit_scope" -p ControlGroup --value 2>/dev/null); then
    if [[ -z $cg ]] || grep -qx 'populated 0' "/sys/fs/cgroup$cg/cgroup.events" 2>/dev/null ||
      { [[ ! -d "/sys/fs/cgroup$cg" ]] &&
        cg=$(systemctl --user show "$unit_scope" -p ControlGroup --value 2>/dev/null) &&
        [[ -z $cg ]]; }; then
      rm -rf -- "$(_capped_tmux_dir "$unit_scope")"
      if [[ -r $state_dir/last && "$(<"$state_dir/last")" == "$unit_scope" ]]; then
        rm -f -- "$state_dir/last"
      fi
    fi
  fi

  (( rc == 137 )) && print -u2 'capped: exit 137 (possible SIGKILL); check the kernel and systemd-oomd journals for OOM'
  return $rc
}
