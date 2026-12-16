
typeset -g HISTSIZE=290000 SAVEHIST=290000 HISTFILE=${XDG_CACHE_HOME:-$HOME/.cache}/zhistory-${(%):-%n}
typeset -g HIST_STAMPS="yyyy-mm-dd"

[[ "$OSTYPE" == "linux-musl" ]] && OSTYPE=linux
#export OSTYPE=linux-gnu
# Highlight section titles in manual pages.
export LESS_TERMCAP_md=$'\e[1;33m'
export LESS_TERMCAP_me=$'\e[0m'
unset TMOUT

umask 022

export ARTISTIC_STYLE_OPTIONS=${XDG_CONFIG_HOME}/astylerc

export RIPGREP_CONFIG_PATH=${XDG_CONFIG_HOME}/ripgreprc

# Keep sops age private key outside XDG_CONFIG_HOME (~/conf is a public repo).
: "${SOPS_AGE_KEY_FILE:=$HOME/.config/sops/age/keys.txt}"
export SOPS_AGE_KEY_FILE
