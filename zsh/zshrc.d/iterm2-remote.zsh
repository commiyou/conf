# Report remote host and fserver base URL to iTerm2 without hardcoding hostnames.

_iterm2_remote_sync() {
  local out_fd=1
  if [[ -z ${_ITERM2_REMOTE_FORCE_TTY-} ]]; then
    if [[ -n ${__p9k_instant_prompt_active-} && -n ${__p9k_fd_1-} && -t ${__p9k_fd_1} ]]; then
      out_fd=${__p9k_fd_1}
    elif [[ ! -t 1 ]]; then
      return 0
    fi
  fi
  [[ ${TERM-} == (dumb|linux) ]] && return 0

  local zdot="${ZDOTDIR:-$HOME/conf/zsh}"
  if [[ -z ${TMUX-} && -z ${ITERM_SHELL_INTEGRATION_INSTALLED-} && -r "$zdot/.iterm2_shell_integration.zsh" ]]; then
    source "$zdot/.iterm2_shell_integration.zsh"
  fi

  if [[ -z ${SSH_CONNECTION-} && ${OSTYPE-} == darwin* ]]; then
    return 0
  fi

  if [[ -z ${_ITERM2_REMOTE_FQDN-} ]]; then
    _ITERM2_REMOTE_FQDN="${ITERM2_REMOTE_HOST:-${iterm2_hostname:-}}"
    if [[ -z $_ITERM2_REMOTE_FQDN ]]; then
      _ITERM2_REMOTE_FQDN="$(hostname -f 2>/dev/null || hostname 2>/dev/null)"
    fi
  fi
  [[ -n $_ITERM2_REMOTE_FQDN ]] || return 0

  local fserver_port="${FSERVER_PORT:-}"
  if [[ -z $fserver_port ]]; then
    local state_file="${XDG_STATE_HOME:-$HOME/.local/state}/fserver/runtime"
    if [[ -r $state_file ]]; then
      local k v r_port="" r_pid=""
      while IFS='=' read -r k v; do
        case $k in
          port) r_port=$v ;;
          pid)  r_pid=$v ;;
        esac
      done < "$state_file"
      if [[ $r_port == <-> && $r_pid == <-> ]] && kill -0 "$r_pid" 2>/dev/null; then
        fserver_port=$r_port
      fi
    fi
  fi

  local fserver_base="${FSERVER_URL:-http://${_ITERM2_REMOTE_FQDN}:${fserver_port:-8113}}"
  fserver_base="${fserver_base%/}"
  local in_tmux="${TMUX:+1}"
  local sync_key="${USER}@${_ITERM2_REMOTE_FQDN}|${fserver_base}|${in_tmux}"
  [[ ${sync_key} == ${_ITERM2_REMOTE_LAST_KEY-} ]] && return 0

  local b64
  b64="$(printf '%s' "$fserver_base" | base64 | tr -d '\r\n')"
  if [[ -n $in_tmux ]]; then
    printf '\033Ptmux;\033\033]1337;RemoteHost=%s@%s\007\033\\' "$USER" "$_ITERM2_REMOTE_FQDN" 1>&${out_fd}
    printf '\033Ptmux;\033\033]1337;SetUserVar=fserver_base=%s\007\033\\' "$b64" 1>&${out_fd}
  else
    printf '\033]1337;RemoteHost=%s@%s\007' "$USER" "$_ITERM2_REMOTE_FQDN" 1>&${out_fd}
    printf '\033]1337;SetUserVar=fserver_base=%s\007' "$b64" 1>&${out_fd}
  fi
  _ITERM2_REMOTE_LAST_KEY="$sync_key"
}

if [[ -o interactive ]]; then
  autoload -Uz add-zsh-hook
  add-zsh-hook precmd _iterm2_remote_sync
fi

if [[ ${OSTYPE-} == darwin* ]] && (( $+commands[osc8-fserver-proxy] )); then
  _osc8_proxy_local() {
    local cmd="$1"
    shift
    if [[ -t 0 && -t 1 && ${OSC8_PROXY_DISABLE-} != 1 ]] && (( $+commands[osc8-fserver-proxy] )); then
      osc8-fserver-proxy --local -- "$cmd" "$@"
    else
      command "$cmd" "$@"
    fi
  }

  _osc8_wrap_local_cmd() {
    local name
    for name in "$@"; do
      [[ $name =~ '^[A-Za-z_][A-Za-z0-9_-]*$' ]] || continue
      eval "function ${name} { _osc8_proxy_local ${(q)name} \"\$@\"; }"
    done
  }

  _osc8_wrap_local_cmd agy claude codex
fi
