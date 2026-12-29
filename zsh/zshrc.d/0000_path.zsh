# PATH and LD_LIBRARY_PATH are configured in ~/conf/profile (and restored after
# macOS /etc/zprofile in $ZDOTDIR/.zprofile) so non-interactive shells match.
typeset -U path
typeset -gU fpath

fpath=("$ZDOTDIR/completions" $fpath)
