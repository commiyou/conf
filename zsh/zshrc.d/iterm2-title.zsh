# Keep terminal tab/window title clean for interactive shells and reset it after TUI apps exit.

_conf_set_terminal_title() {
  local title="$1"
  local out_fd=1
  if [[ -n ${__p9k_instant_prompt_active-} && -n ${__p9k_fd_1-} && -t ${__p9k_fd_1} ]]; then
    out_fd=${__p9k_fd_1}
  elif [[ ! -t 1 ]]; then
    return 0
  fi
  [[ ${TERM-} == (dumb|linux) ]] && return 0
  [[ -n ${TMUX-} ]] && return 0
  printf '\033]0;%s\007' "$title" 1>&${out_fd}
}

_conf_title_precmd() {
  local label
  if [[ "$PWD" == "$HOME" ]]; then
    label="~"
  else
    label="${PWD:t}"
    [[ -n "$label" ]] || label="/"
  fi
  _conf_set_terminal_title "$label"
}

if [[ -o interactive ]]; then
  autoload -Uz add-zsh-hook
  add-zsh-hook precmd _conf_title_precmd
fi
