# vi : syntax=sh
#
: "${CONF_DIR:="$HOME/conf"}"
export CONF_DIR
[ -f "$CONF_DIR/zsh/.zshrc" ] && export ZDOTDIR="$CONF_DIR/zsh"

# Auto-migrate empty or legacy XDG_CONFIG_HOME pointing at ~/conf (e.g. inherited from older sessions)
case "${XDG_CONFIG_HOME:-}" in
  ""|"$CONF_DIR"|"$CONF_DIR/"|"$HOME/conf"|"$HOME/conf/"|"~/conf"|"~/conf/")
    XDG_CONFIG_HOME="$HOME/.config"
    ;;
  *)
    if [ -d "$XDG_CONFIG_HOME" ] && [ -d "$CONF_DIR" ] && [ "$XDG_CONFIG_HOME" -ef "$CONF_DIR" ]; then
      XDG_CONFIG_HOME="$HOME/.config"
    fi
    ;;
esac
export XDG_CONFIG_HOME
: "${XDG_CACHE_HOME:="$HOME/.cache"}"
export XDG_CACHE_HOME
: "${XDG_DATA_HOME:="$HOME/.local/share"}"
export XDG_DATA_HOME
: "${XDG_STATE_HOME:="$HOME/.local/state"}"
export XDG_STATE_HOME
: "${XDG_RUNTIME_DIR:="$HOME/.local/run"}"
export XDG_RUNTIME_DIR

# Build a clean, deduplicated cross-platform PATH (interactive & non-interactive).
_conf_path_prepend() {
  [ -n "${1:-}" ] && [ -d "$1" ] || return 0
  case ":${PATH:-}:" in
    *":$1:"*)
      _rest=":${PATH}:"
      _rest="${_rest%%":$1:"*}:${_rest#*":$1:"}"
      _rest="${_rest#:}"
      _rest="${_rest%:}"
      PATH="$1${_rest:+:$_rest}"
      unset _rest
      ;;
    *)
      PATH="$1${PATH:+:$PATH}"
      ;;
  esac
}

_conf_path_append() {
  [ -n "${1:-}" ] && [ -d "$1" ] || return 0
  case ":${PATH:-}:" in
    *":$1:"*) ;;
    *) PATH="${PATH:+$PATH:}$1" ;;
  esac
}

_conf_prepend_path_file() {
  [ -r "${1:-}" ] || return 0
  _file_entries=""
  while IFS= read -r _line || [ -n "$_line" ]; do
    case "$_line" in
      ""|\#*) continue ;;
      "~") _line="$HOME" ;;
      "~/"*) _line="$HOME/${_line#?/}" ;;
    esac
    [ -d "$_line" ] || continue
    case ":${_file_entries}:" in
      *":$_line:"*) ;;
      *) _file_entries="${_file_entries:+$_file_entries:}$_line" ;;
    esac
  done < "$1"
  if [ -n "$_file_entries" ]; then
    _scan="$_file_entries"
    while [ -n "$_scan" ]; do
      case "$_scan" in
        *:*) _dir="${_scan%%:*}"; _scan="${_scan#*:}" ;;
        *)   _dir="$_scan"; _scan="" ;;
      esac
      case ":${PATH:-}:" in
        *":$_dir:"*)
          _rest=":${PATH}:"
          _rest="${_rest%%":$_dir:"*}:${_rest#*":$_dir:"}"
          _rest="${_rest#:}"
          _rest="${_rest%:}"
          PATH="$_rest"
          ;;
      esac
    done
    PATH="${_file_entries}${PATH:+:$PATH}"
  fi
  unset _file_entries _line _scan _dir _rest
}

# Lower-priority extra tool directories (appended if present)
_conf_path_append "$XDG_DATA_HOME/zinit/polaris/bin"
_conf_path_append "$HOME/.cargo/bin"
_conf_path_append "$HOME/.dotnet/tools"

# Higher-priority user/package-manager directories (prepended in reverse priority;
# guarded by [ -d ] so macOS and Linux/dev43 share one file cleanly).
_conf_path_prepend "$HOME/miniconda3/condabin"
_conf_path_prepend "$HOME/miniconda3/bin"
_conf_path_prepend "/opt/homebrew/Caskroom/miniconda/base/condabin"
_conf_path_prepend "/opt/homebrew/Caskroom/miniconda/base/bin"
_conf_path_prepend "/opt/homebrew/sbin"
_conf_path_prepend "/opt/homebrew/bin"
_conf_prepend_path_file "${ZDOTDIR:-$HOME}/.path"
_conf_prepend_path_file "$HOME/.path"
_conf_path_prepend "$CONF_DIR/bin"
_conf_path_prepend "$HOME/bin"
_conf_path_prepend "$HOME/.local/bin"

export PATH
unset -f _conf_path_prepend _conf_path_append _conf_prepend_path_file

# Reset inherited LD_LIBRARY_PATH, then load explicit .ld.path entries (unset if empty).
unset LD_LIBRARY_PATH
_conf_ld_path=""
_conf_append_ld_path_file() {
  [ -r "${1:-}" ] || return 0
  while IFS= read -r _line || [ -n "$_line" ]; do
    case "$_line" in
      ""|\#*) continue ;;
      "~") _line="$HOME" ;;
      "~/"*) _line="$HOME/${_line#?/}" ;;
    esac
    [ -d "$_line" ] || continue
    case ":${_conf_ld_path}:" in
      *":$_line:"*) ;;
      *) _conf_ld_path="${_conf_ld_path:+$_conf_ld_path:}$_line" ;;
    esac
  done < "$1"
  unset _line
}
_conf_append_ld_path_file "$HOME/.ld.path"
_conf_append_ld_path_file "${ZDOTDIR:-$HOME}/.ld.path"
if [ -n "$_conf_ld_path" ]; then
  export LD_LIBRARY_PATH="$_conf_ld_path"
fi
unset _conf_ld_path
unset -f _conf_append_ld_path_file

: "${LANG:=en_US.UTF-8}"
export LANG

export EDITOR=vim
export LESS="-igRFX"
# Keep sops age private key in ~/.config/sops rather than inside ~/conf.
: "${SOPS_AGE_KEY_FILE:=$HOME/.config/sops/age/keys.txt}"
export SOPS_AGE_KEY_FILE
# Use libusb backend on macOS to avoid legacy usb_osx.cpp e00002ed disconnects (e.g. OnePlus/OPPO).
[ "$(uname -s)" = "Darwin" ] && export ADB_LIBUSB=1

unset TMOUT
umask 022

# Non-interactive zsh safety: avoid aborting commands on unmatched globs
if [ -n "${ZSH_VERSION:-}" ]; then
  case "$-" in
    *i*) ;;
    *) setopt nonomatch ;;
  esac
fi

# Host-local cross-process env vars (usernames/tokens/host-specific PATH; mode 600, untracked)
[ -r "$HOME/.env.local" ] && . "$HOME/.env.local"
