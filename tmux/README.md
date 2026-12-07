# Tmux 配置说明

---

## 基本设置

| 项目 | 值 |
|------|----|
| **Prefix 键** | `M-;`（Alt+;） |
| **鼠标** | 关闭 |
| **窗口编号** | 从 1 开始 |
| **历史行数** | 10000 |
| **状态栏** | 本地在顶部，SSH 连接时在底部 |
| **默认 shell** | zsh |
| **新窗格终端类型** | `tmux-256color` |
| **新版配置** | tmux 3.8，Catppuccin Latte/Mocha |
| **剪贴板** | OSC 52 透传，支持远端复制 |

---

## 前缀键说明

所有需要 prefix 的命令先按 `M-;`（Alt+;），再按后续键。  
下表中 `<prefix>` 表示此组合。

---

## Session / Window / Pane

### Session

| 快捷键 | 功能 |
|--------|------|
| `<prefix> C` | 在当前路径新建 session |
| `<prefix> d` | detach 当前 session |
| `<prefix> D` | detach 其他所有 session |
| `M-s`（无 prefix） | 交互选择 session / window 树 |

### Window

| 快捷键 | 功能 |
|--------|------|
| `C-0` ~ `C-9` | 直接跳到对应编号的 window（无需 prefix） |
| `<prefix> M-;` | 切换到上一个活跃 window |
| `<prefix> a` | 同上（last-window） |
| `<prefix> C-[` | 上一个 window |
| `<prefix> C-]` | 下一个 window |
| `<prefix> e` | 用 `$EDITOR` 编辑 tmux.conf，保存后自动 reload |
| `<prefix> r` | reload tmux.conf |
| `<prefix> T`（Shift+t） | 循环自动检测、强制浅色、强制深色 |
| `<prefix> C-s` | 显示/隐藏状态栏 |

### Pane 分割

| 快捷键 | 功能 |
|--------|------|
| `M--`（无 prefix） | 水平分割（上下），继承当前路径 |
| `M-\`（无 prefix） | 垂直分割（左右），继承当前路径 |
| `<prefix> -` | 水平分割，打开 bash |
| `<prefix> \` 或 `\|` | 垂直分割，打开 bash |
| `<prefix> q` | 关闭当前 pane |

### Pane 导航

| 快捷键 | 功能 |
|--------|------|
| `<prefix> [` | 选择上一个 pane |
| `<prefix> ]` | 选择下一个 pane |
| `<prefix> >` | 与下一个 pane 交换位置 |
| `<prefix> <` | 与上一个 pane 交换位置 |
| `<prefix> C-o` | 轮换 pane（swap -D） |

### Pane 大小调整（可连续按）

| 快捷键 | 功能 |
|--------|------|
| `<prefix> H` | 向左扩展 2 格 |
| `<prefix> J` | 向下扩展 2 格 |
| `<prefix> K` | 向上扩展 2 格 |
| `<prefix> L` | 向右扩展 2 格 |

### Layout

| 快捷键 | 功能 |
|--------|------|
| `M-=`（无 prefix） | 均匀分布（垂直） |
| `<prefix> M-=` | 均匀分布（水平） |
| `M-z`（无 prefix） | 最大化/还原当前 pane（zoom） |
| `<prefix> M-z` | 切换为 main-horizontal 布局 |

---

## Copy 模式

| 快捷键 | 功能 |
|--------|------|
| `<prefix> Enter` | 进入 copy 模式 |
| `v` | 开始选择（vi 风格） |
| `C-v` | 矩形选择 |
| `y` | 复制并退出 |
| `H` / `L` | 行首 / 行尾 |
| `Escape` | 取消 |

---

## Paste Buffer

| 快捷键 | 功能 |
|--------|------|
| `<prefix> b` | 列出所有 paste buffer |
| `<prefix> p` | 粘贴最新 buffer |
| `<prefix> C-p` | 交互选择 buffer 粘贴 |

---

## 嵌套会话（本地+远端）

SSH 到远端时，本地和远端都运行 tmux，可用 F4 切换前缀键的归属：

| 按键 | 效果 |
|------|------|
| `F4` | 挂起本地 prefix，按键直接发给远端 tmux |
| `F4`（再次） | 恢复本地 prefix |

状态栏右侧显示 `OFF` 表示本地 prefix 已挂起。

---

## vim-tmux-navigator

与 Neovim 集成，在 pane 和 nvim split 之间无缝跳转：

| 快捷键 | 功能 |
|--------|------|
| `C-h` | 向左跳（pane 或 nvim window） |
| `C-j` | 向下跳 |
| `C-k` | 向上跳 |
| `C-l` | 向右跳 |

---

## 状态栏说明

```
 ❐ session名  [PREFIX]          窗口列表          Google: Ok  2026-12-07 14:30 [OFF]
```

- 左侧用强调色显示 session 名，激活前缀键时显示 `PREFIX`
- 右侧显示网络状态与时间，F4 挂起本地快捷键时显示 `OFF`
- 当前窗口用强调色背景和粗体，最大化 pane 时显示 `↗`
- 上一个窗口用强调色文字，有活动的窗口加下划线

## 配置结构

`tmux.conf` 链接到 `.tmux.conf`，主入口按当前 server 的能力加载配置。

| 文件 | 内容 |
|------|------|
| `terminal.conf` | `tmux-256color`、RGB、CSI-u 扩展按键、剪贴板与环境变量 |
| `core.conf` | session、window、pane 与状态栏位置 |
| `keys.conf` | 现有快捷键、reload、主题循环与 F4 |
| `theme.conf` | Catppuccin 色板和按客户端展开的状态栏样式 |
| `plugins.conf` | TPM 与现有插件加载 |
| `legacy.conf` / `legacy-theme.conf` | 基线配置，供旧 server 使用 |
| `tests/verify_config.py` | 独立 server 与模拟终端测试 |

迁移后的配置使用 tmux 3.8 原生主题颜色。未提供原生主题功能的旧 server
会加载基线配置。同步配置时应同步整个 `tmux` 目录。

## 自动浅色与深色主题

色板使用 Catppuccin palette v1.8.0，固定到提交
`07d02aa110ef9eb7e7427afca5c73ba9cf7f8ebd`。许可证见 `CATPPUCCIN-LICENSE`。

| 元素 | Latte 浅色 | Mocha 深色 |
|------|------------|------------|
| 状态栏底色 | `#eff1f5` | `#1e1e2e` |
| 主要文字 | `#4c4f69` | `#cdd6f4` |
| 次要文字 | `#5c5f77` | `#a6adc8` |
| 当前窗口 / 活跃边框 | `#1e66f5` | `#89b4fa` |
| 强调块文字 | `#ffffff` | `#1e1e2e` |
| 选区底色 | `#ccd0da` | `#313244` |
| 前缀键 / 提醒 | `#d20f39` | `#f38ba8` |

自动模式下，每个客户端分别使用终端报告的主题。浅色与深色客户端同时
连接时，各自的底栏会匹配自己的终端。终端尚未报告主题时使用终端默认颜色，报告到达后应用对应色板。
也可以显式强制浅色或深色。

按 `Alt+;`，再按 `Shift+t`，循环自动检测、强制浅色和强制深色。
强制选择作用于当前 server，自动检测按客户端生效。reload 保留强制选择。

```sh
tmux set-option -s theme detect
tmux set-option -s theme light
tmux set-option -s theme dark
```

```sh
tmux source-file "${XDG_CONFIG_HOME:-$HOME/conf}/tmux/tmux.conf"
```

iTerm2 的 Profile 控制终端底色与程序输出的 ANSI 颜色。tmux 配置采用
Latte/Mocha 色板，适合配合相应的 iTerm2 Profile 使用。

[Catppuccin 色板来源](https://github.com/catppuccin/palette/tree/07d02aa110ef9eb7e7427afca5c73ba9cf7f8ebd)

## 43 的启动入口

43 的 `~/.local/bin/tmux` 将顶层命令连接到 `tmux38` socket，启动 tmux 3.8。
在已有会话内部，命令使用该会话的 socket。显式 `-L` / `-S` 参数指定目标 server。

从旧会话切换时，先按 `Alt+;`，再按 `d`，然后执行以下命令。

```zsh
rehash
tmux
```

检查当前实际连接的 server 版本。

```sh
tmux display-message -p '#{version}'
```

访问旧的 default server。

```sh
tmux -L default attach
```

## 验证

测试会创建独立 socket 下的临时 server，通过 PTY 模拟浅色和深色终端。
测试覆盖配置加载、UTF-8、快捷键、插件加载、reload、双客户端主题、F4、分屏、
Enter / Shift+Enter 区分、无主题报告终端的回退和配色对比度。

```sh
python3 ~/conf/tmux/tests/verify_config.py \
  --tmux ~/.local/opt/tmux-3.8/bin/tmux \
  --legacy-tmux ~/miniconda3/bin/tmux
```

测试还会在首次 attach 时检查 `%config-error`，并确认 `repeat-time=600` 设置在全局 session 选项中。

`--legacy-tmux` 可选，用于验证 3.3a server 的基线配置加载。

---

## 插件

| 插件 | 功能 |
|------|------|
| `tmux-plugins/tpm` | 插件管理器 |
| `christoomey/vim-tmux-navigator` | Neovim ↔ tmux pane 无缝跳转 |
| `tmux-plugins/tmux-online-status` | 状态栏网络状态 |

前缀键高亮使用 tmux 内置的 `client_prefix` 格式变量。

更新插件：`<prefix> U`（tpm 内置）
