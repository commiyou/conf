alias cp='nocorrect cp -i'
alias ebuild='nocorrect ebuild'
alias gist='nocorrect gist'
alias heroku='nocorrect heroku'
alias hpodder='nocorrect hpodder'
alias man='nocorrect man'
alias mkdir='nocorrect mkdir'
alias mv='nocorrect mv -i'
alias mysql='nocorrect mysql'
alias sudo='nocorrect sudo'
alias which='nocorrect which -a'
alias touch='nocorrect touch'
alias hadoop='nocorrect hadoop'
alias afs='nocorrect afs'

CORRECT_IGNORE_FILE='.*'
CORRECT_IGNORE="[_|.]*"
setopt correct       # correct command names only (avoid mis-correcting arguments)
