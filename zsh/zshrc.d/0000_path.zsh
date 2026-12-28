#  -U stands for unique
typeset -U path
typeset -gU fpath

_conf_add_path_file() {
  local f=$1 line
  [[ -r $f ]] || return 0
  local -a entries=()
  for line in ${(f)"$(<"$f")"}; do
    line=${line/#\~/$HOME}
    [[ -n $line && -d $line ]] && entries+=("$line")
  done
  (( ${#entries} )) && path=($entries $path)
}
_conf_add_path_file "${ZDOTDIR:-$HOME}/.path"
_conf_add_path_file "${HOME}/.path"
unfunction _conf_add_path_file

[[ -d "${CONF_DIR:-$HOME/conf}/bin" ]] && path=("${CONF_DIR:-$HOME/conf}/bin" $path)
[[ -d "$HOME/bin" ]] && path=("$HOME/bin" $path)
[[ -d "$HOME/.local/bin" ]] && path=("$HOME/.local/bin" $path)

fpath=("$ZDOTDIR/completions" $fpath)

typeset -aU ld_library_path
ld_library_path=(${(s.:.)LD_LIBRARY_PATH})
[[ -r ${ZDOTDIR:-$HOME}/.ld.path ]] && ld_library_path=(${(f)"$(<"${ZDOTDIR:-$HOME}/.ld.path")"} $ld_library_path)
[[ -r ${HOME}/.ld.path ]] && ld_library_path=(${(f)"$(<"${HOME}/.ld.path")"} $ld_library_path)
export LD_LIBRARY_PATH=${(j.:.)ld_library_path}
