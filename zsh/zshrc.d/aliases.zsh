alias zmv='noglob zmv -w'

hash -d conf="${CONF_DIR:-$HOME/conf}"
hash -d vim="${CONF_DIR:-$HOME/conf}"/vim
hash -d tmux="${CONF_DIR:-$HOME/conf}"/tmux
hash -d zsh="${CONF_DIR:-$HOME/conf}"/zsh
hash -d rc="${CONF_DIR:-$HOME/conf}"/rc.d
hash -d cache="$XDG_CACHE_HOME"
hash -d data="$XDG_DATA_HOME"
hash -d lvim="$XDG_DATA_HOME"/lunarvim/
hash -d cheat="$XDG_DATA_HOME"/cheat/cheatsheets/personal

# vim last modified file in current dir
alias vn='vim *(.om[1]^D)'

alias -g L=" | LESSCHARSET=utf-8 less"
alias -g EG=" | LC_ALL=C command egrep -i --color=auto -a"
alias -g G=" | LC_ALL=C command grep -i --color=auto -a"
_column_no() {
  sep="${1:-\t}"
  head -1 | xargs -n1 -d"$sep" | cat -n
}
if type wslview >/dev/null; then
  alias open="wslview"
elif type xdg-open >/dev/null; then
  alias open=xdg-open
fi

# https://github.com/rothgar/mastering-zsh/blob/master/docs/config/history.md
# global string replacement you can use string=replace syntax
# echo foo bar baz foo
# fc -e - foo=boo     # echo boo bar baz boo
alias r='fc -e -'
alias vimdiff="vim -d"
