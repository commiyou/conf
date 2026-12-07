#!/usr/bin/env bash
# Claude Code hook: 通过 OSC 9 向终端发送 iTerm2 通知（支持 SSH 远程 + tmux）
# 用法: claude-notify.sh input|done
set -u

event="${1:-done}"
case "$event" in
  input) text="需要你介入" ;;
  done) text="任务已完成" ;;
  *) text="$event" ;;
esac

msg="Claude [$(basename "$PWD")] $text"
esc=$'\033'
seq="${esc}]9;${msg}"$'\a'

# tmux passthrough: 内层 ESC 需要双写，外层用 ESC P tmux; ... ESC \ 包裹
if [ -n "${TMUX:-}" ]; then
  seq="${esc}Ptmux;${seq//$esc/$esc$esc}${esc}\\"
fi

# 写到控制终端（hook 的 stdout 不会到达终端）；无 tty 时静默跳过
{ printf '%s' "$seq" > /dev/tty; } 2>/dev/null || true
exit 0
