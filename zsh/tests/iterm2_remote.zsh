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

# 6. Under p10k instant prompt (stdout redirected to file, real TTY in __p9k_fd_1),
# _iterm2_remote_sync writes OSC 1337 to __p9k_fd_1 and 0 bytes to stdout.
python3 - "$MODULE_FILE" "$TMP_DIR" <<'PY'
import os, pty, select, subprocess, sys, time

mod_file, tmp_dir = sys.argv[1], sys.argv[2]
master, slave = pty.openpty()
os.set_blocking(master, False)
env = dict(os.environ, TERM="xterm-256color", ITERM_SHELL_INTEGRATION_INSTALLED="Yes", ITERM2_REMOTE_HOST="p9k.example.baidu.com", OSTYPE="linux-gnu")
env.pop("_ITERM2_REMOTE_FORCE_TTY", None)
env.pop("TMUX", None)
stdout_file = os.path.join(tmp_dir, "p9k_stdout.txt")
zsh_code = r'''
OSTYPE=linux-gnu
source "$1"
unset _ITERM2_REMOTE_LAST_KEY _ITERM2_REMOTE_FQDN FSERVER_URL FSERVER_PORT TMUX
__p9k_instant_prompt_active=1
exec {__p9k_fd_1}>&$3
exec 1>"$2"
_iterm2_remote_sync
'''
p = subprocess.Popen(
    ["zsh", "-f", "-c", zsh_code, "zsh", mod_file, stdout_file, str(slave)],
    pass_fds=(slave,),
    stdin=subprocess.DEVNULL,
    stderr=subprocess.PIPE,
    env=env,
)
os.close(slave)
chunks = []
end = time.time() + 2.0
while time.time() < end:
    r, _, _ = select.select([master], [], [], 0.1)
    if not r:
        if chunks or p.poll() is not None:
            break
        continue
    try:
        d = os.read(master, 65536)
        if not d:
            break
        chunks.append(d)
    except OSError:
        break
p.wait(timeout=5)
os.close(master)
stderr_data = p.stderr.read().decode(errors="replace")
assert p.returncode == 0, f"zsh exited {p.returncode}: {stderr_data}"
stdout_data = open(stdout_file, "rb").read()
assert stdout_data == b"", f"expected 0 bytes on redirected stdout, got {stdout_data!r}"
tty_out = b"".join(chunks)
assert b"1337;SetUserVar=fserver_base=" in tty_out, f"missing SetUserVar on __p9k_fd_1: {tty_out!r}"
PY

# 7. macOS local CLI wrappers (_osc8_proxy_local / _osc8_wrap_local_cmd).
(
  OSTYPE=linux-gnu
  unfunction _osc8_proxy_local _osc8_wrap_local_cmd agy claude codex 2>/dev/null || true
  source "$MODULE_FILE"
  for fn in _osc8_proxy_local _osc8_wrap_local_cmd agy claude codex; do
    (( ! $+functions[$fn] )) || fail "unexpected darwin wrapper on linux: $fn"
  done
)

mkdir -p -- "$TMP_DIR/fakebin"
cat >| "$TMP_DIR/fakebin/osc8-fserver-proxy" <<'EOF'
#!/usr/bin/env zsh
print -r -- "PROXY:$*:IS_SANDBOX=${IS_SANDBOX-}"
EOF
chmod +x "$TMP_DIR/fakebin/osc8-fserver-proxy"

for cmd in agy claude codex extra_cli sandbox_cli; do
  cat >| "$TMP_DIR/fakebin/$cmd" <<EOF
#!/usr/bin/env zsh
print -r -- "DIRECT:${cmd}:\$*:IS_SANDBOX=\${IS_SANDBOX-}"
EOF
  chmod +x "$TMP_DIR/fakebin/$cmd"
done

cat >| "$TMP_DIR/test7_nontty.zsh" <<'EOF'
emulate -L zsh
setopt err_return pipe_fail
OSTYPE=darwin24.0
alias agy="agy --a"
alias codex="codex --b"
alias sandbox_cli="IS_SANDBOX=1 sandbox_cli --c"
source "$1"
_osc8_wrap_local_cmd extra_cli sandbox_cli
for fn in _osc8_proxy_local _osc8_wrap_local_cmd agy claude codex extra_cli sandbox_cli; do
  (( $+functions[$fn] )) || { print -u2 -r -- "missing wrapped function: $fn"; return 1; }
done
out_codex=$(codex x)
[[ $out_codex == "DIRECT:codex:--b x:IS_SANDBOX=" ]] || { print -u2 -r -- "unexpected non-tty codex output: $out_codex"; return 1; }
out_sandbox=$(sandbox_cli y)
[[ $out_sandbox == "DIRECT:sandbox_cli:--c y:IS_SANDBOX=1" ]] || { print -u2 -r -- "unexpected non-tty sandbox_cli output: $out_sandbox"; return 1; }
EOF

OSTYPE=darwin24.0 PATH="$TMP_DIR/fakebin:$PATH" zsh -f "$TMP_DIR/test7_nontty.zsh" "$MODULE_FILE"

cat >| "$TMP_DIR/test7_tty.zsh" <<'EOF'
emulate -L zsh
setopt err_return pipe_fail
OSTYPE=darwin24.0
alias agy="agy --a"
alias codex="codex --b"
alias sandbox_cli="IS_SANDBOX=1 sandbox_cli --c"
source "$1"
_osc8_wrap_local_cmd extra_cli sandbox_cli
codex x
sandbox_cli y
OSC8_PROXY_DISABLE=1 codex x
EOF

python3 - "$TMP_DIR/test7_tty.zsh" "$MODULE_FILE" "$TMP_DIR/fakebin" <<'PY'
import os, pty, select, subprocess, sys, time

script_file, mod_file, fakebin = sys.argv[1], sys.argv[2], sys.argv[3]
master, slave = pty.openpty()
os.set_blocking(master, False)
env = dict(
    os.environ,
    TERM="xterm-256color",
    OSTYPE="darwin24.0",
    PATH=f"{fakebin}:{os.environ.get('PATH', '')}",
)
env.pop("OSC8_PROXY_DISABLE", None)
p = subprocess.Popen(
    ["zsh", "-f", script_file, mod_file],
    stdin=slave,
    stdout=slave,
    stderr=slave,
    close_fds=True,
    start_new_session=True,
    env=env,
)
os.close(slave)
chunks = []
end = time.time() + 5.0
while time.time() < end:
    r, _, _ = select.select([master], [], [], 0.1)
    if r:
        try:
            d = os.read(master, 65536)
            if d:
                chunks.append(d)
                continue
        except OSError:
            break
    if p.poll() is not None:
        # Drain any trailing output after child exit.
        while True:
            try:
                d = os.read(master, 65536)
                if not d:
                    break
                chunks.append(d)
            except OSError:
                break
        break
p.wait(timeout=5)
os.close(master)
out = b"".join(chunks).decode(errors="replace").replace("\r\n", "\n")
assert p.returncode == 0, f"zsh exited {p.returncode}: {out!r}"
assert "PROXY:--local -- codex --b x:IS_SANDBOX=" in out, f"missing codex proxy output: {out!r}"
assert "PROXY:--local -- sandbox_cli --c y:IS_SANDBOX=1" in out, f"missing sandbox_cli proxy output: {out!r}"
assert "DIRECT:codex:--b x:IS_SANDBOX=" in out, f"missing OSC8_PROXY_DISABLE fallback: {out!r}"
PY

print -r -- PASS
