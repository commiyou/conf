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

_conf_apply_ls_colors() {
  # Semantic ANSI 16-color LS_COLORS so colors follow the terminal's light/dark palette
  # cleanly on both macOS (gls) and Linux (GNU ls) with no z-a-eval cache drift.
  local -a entries=(
    # Core file types
    'rs=0'
    'di=01;34'      # directory: bold blue (matches p10k dir in Monokai-Tuned)
    'ln=01;36'      # symlink: bold cyan
    'or=01;31;4'    # orphan/broken symlink: bold underlined red
    'mi=01;31;4'    # missing target: bold underlined red
    'ex=01;32'      # executable: bold green
    'pi=33'         # FIFO pipe: yellow
    'so=01;35'      # socket: bold magenta
    'bd=01;33'      # block device: bold yellow
    'cd=01;33'      # char device: bold yellow
    'su=01;31;7'    # setuid: inverse bold red
    'sg=01;33;7'    # setgid: inverse bold yellow
    'tw=01;34;4'    # sticky + other-writable dir: bold underlined blue
    'ow=01;34;4'    # other-writable dir: bold underlined blue
    'st=01;34'      # sticky dir: bold blue
    # Archives: bold red
    '*.tar=01;31' '*.tgz=01;31' '*.gz=01;31' '*.bz2=01;31' '*.xz=01;31'
    '*.zst=01;31' '*.lz4=01;31' '*.zip=01;31' '*.7z=01;31' '*.rar=01;31'
    '*.deb=01;31' '*.rpm=01;31' '*.dmg=01;31' '*.pkg=01;31' '*.jar=01;31'
    '*.war=01;31' '*.whl=01;31'
    # Images: bright magenta (>= 4.85:1 on both dark and light palettes)
    '*.jpg=95' '*.jpeg=95' '*.png=95' '*.gif=95' '*.webp=95' '*.bmp=95'
    '*.svg=95' '*.ico=95' '*.tif=95' '*.tiff=95' '*.heic=95' '*.heif=95'
    '*.avif=95' '*.psd=95'
    '*.JPG=95' '*.JPEG=95' '*.PNG=95' '*.GIF=95' '*.WEBP=95' '*.HEIC=95'
    # Audio / video: cyan
    '*.mp4=36' '*.mkv=36' '*.mov=36' '*.avi=36' '*.webm=36' '*.flv=36'
    '*.wmv=36' '*.m4v=36' '*.MP4=36' '*.MOV=36'
    '*.mp3=36' '*.wav=36' '*.flac=36' '*.m4a=36' '*.ogg=36' '*.aac=36' '*.opus=36'
    # Docs / structured data / config: yellow
    '*.pdf=33' '*.doc=33' '*.docx=33' '*.xls=33' '*.xlsx=33' '*.ppt=33' '*.pptx=33'
    '*.md=33' '*.markdown=33' '*.json=33' '*.jsonl=33' '*.yaml=33' '*.yml=33'
    '*.toml=33' '*.csv=33' '*.tsv=33' '*.xml=33' '*.ini=33' '*.conf=33' '*.cfg=33'
    # Source / scripts: green (non-bold to distinguish from executables)
    '*.sh=32' '*.zsh=32' '*.bash=32' '*.py=32' '*.js=32' '*.ts=32'
    '*.jsx=32' '*.tsx=32' '*.go=32' '*.rs=32' '*.c=32' '*.cc=32' '*.cpp=32'
    '*.h=32' '*.hpp=32' '*.java=32' '*.lua=32' '*.vim=32' '*.sql=32' '*.proto=32'
    # Backups / build artifacts / clutter: muted gray
    '*.bak=90' '*.tmp=90' '*.swp=90' '*.swo=90' '*.old=90' '*.orig=90'
    '*.pyc=90' '*.pyo=90' '*.o=90' '*.a=90' '*.so=90' '*.dylib=90' '*.DS_Store=90'
  )
  export LS_COLORS="${(j.:.)entries}"
  zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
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

  _conf_apply_ls_colors
  _conf_apply_p10k_theme
  (( $+functions[p10k] )) && p10k reload 2>/dev/null || true
}

conf-theme "${CONF_APPEARANCE:-auto}"
