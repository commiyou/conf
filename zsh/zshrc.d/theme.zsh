# vim: filetype=zsh
# Session-scoped Monokai-Tuned semantic theme (Light #f8f6f2 / Dark #25262b, comments >= 5.5:1).
# Precedence: explicit CONF_APPEARANCE > macOS system appearance > dark fallback.

_conf_detect_appearance() {
  if [[ ${CONF_APPEARANCE-} == (light|dark) ]]; then
    print -r -- "$CONF_APPEARANCE"
    return
  fi
  if [[ ${OSTYPE-} == darwin* ]] && (( $+commands[defaults] )); then
    if defaults read -g AppleInterfaceStyle >/dev/null 2>&1; then
      print -r -- dark
    else
      print -r -- light
    fi
    return
  fi
  print -r -- dark
}

_conf_apply_p10k_theme() {
  local mode="${CONF_APPEARANCE:-$(_conf_detect_appearance)}"
  if [[ $mode == light ]]; then
    typeset -g POWERLEVEL9K_DIR_FOREGROUND='#0b7285'
    typeset -g POWERLEVEL9K_DIR_ANCHOR_FOREGROUND='#0b7285'
    typeset -g POWERLEVEL9K_DIR_SHORTENED_FOREGROUND='#5e6370'
    typeset -g POWERLEVEL9K_VCS_CLEAN_FOREGROUND='#277b2c'
    typeset -g POWERLEVEL9K_VCS_UNTRACKED_FOREGROUND='#277b2c'
    typeset -g POWERLEVEL9K_VCS_MODIFIED_FOREGROUND='#be4f0c'
    typeset -g POWERLEVEL9K_PROMPT_CHAR_OK_{VIINS,VICMD,VIVIS,VIOWR}_FOREGROUND='#277b2c'
    typeset -g POWERLEVEL9K_PROMPT_CHAR_ERROR_{VIINS,VICMD,VIVIS,VIOWR}_FOREGROUND='#c41a5c'
    typeset -g POWERLEVEL9K_STATUS_OK_FOREGROUND='#277b2c'
    typeset -g POWERLEVEL9K_STATUS_ERROR_FOREGROUND='#c41a5c'
    typeset -g POWERLEVEL9K_COMMAND_EXECUTION_TIME_FOREGROUND='#5e6370'
    typeset -g POWERLEVEL9K_RULER_FOREGROUND='#5e6370'
  else
    typeset -g POWERLEVEL9K_DIR_FOREGROUND='#66d9ef'
    typeset -g POWERLEVEL9K_DIR_ANCHOR_FOREGROUND='#66d9ef'
    typeset -g POWERLEVEL9K_DIR_SHORTENED_FOREGROUND='#9a9ea8'
    typeset -g POWERLEVEL9K_VCS_CLEAN_FOREGROUND='#a6e22e'
    typeset -g POWERLEVEL9K_VCS_UNTRACKED_FOREGROUND='#a6e22e'
    typeset -g POWERLEVEL9K_VCS_MODIFIED_FOREGROUND='#fd971f'
    typeset -g POWERLEVEL9K_PROMPT_CHAR_OK_{VIINS,VICMD,VIVIS,VIOWR}_FOREGROUND='#a6e22e'
    typeset -g POWERLEVEL9K_PROMPT_CHAR_ERROR_{VIINS,VICMD,VIVIS,VIOWR}_FOREGROUND='#ff5c8a'
    typeset -g POWERLEVEL9K_STATUS_OK_FOREGROUND='#a6e22e'
    typeset -g POWERLEVEL9K_STATUS_ERROR_FOREGROUND='#ff5c8a'
    typeset -g POWERLEVEL9K_COMMAND_EXECUTION_TIME_FOREGROUND='#9a9ea8'
    typeset -g POWERLEVEL9K_RULER_FOREGROUND='#9a9ea8'
  fi
}

conf-theme() {
  local mode="${1:-}"
  case "$mode" in
    light|dark) export CONF_APPEARANCE="$mode" ;;
    auto|'')    unset CONF_APPEARANCE; export CONF_APPEARANCE="$(_conf_detect_appearance)" ;;
    *)          print -u2 -r -- "usage: conf-theme [light|dark|auto]"; return 1 ;;
  esac

  if [[ $CONF_APPEARANCE == light ]]; then
    export ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=#5e6370'
    export BAT_THEME='Monokai Extended Light'
    export FZF_DEFAULT_OPTS='--color=bg+:#e5e0d6,bg:#f8f6f2,spinner:#0b7285,hl:#c41a5c,fg:#26282e,header:#5e6370,info:#7038d9,pointer:#0b7285,marker:#277b2c,fg+:#26282e,prompt:#c41a5c,hl+:#c41a5c,border:#cfc9bd'
  else
    export ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=#9a9ea8'
    export BAT_THEME='Monokai Extended'
    export FZF_DEFAULT_OPTS='--color=bg+:#343640,bg:#25262b,spinner:#66d9ef,hl:#ff5c8a,fg:#f4f4ef,header:#9a9ea8,info:#ae81ff,pointer:#66d9ef,marker:#a6e22e,fg+:#f4f4ef,prompt:#ff5c8a,hl+:#ff5c8a,border:#494c57'
  fi

  _conf_apply_p10k_theme
  (( $+functions[p10k] )) && p10k reload 2>/dev/null || true
}

conf-theme "${CONF_APPEARANCE:-auto}"
