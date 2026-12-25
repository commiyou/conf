.DEFAULT_GOAL := help

UNAME := $(shell uname -s)
CONF  := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
HOME  ?= $(shell printf '%s' "$$HOME")
XDG_CONFIG_HOME ?= $(HOME)/.config

XDG_DIRS       := zsh nvim tmux git ruff vim lvim cheat
REQUIRED_CMDS  := zsh tmux git
BASE_COMMANDS  := zsh nvim tmux git jq curl wget tree htop
ZINIT_COMMANDS := eza fd bat rg fzf delta lazygit yq gron jless fx xsv sad mdcat navi cheat zoxide

# ── colours ──────────────────────────────────────────────────────────────────
GREEN  := \033[0;32m
YELLOW := \033[0;33m
RED    := \033[0;31m
CYAN   := \033[0;36m
RESET  := \033[0m

ok  = printf "  $(GREEN)✓$(RESET)  %s\n"
inf = printf "  $(CYAN)→$(RESET)  %s\n"
wrn = printf "  $(YELLOW)!$(RESET)  %s\n"
err = printf "  $(RED)✗$(RESET)  %s\n"

# ── help ─────────────────────────────────────────────────────────────────────
.PHONY: help
help:
	@printf "\n$(CYAN)conf dotfiles$(RESET) — $(CONF)\n\n"
	@printf "  $(GREEN)make bootstrap$(RESET)      full setup: tools + install + check\n"
	@printf "  $(GREEN)make install$(RESET)        offline idempotent config deploy (zsh + xdg + bin)\n"
	@printf "  $(GREEN)make xdg$(RESET)            symlink managed dirs into XDG_CONFIG_HOME\n"
	@printf "  $(GREEN)make zsh$(RESET)            install managed bootstrap block into ~/.zshenv\n"
	@printf "  $(GREEN)make bin$(RESET)            verify scripts with shebangs in bin/ are executable\n"
	@printf "  $(GREEN)make legacy-links$(RESET)   optional legacy ~/.tmux.conf and ~/.gitconfig links\n"
	@printf "  $(GREEN)make tools$(RESET)          install base tools (auto-detect OS)\n"
	@printf "  $(GREEN)make doctor$(RESET)         read-only diagnostics (versions, terminfo, ABI, theme)\n"
	@printf "  $(GREEN)make check$(RESET)          strict verification gate (non-zero on failure)\n"
	@printf "  $(GREEN)make update$(RESET)         git pull + nvim lazy sync + zinit update\n\n"

# ── bootstrap & install ──────────────────────────────────────────────────────
.PHONY: bootstrap install
bootstrap: tools install check
	@$(ok) "bootstrap complete — open a new shell to apply changes"

install: zsh xdg bin
	@$(ok) "offline config install complete — run 'make check' or open a new shell"

# ── xdg (5-state idempotent linker; fails on unmanaged conflicts) ────────────
.PHONY: xdg nvim
xdg:
	@$(inf) "linking managed dirs into $(XDG_CONFIG_HOME)"
	@set -eu; \
	xdg="$(XDG_CONFIG_HOME)"; \
	mkdir -p "$$xdg"; \
	conflicts=0; \
	for dir in $(XDG_DIRS); do \
	  target="$$xdg/$$dir"; src="$(CONF)/$$dir"; \
	  [ -e "$$src" ] || { $(wrn) "source $$src missing — skipping"; continue; }; \
	  if [ -L "$$target" ]; then \
	    cur=$$(readlink "$$target"); \
	    if [ "$$cur" = "$$src" ]; then \
	      $(wrn) "$$target already linked — skipping"; \
	    elif [ ! -e "$$target" ]; then \
	      rm -f "$$target" && ln -s "$$src" "$$target"; \
	      $(ok) "repaired broken symlink $$target → $$src"; \
	    else \
	      $(err) "conflict: $$target points to $$cur (expected $$src)"; \
	      conflicts=1; \
	    fi; \
	  elif [ -e "$$target" ]; then \
	    $(err) "conflict: $$target exists and is not a symlink (back up or remove manually)"; \
	    conflicts=1; \
	  else \
	    ln -s "$$src" "$$target"; \
	    $(ok) "symlinked $$target → $$src"; \
	  fi; \
	done; \
	exit $$conflicts

nvim: xdg

# ── zsh (single idempotent managed block in ~/.zshenv) ───────────────────────
.PHONY: zsh
zsh:
	@$(inf) "configuring ~/.zshenv managed block"
	@python3 "$(CONF)/scripts/ensure-zshenv.py" "$(CONF)" "$(HOME)"

# ── legacy-links (opt-in only; modern tmux/git use XDG) ──────────────────────
.PHONY: legacy-links tmux git
legacy-links: tmux git

tmux:
	@$(inf) "linking legacy ~/.tmux.conf (opt-in)"
	@set -eu; \
	target="$(HOME)/.tmux.conf"; src="$(CONF)/tmux/.tmux.conf"; \
	if [ -L "$$target" ] && [ "$$(readlink "$$target")" = "$$src" ]; then \
	  $(wrn) "$$target already linked — skipping"; \
	elif [ -e "$$target" ] || [ -L "$$target" ]; then \
	  $(err) "conflict: $$target exists (remove or back up manually)"; exit 1; \
	else \
	  ln -s "$$src" "$$target"; $(ok) "symlinked $$target → $$src"; \
	fi

git:
	@$(inf) "linking legacy ~/.gitconfig (opt-in)"
	@set -eu; \
	target="$(HOME)/.gitconfig"; src="$(CONF)/git/config"; \
	if [ -L "$$target" ] && [ "$$(readlink "$$target")" = "$$src" ]; then \
	  $(wrn) "$$target already linked — skipping"; \
	elif [ -e "$$target" ] || [ -L "$$target" ]; then \
	  $(err) "conflict: $$target exists (remove or back up manually)"; exit 1; \
	else \
	  ln -s "$$src" "$$target"; $(ok) "symlinked $$target → $$src"; \
	fi

# ── bin (only mark real scripts with shebang executable; never touch .md) ────
.PHONY: bin
bin:
	@$(inf) "verifying $(CONF)/bin executable scripts"
	@set -eu; \
	for f in "$(CONF)"/bin/*; do \
	  [ -f "$$f" ] || continue; \
	  case "$$f" in *.md|*.txt) continue ;; esac; \
	  if head -c 2 "$$f" 2>/dev/null | grep -q '^#!'; then \
	    chmod +x "$$f"; \
	  fi; \
	done; \
	case ":$$PATH:" in \
	  *":$(CONF)/bin:"*) $(wrn) "$(CONF)/bin already in PATH" ;; \
	  *) $(wrn) "$(CONF)/bin not in current PATH yet — active after sourcing profile" ;; \
	esac; \
	$(ok) "bin scripts verified"

# ── tools (explicit online installer; fails on errors) ───────────────────────
.PHONY: tools tools-mac tools-linux
tools:
ifeq ($(UNAME),Darwin)
	@$(MAKE) tools-mac
else
	@$(MAKE) tools-linux
endif

tools-mac:
	@$(inf) "installing base tools via Homebrew"
	@set -eu; \
	command -v brew >/dev/null 2>&1 || { $(err) "Homebrew not installed; install from https://brew.sh first"; exit 1; }; \
	brew install neovim tmux git zsh jq curl wget tree htop gnu-sed coreutils eza navi mdcat; \
	$(ok) "Homebrew base tools installed"

tools-linux:
	@$(inf) "checking Linux package manager & glibc compatibility"
	@set -eu; \
	glibc=$$(ldd --version 2>&1 | head -n 1 || true); \
	$(inf) "detected $$glibc"; \
	if command -v apt-get >/dev/null 2>&1; then \
	  sudo apt-get install -y git tmux zsh curl wget jq tree htop unzip; \
	elif command -v dnf >/dev/null 2>&1; then \
	  sudo dnf install -y git tmux zsh curl wget jq tree htop unzip; \
	elif command -v yum >/dev/null 2>&1; then \
	  $(wrn) "yum/CentOS detected ($$glibc): avoid blind AppImage/glibc-2.34+ binaries; install user-space/conda/musl builds into ~/.local/bin"; \
	else \
	  $(err) "no supported package manager (apt-get/dnf/yum) found"; exit 1; \
	fi

# ── update ────────────────────────────────────────────────────────────────────
.PHONY: update
update:
	@$(inf) "pulling latest conf"
	@git -C "$(CONF)" pull --ff-only
	@$(inf) "syncing nvim plugins (lazy)"
	@nvim --headless "+Lazy! sync" +qa 2>/dev/null || $(wrn) "nvim lazy sync skipped/failed"
	@$(inf) "updating zinit plugins"
	@zsh -i -c "zinit update --all" 2>/dev/null || $(wrn) "zinit update skipped/failed"
	@$(ok) "update complete"

# ── doctor (read-only diagnostics; never mutates state) ──────────────────────
.PHONY: doctor
doctor:
	@printf "\n$(CYAN)── environment diagnostics ────────────────────$(RESET)\n"; \
	printf "  OS/Make   : %s | %s\n" "$$(uname -srm)" "$$($(MAKE) --version | head -n 1)"; \
	printf "  CONF/XDG  : CONF=$(CONF) | XDG_CONFIG_HOME=$(XDG_CONFIG_HOME)\n"; \
	printf "  TERM/RGB  : TERM=%s | COLORTERM=%s | LANG=%s\n" "$${TERM:-unset}" "$${COLORTERM:-unset}" "$${LANG:-unset}"; \
	printf "  tmux      : %s\n" "$$(tmux -V 2>/dev/null || echo missing)"; \
	if infocmp tmux-256color >/dev/null 2>&1; then \
	  printf "  terminfo  : tmux-256color OK (%s)\n" "$$(infocmp -1 tmux-256color 2>/dev/null | head -n 1)"; \
	else \
	  printf "  terminfo  : $(YELLOW)tmux-256color MISSING$(RESET)\n"; \
	fi; \
	if [ "$(UNAME)" = "Linux" ]; then \
	  printf "  glibc     : %s\n" "$$(ldd --version 2>&1 | head -n 1 || echo unknown)"; \
	fi; \
	$(MAKE) --no-print-directory check || true

# ── check (strict verification gate; exits non-zero on failure) ──────────────
.PHONY: check
check:
	@set -u; \
	xdg_config="$(XDG_CONFIG_HOME)"; \
	failed=0; \
	printf "\n$(CYAN)── effective configuration ────────────────────$(RESET)\n"; \
	tmux_config=$$(tmux display-message -p '#{config_files}' 2>/dev/null || true); \
	if [ -n "$$tmux_config" ]; then \
	  printf "  $(GREEN)✓$(RESET)  %-12s %s\n" tmux "$$tmux_config"; \
	elif [ -r "$$xdg_config/tmux/tmux.conf" ]; then \
	  printf "  $(GREEN)✓$(RESET)  %-12s %s (server not running)\n" tmux "$$xdg_config/tmux/tmux.conf"; \
	else \
	  printf "  $(RED)✗$(RESET)  %-12s no effective XDG config\n" tmux; \
	  failed=1; \
	fi; \
	git_config="$$xdg_config/git/config"; \
	if [ -r "$$git_config" ] && git config --global --show-origin --list 2>/dev/null | \
	    awk -F '\t' -v origin="file:$$git_config" '$$1 == origin { found=1 } END { exit !found }'; then \
	  printf "  $(GREEN)✓$(RESET)  %-12s %s\n" git "$$git_config"; \
	else \
	  printf "  $(RED)✗$(RESET)  %-12s %s is not loaded\n" git "$$git_config"; \
	  failed=1; \
	fi; \
	zdotdir=$$(HOME="$(HOME)" env -u ZDOTDIR -u XDG_CONFIG_HOME zsh -lc 'printf %s "$${ZDOTDIR:-}"' 2>/dev/null || true); \
	if [ "$$zdotdir" = "$(CONF)/zsh" ]; then \
	  printf "  $(GREEN)✓$(RESET)  %-12s %s\n" zsh "$$zdotdir"; \
	else \
	  printf "  $(RED)✗$(RESET)  %-12s expected %s, got %s\n" zsh "$(CONF)/zsh" "$${zdotdir:-unset}"; \
	  failed=1; \
	fi; \
	_check_commands() { \
	  mode="$$1"; shift; \
	  for cmd in "$$@"; do \
	    if ! command -v "$$cmd" >/dev/null 2>&1; then \
	      if [ "$$mode" = "required" ]; then \
	        printf "  $(RED)✗$(RESET)  %-12s missing (required)\n" "$$cmd"; \
	        failed=1; \
	      else \
	        printf "  $(YELLOW)!$(RESET)  %-12s missing (optional)\n" "$$cmd"; \
	      fi; \
	      continue; \
	    fi; \
	    case "$$cmd" in tmux) version_arg=-V ;; *) version_arg=--version ;; esac; \
	    if version_output=$$("$$cmd" "$$version_arg" 2>&1); then \
	      version_output=$$(printf '%s\n' "$$version_output" | head -n 1); \
	      printf "  $(GREEN)✓$(RESET)  %-12s %s\n" "$$cmd" "$$version_output"; \
	    else \
	      status=$$?; \
	      version_output=$$(printf '%s\n' "$$version_output" | head -n 1); \
	      printf "  $(RED)✗$(RESET)  %-12s unusable (exit %s): %s\n" "$$cmd" "$$status" "$$version_output"; \
	      failed=1; \
	    fi; \
	  done; \
	}; \
	printf "\n$(CYAN)── required tools ─────────────────────────────$(RESET)\n"; \
	_check_commands required $(REQUIRED_CMDS); \
	printf "\n$(CYAN)── base tools (Makefile) ──────────────────────$(RESET)\n"; \
	_check_commands optional $(BASE_COMMANDS); \
	printf "\n$(CYAN)── user tools (zinit / local) ─────────────────$(RESET)\n"; \
	_check_commands optional $(ZINIT_COMMANDS); \
	printf "\n"; \
	exit $$failed
