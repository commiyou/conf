#!/usr/bin/env zsh

emulate -L zsh
setopt err_return pipe_fail

typeset -gr TEST_DIR=${0:A:h}
typeset -gr ZSH_DIR=${TEST_DIR:h}
typeset -gr MODULE_FILE=$ZSH_DIR/zshrc.d/iterm2-remote.zsh

fail() {
  print -u2 -r -- "FAIL: $*"
  return 1
}

[[ -r $MODULE_FILE ]] || fail "missing $MODULE_FILE"

ZDOTDIR=$ZSH_DIR
ITERM_SHELL_INTEGRATION_INSTALLED=Yes
_ITERM2_REMOTE_FORCE_TTY=1
TERM=xterm-256color

typeset -gr TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/iterm2-remote-test.XXXXXX")
typeset -gr TMP_OUT=$TMP_DIR/out
trap 'rm -rf -- "$TMP_DIR"' EXIT INT TERM

run_sync() {
  _iterm2_remote_sync >| "$TMP_OUT"
  IFS= read -r -d '' "$1" < "$TMP_OUT" || true
}

# 1. Sourcing must produce zero stdout (p10k instant-prompt safe).
source_out=$(source "$MODULE_FILE")
[[ -z $source_out ]] || fail "sourcing produced output: $source_out"
source "$MODULE_FILE"

# 2. Local macOS without SSH_CONNECTION emits nothing.
(
  OSTYPE=darwin24.0
  XDG_STATE_HOME=$TMP_DIR/state-empty
  unset SSH_CONNECTION TMUX _ITERM2_REMOTE_FQDN _ITERM2_REMOTE_LAST_KEY
  run_sync out
  [[ -z $out ]] || fail "expected empty output on local darwin, got: $out"
)

# 3. Linux outside tmux emits raw OSC 1337 once, then deduplicates.
(
  OSTYPE=linux-gnu
  XDG_STATE_HOME=$TMP_DIR/state-live
  mkdir -p -- "$XDG_STATE_HOME/fserver"
  unset SSH_CONNECTION TMUX FSERVER_URL FSERVER_PORT _ITERM2_REMOTE_FQDN _ITERM2_REMOTE_LAST_KEY
  ITERM2_REMOTE_HOST=dev.example.baidu.com
  run_sync out1
  b64_default=$(printf '%s' 'http://dev.example.baidu.com:8113' | base64 | tr -d '\r\n')
  expected1=$'\033]1337;RemoteHost='"${USER}@dev.example.baidu.com"$'\007\033]1337;SetUserVar=fserver_base='"${b64_default}"$'\007'
  [[ $out1 == $expected1 ]] || fail "unexpected raw output: ${(V)out1} != ${(V)expected1}"

  run_sync out2
  [[ -z $out2 ]] || fail "expected dedup empty output on second call, got: ${(V)out2}"

  # 3b. Live runtime file (port=8115, pid=$$) is picked up automatically.
  printf 'port=8115\npid=%s\n' "$$" >| "$XDG_STATE_HOME/fserver/runtime"
  run_sync out_rt1
  b64_rt1=$(printf '%s' 'http://dev.example.baidu.com:8115' | base64 | tr -d '\r\n')
  expected_rt1=$'\033]1337;RemoteHost='"${USER}@dev.example.baidu.com"$'\007\033]1337;SetUserVar=fserver_base='"${b64_rt1}"$'\007'
  [[ $out_rt1 == $expected_rt1 ]] || fail "unexpected runtime 8115 output: ${(V)out_rt1}"

  # 3c. Updating runtime file to 8116 re-emits.
  printf 'port=8116\npid=%s\n' "$$" >| "$XDG_STATE_HOME/fserver/runtime"
  run_sync out_rt2
  b64_rt2=$(printf '%s' 'http://dev.example.baidu.com:8116' | base64 | tr -d '\r\n')
  expected_rt2=$'\033]1337;RemoteHost='"${USER}@dev.example.baidu.com"$'\007\033]1337;SetUserVar=fserver_base='"${b64_rt2}"$'\007'
  [[ $out_rt2 == $expected_rt2 ]] || fail "unexpected runtime 8116 output: ${(V)out_rt2}"

  # 3d. Stale runtime file (dead PID) falls back to 8113.
  zsh -c 'exit 0' &
  dead_pid=$!
  wait "$dead_pid"
  printf 'port=8117\npid=%s\n' "$dead_pid" >| "$XDG_STATE_HOME/fserver/runtime"
  run_sync out_stale
  [[ $out_stale == $expected1 ]] || fail "expected fallback to 8113 on dead PID, got: ${(V)out_stale}"

  # Restore live runtime file to verify FSERVER_PORT & FSERVER_URL precedence.
  printf 'port=8115\npid=%s\n' "$$" >| "$XDG_STATE_HOME/fserver/runtime"

  # 4a. FSERVER_PORT overrides live runtime file.
  FSERVER_PORT=8114
  run_sync out_port
  b64_port=$(printf '%s' 'http://dev.example.baidu.com:8114' | base64 | tr -d '\r\n')
  expected_port=$'\033]1337;RemoteHost='"${USER}@dev.example.baidu.com"$'\007\033]1337;SetUserVar=fserver_base='"${b64_port}"$'\007'
  [[ $out_port == $expected_port ]] || fail "unexpected port override output: ${(V)out_port}"

  # 4b. FSERVER_URL strips trailing slash and overrides both.
  FSERVER_URL='http://127.0.0.1:18113/'
  run_sync out_url
  b64_url=$(printf '%s' 'http://127.0.0.1:18113' | base64 | tr -d '\r\n')
  expected_url=$'\033]1337;RemoteHost='"${USER}@dev.example.baidu.com"$'\007\033]1337;SetUserVar=fserver_base='"${b64_url}"$'\007'
  [[ $out_url == $expected_url ]] || fail "unexpected url override output: ${(V)out_url}"

  # 5. Inside tmux wraps both sequences in DCS passthrough.
  TMUX='/tmp/tmux-1000/default,1,0'
  run_sync out_tmux
  expected_tmux=$'\033Ptmux;\033\033]1337;RemoteHost='"${USER}@dev.example.baidu.com"$'\007\033\\\033Ptmux;\033\033]1337;SetUserVar=fserver_base='"${b64_url}"$'\007\033\\'
  [[ $out_tmux == $expected_tmux ]] || fail "unexpected tmux passthrough output: ${(V)out_tmux}"
)

print -r -- PASS
