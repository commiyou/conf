#!/usr/bin/env zsh

emulate -L zsh
setopt err_return no_unset pipe_fail

typeset -gr TEST_DIR=${0:A:h}
typeset -gr ZSH_DIR=${TEST_DIR:h}
typeset -gr CONF_ROOT=${ZSH_DIR:h}
typeset -gr PROFILE_FILE=$CONF_ROOT/profile

fail() {
  print -u2 -r -- "FAIL: $*"
  return 1
}

typeset -gr TMP_HOME=$(mktemp -d "${TMPDIR:-/tmp}/conf-profile-test.XXXXXX")
trap 'rm -rf "$TMP_HOME"' EXIT

mkdir -p "$TMP_HOME/.local/bin" "$TMP_HOME/bin" "$TMP_HOME/p1" "$TMP_HOME/p2" "$TMP_HOME/ld1" "$TMP_HOME/ld2"

# 1. Non-interactive baseline: SOPS_AGE_KEY_FILE, LANG fallback, XDG_RUNTIME_DIR,
#    inherited LD_LIBRARY_PATH cleared and unset when no .ld.path exists.
typeset out
out=$(env -i HOME="$TMP_HOME" USER=tester CONF_DIR="$CONF_ROOT" PATH=/usr/bin:/bin LD_LIBRARY_PATH=/stale/lib \
  sh -c '. "$CONF_DIR/profile"; printf "%s\n%s\n%s\n%s\n" "${SOPS_AGE_KEY_FILE:-}" "${LANG:-}" "${XDG_RUNTIME_DIR:-}" "${LD_LIBRARY_PATH-UNSET}"')
typeset -a lines=(${(f)out})
[[ ${lines[1]:-} == "$TMP_HOME/.config/sops/age/keys.txt" ]] || fail "SOPS_AGE_KEY_FILE mismatch: ${lines[1]:-}"
[[ ${lines[2]:-} == "en_US.UTF-8" ]] || fail "LANG fallback mismatch: ${lines[2]:-}"
[[ ${lines[3]:-} == "$TMP_HOME/.local/run" ]] || fail "XDG_RUNTIME_DIR mismatch: ${lines[3]:-}"
[[ ${lines[4]:-} == "UNSET" ]] || fail "LD_LIBRARY_PATH was not unset: ${lines[4]:-}"

# 2. Existing LANG and SOPS_AGE_KEY_FILE are preserved.
out=$(env -i HOME="$TMP_HOME" USER=tester CONF_DIR="$CONF_ROOT" PATH=/usr/bin:/bin \
  LANG=zh_CN.UTF-8 SOPS_AGE_KEY_FILE=/custom/age.txt \
  zsh -c 'source "$CONF_DIR/profile"; printf "%s\n%s\n" "$LANG" "$SOPS_AGE_KEY_FILE"')
lines=(${(f)out})
[[ ${lines[1]:-} == "zh_CN.UTF-8" ]] || fail "existing LANG overwritten: ${lines[1]:-}"
[[ ${lines[2]:-} == "/custom/age.txt" ]] || fail "existing SOPS_AGE_KEY_FILE overwritten: ${lines[2]:-}"

# 3. ~/.path and ~/.ld.path loaded in order (with ~ expansion, comments ignored,
#    inherited LD_LIBRARY_PATH discarded).
print -r -- "# comment" > "$TMP_HOME/.path"
print -r -- "~/p1" >> "$TMP_HOME/.path"
print -r -- "$TMP_HOME/p2" >> "$TMP_HOME/.path"
print -r -- "/nonexistent-conf-test-dir" >> "$TMP_HOME/.path"

print -r -- "# ld comment" > "$TMP_HOME/.ld.path"
print -r -- "~/ld1" >> "$TMP_HOME/.ld.path"
print -r -- "$TMP_HOME/ld2" >> "$TMP_HOME/.ld.path"
print -r -- "/nonexistent-conf-test-ld" >> "$TMP_HOME/.ld.path"

out=$(env -i HOME="$TMP_HOME" USER=tester CONF_DIR="$CONF_ROOT" PATH=/usr/bin:/bin LD_LIBRARY_PATH=/stale/lib \
  zsh -c 'source "$CONF_DIR/profile"; printf "%s\n%s\n" "$PATH" "${LD_LIBRARY_PATH-UNSET}"')
lines=(${(f)out})
typeset got_path=${lines[1]:-}
typeset got_ld=${lines[2]:-}
[[ $got_path == "$TMP_HOME/.local/bin:$TMP_HOME/bin:$CONF_ROOT/bin:$TMP_HOME/p1:$TMP_HOME/p2:"* ]] ||
  fail "PATH priority mismatch: $got_path"
[[ $got_ld == "$TMP_HOME/ld1:$TMP_HOME/ld2" ]] ||
  fail "LD_LIBRARY_PATH mismatch: $got_ld"

# 4. Login non-interactive zsh (-lc) keeps user/package-manager PATH ahead of /usr/bin.
print -r -- "export CONF_DIR=\"$CONF_ROOT\"" > "$TMP_HOME/.zshenv"
print -r -- '[ -r "$CONF_DIR/profile" ] && . "$CONF_DIR/profile"' >> "$TMP_HOME/.zshenv"
got_path=$(env -i HOME="$TMP_HOME" USER=tester PATH=/usr/bin:/bin zsh -lc 'print -r -- "$PATH"')
typeset -a path_parts=(${(s.:.)got_path})
typeset idx_local=${path_parts[(Ie)$TMP_HOME/.local/bin]}
typeset idx_conf=${path_parts[(Ie)$CONF_ROOT/bin]}
typeset idx_usr=${path_parts[(Ie)/usr/bin]}
(( idx_local > 0 && idx_usr > 0 && idx_local < idx_usr )) ||
  fail "login zsh -lc placed /usr/bin ahead of ~/.local/bin: $got_path"
(( idx_conf > 0 && idx_conf < idx_usr )) ||
  fail "login zsh -lc placed /usr/bin ahead of CONF_DIR/bin: $got_path"

print -r -- PASS
