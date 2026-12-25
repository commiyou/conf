# Use the installed launcher independently of Conda PATH ordering.
# Adapted from the Oh My Zsh tmux plugin.
ZSH_TMUX_FIXTERM=false
if [[ -r ${XDG_CONFIG_HOME:-$HOME/.config}/tmux/tmux.conf ]]; then
  ZSH_TMUX_CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}/tmux/tmux.conf
else
  ZSH_TMUX_CONFIG=${CONF_DIR:-$HOME/conf}/tmux/tmux.conf
fi

function _zsh_tmux_plugin_run() {
  local tmux_bin="$HOME/.local/bin/tmux"
  if [[ ! -x "$tmux_bin" ]]; then
    tmux_bin="$(whence -p tmux 2>/dev/null)"
  fi
  if [[ -z "$tmux_bin" || ! -x "$tmux_bin" ]]; then
    print -u2 -r -- "tmux: executable not found"
    return 127
  fi

  if [[ -n "$@" ]]; then
    command "$tmux_bin" "$@"
    return $?
  fi

  local -a tmux_cmd
  tmux_cmd=(command "$tmux_bin")
  [[ "$ZSH_TMUX_ITERM2" == "true" ]] && tmux_cmd+=(-CC)
  [[ "$ZSH_TMUX_UNICODE" == "true" ]] && tmux_cmd+=(-u)

  local _detached=""
  [[ "$ZSH_TMUX_DETACHED" == "true" ]] && _detached="-d"

  local session_name
  if [[ "$ZSH_TMUX_AUTONAME_SESSION" == "true" ]]; then
    # Name the session after the basename of the current directory
    session_name=${PWD##*/}
    # If the current directory is the home directory, name it 'HOME'
    [[ "$PWD" == "$HOME" ]] && session_name="HOME"
    # If the current directory is the root directory, name it 'ROOT'
    [[ "$PWD" == "/" ]] && session_name="ROOT"
  else
      session_name="$ZSH_TMUX_DEFAULT_SESSION_NAME"
  fi

  # Try to connect to an existing session.
  if [[ -n "$session_name" ]]; then
    [[ "$ZSH_TMUX_AUTOCONNECT" == "true" ]] && $tmux_cmd attach $_detached -t "$session_name"
  else
    [[ "$ZSH_TMUX_AUTOCONNECT" == "true" ]] && $tmux_cmd attach $_detached
  fi

  # If failed, just run tmux, fixing the TERM variable if requested.
  if [[ $? -ne 0 ]]; then
    if [[ "$ZSH_TMUX_FIXTERM" == "true" ]]; then
      tmux_cmd+=(-f "$_ZSH_TMUX_FIXED_CONFIG")
    elif [[ -e "$ZSH_TMUX_CONFIG" ]]; then
      tmux_cmd+=(-f "$ZSH_TMUX_CONFIG")
    fi

    if [[ -n "$session_name" ]]; then
      $tmux_cmd new-session -s "$session_name"
    else
      $tmux_cmd new-session
    fi
  fi

  if [[ "$ZSH_TMUX_AUTOQUIT" == "true" ]]; then
    exit
  fi
}

alias tmux=_zsh_tmux_plugin_run
