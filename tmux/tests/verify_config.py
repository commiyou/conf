#!/usr/bin/env python3
"""Verify tmux configuration in isolated servers and simulated terminal clients."""

import argparse
import fcntl
import json
import os
from pathlib import Path
import pty
import re
import select
import shlex
import signal
import struct
import subprocess
import tempfile
import termios
import time


class TerminalClient:
    def __init__(self, binary, socket, environment, theme, report=True):
        self.theme = theme
        self.report = report
        self.output = bytearray()
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", 28, 140, 0, 0))
            environment = environment.copy()
            environment["TERM"] = "xterm-256color"
            os.execve(binary, [binary, "-S", socket, "attach", "-t", "verify"], environment)
        self.name = None

    def pump(self, timeout=0.05):
        if not select.select([self.fd], [], [], timeout)[0]:
            return
        try:
            data = os.read(self.fd, 65536)
        except OSError:
            return
        self.output.extend(data)
        colors = {
            "light": {10: "2626/2828/2e2e", 11: "f8f8/f6f6/f2f2"},
            "dark": {10: "f4f4/f4f4/efef", 11: "2525/2626/2b2b"},
        }
        for match in re.finditer(rb"\x1b\](10|11);\?(?:\x07|\x1b\\)", data):
            slot = int(match[1])
            response = f"\x1b]{slot};rgb:{colors[self.theme][slot]}\x1b\\"
            os.write(self.fd, response.encode())
        if self.report and b"\x1b[?996n" in data:
            self.report_theme(self.theme)

    def report_theme(self, theme):
        self.theme = theme
        os.write(self.fd, b"\x1b[?997;2n" if theme == "light" else b"\x1b[?997;1n")

    def press(self, keys):
        os.write(self.fd, keys)

    def close(self):
        try:
            os.kill(self.pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        os.waitpid(self.pid, 0)
        os.close(self.fd)


def contrast(foreground, background):
    def luminance(color):
        channels = [int(color[index:index + 2], 16) / 255 for index in (1, 3, 5)]
        linear = [
            channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055) ** 2.4
            for channel in channels
        ]
        return sum(channel * weight for channel, weight in zip(linear, (0.2126, 0.7152, 0.0722)))

    first, second = sorted((luminance(foreground), luminance(background)))
    return (second + 0.05) / (first + 0.05)


def verify(binary, config, legacy_binary):
    binary = str(Path(binary).resolve())
    config = Path(config).absolute()
    environment = os.environ.copy()
    environment["XDG_CONFIG_HOME"] = str(config.parent.parent)
    environment.pop("TMUX", None)
    environment.pop("TMUX_PANE", None)
    clients = []

    with tempfile.TemporaryDirectory(prefix="tmux-config-check-") as temporary:
        socket = str(Path(temporary) / "modern.sock")

        def tmux(*arguments, check=True):
            result = subprocess.run(
                [binary, "-S", socket, *arguments],
                env=environment,
                capture_output=True,
                text=True,
                timeout=20,
            )
            if check and result.returncode:
                raise AssertionError(f"{arguments}\n{result.stderr}\n{result.stdout}")
            if check and re.search(r"(?m)^.*\.conf:\d+: ", result.stdout):
                raise AssertionError(result.stdout)
            return result.stdout.strip()

        def wait_until(condition, description):
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                for client in clients:
                    client.pump()
                if not clients:
                    time.sleep(0.05)
                if condition():
                    return
            print("CLIENT STATE", tmux("list-clients", "-F",
                                      "#{client_name} theme=#{client_theme} colours=#{client_colours}"))
            print("THEME MODE", tmux("show-options", "-sv", "theme"))
            for client in clients:
                colors = sorted(set(re.findall(rb"(?:38|48);2;\d+;\d+;\d+", client.output)))
                print("RENDERED COLOURS", client.theme, colors)
            raise AssertionError(description)

        try:
            pane_command = "printf '配置验证\\nTERM=%s\\n' \"$TERM\"; sleep 180"
            tmux("-f", str(config), "new-session", "-d", "-s", "verify",
                 "-x", "140", "-y", "28", pane_command)
            # Detached startup can return zero while configuration errors remain queued.
            startup = subprocess.run(
                [binary, "-C", "-S", socket, "attach-session", "-t", "verify"],
                input="detach-client\n",
                env=environment,
                capture_output=True,
                text=True,
                timeout=10,
            )
            assert startup.returncode == 0, startup.stderr
            assert "%config-error" not in startup.stdout, startup.stdout
            print("PASS first attachment reports no queued startup configuration errors")
            ver = tmux("display-message", "-p", "#{version}")
            has_theme = subprocess.run(
                [binary, "-S", socket, "show-options", "-s", "theme"],
                env=environment,
                capture_output=True,
                text=True,
            ).returncode == 0
            expected_term = "tmux-256color" if has_theme else "screen-256color"
            assert tmux("show-options", "-gv", "default-terminal") == expected_term
            assert tmux("show-options", "-gv", "prefix") == "M-;"
            assert tmux("show-options", "-gv", "mouse") == "off"
            assert tmux("show-options", "-gv", "repeat-time") == "600"
            assert tmux("show-options", "-wgv", "mode-keys") == "vi"
            shell = tmux("show-options", "-gv", "default-shell")
            assert Path(shell).is_file(), shell
            wait_until(
                lambda: "配置验证" in tmux("capture-pane", "-p", "-t", "verify:1.1"),
                "UTF-8 fixture did not appear in the pane",
            )
            assert f"TERM={expected_term}" in tmux("capture-pane", "-p", "-t", "verify:1.1")
            if not has_theme:
                theme_file = tmux("show-options", "-gqv", "@theme-file")
                assert theme_file.endswith("/legacy-theme.conf"), theme_file
                overrides = tmux("show-options", "-g", "terminal-overrides")
                assert ":Tc" in overrides, f"legacy terminal-overrides dropped :Tc: {overrides}"
                for _ in range(2):
                    tmux("source-file", str(config))
                assert tmux("show-options", "-g", "terminal-overrides") == overrides
                print(f"PASS legacy fallback + :Tc + reload verified for tmux {ver} (skipping tmux >= 3.8 theme assertions)")
                return
            ver_match = re.match(r"(\d+)\.(\d+)", ver)
            assert ver_match and (int(ver_match.group(1)), int(ver_match.group(2))) >= (3, 8), ver
            assert tmux("show-options", "-sv", "extended-keys-format") == "csi-u"
            print("PASS startup, UTF-8, terminal type, prefix and vi copy mode")

            for table, key, expected in [
                ("root", "M--", "split-window -v"),
                ("root", "M-\\", "split-window -h"),
                ("root", "M-s", "choose-tree -s"),
                ("root", "C-1", "select-window -t :=1"),
                ("prefix", "\\", "split-window -h"),
                ("prefix", "C", "new-session"),
                ("copy-mode-vi", "y", "copy-selection-and-cancel"),
                ("copy-mode-vi", "C-v", "rectangle-toggle"),
            ]:
                assert expected in tmux("list-keys", "-T", table, key), (table, key)
            print("PASS existing navigation, split and copy bindings")
            wait_until(
                lambda: any(
                    " C-h " in line and "select-pane -L" in line
                    for line in tmux("list-keys", "-T", "root").splitlines()
                ),
                "vim-tmux-navigator did not load",
            )
            print("PASS existing vim-tmux-navigator plugin loads")

            feature_rules = tmux("show-options", "-s", "terminal-features")
            overrides = tmux("show-options", "-s", "terminal-overrides")
            environment_rules = tmux("show-options", "-g", "update-environment")
            for _ in range(3):
                tmux("source-file", str(config))
            assert tmux("show-options", "-s", "terminal-features") == feature_rules
            assert tmux("show-options", "-s", "terminal-overrides") == overrides
            assert tmux("show-options", "-g", "update-environment") == environment_rules
            print("PASS repeated reload does not accumulate terminal/environment rules")

            for theme in ("light", "dark"):
                client = TerminalClient(binary, socket, environment, theme)
                clients.append(client)

                def identify():
                    rows = tmux("list-clients", "-F", "#{client_pid}|#{client_name}")
                    for row in rows.splitlines():
                        pid, name = row.split("|", 1)
                        if pid == str(client.pid):
                            client.name = name
                            return True
                    return False

                wait_until(identify, "terminal client did not attach")
                client.report_theme(theme)

            for client in clients:
                wait_until(
                    lambda: tmux("display-message", "-p", "-c", client.name,
                                 "#{client_theme}") == client.theme,
                    "terminal theme report was not recognized",
                )
                client.output.clear()
                tmux("refresh-client", "-S", "-t", client.name)

            expected_backgrounds = {"light": b"48;2;248;246;242", "dark": b"48;2;37;38;43"}
            for client in clients:
                wait_until(
                    lambda: expected_backgrounds[client.theme] in client.output,
                    f"missing {client.theme} Monokai-Tuned background in rendered status bar",
                )
            print("PASS simultaneous light/dark clients render Monokai-Tuned Light/Dark independently")

            first = clients[0]
            first.report_theme("dark")
            wait_until(
                lambda: tmux("display-message", "-p", "-c", first.name,
                             "#{client_theme}") == "dark",
                "light-to-dark transition failed",
            )
            first.report_theme("light")
            wait_until(
                lambda: tmux("display-message", "-p", "-c", first.name,
                             "#{client_theme}") == "light",
                "dark-to-light transition failed",
            )
            assert tmux("display-message", "-p", "-c", clients[1].name,
                        "#{client_theme}") == "dark"
            print("PASS theme changes do not overwrite another client's appearance")

            silent = TerminalClient(binary, socket, environment, "light", report=False)
            clients.append(silent)
            wait_until(
                lambda: str(silent.pid) in tmux("list-clients", "-F", "#{client_pid}").splitlines(),
                "terminal without theme reporting did not attach",
            )
            for row in tmux("list-clients", "-F", "#{client_pid}|#{client_name}").splitlines():
                pid, name = row.split("|", 1)
                if pid == str(silent.pid):
                    silent.name = name
            assert tmux("display-message", "-p", "-c", silent.name, "#{E:@theme-known}") == "0"
            silent.output.clear()
            tmux("set-option", "-s", "theme", "light")
            wait_until(
                lambda: expected_backgrounds["light"] in silent.output,
                "explicit light mode did not work without terminal theme reports",
            )
            tmux("set-option", "-s", "theme", "detect")
            assert tmux("display-message", "-p", "-c", silent.name, "#{E:@theme-known}") == "0"
            clients.remove(silent)
            silent.close()
            print("PASS terminals without theme reports use defaults and support forced themes")

            rendered_themes = {client.pid: client.theme for client in clients}
            for expected in ("light", "dark", "detect"):
                for client in clients:
                    client.output.clear()
                first.press(b"\x1b;T")
                wait_until(
                    lambda: tmux("show-options", "-sv", "theme") == expected,
                    f"prefix T did not select {expected}",
                )
                for client in clients:
                    rendered_theme = client.theme if expected == "detect" else expected
                    background = tmux("display-message", "-p", "-c", client.name,
                                      "#{E:@theme-bg}")
                    assert background == ("themewhite" if rendered_theme == "light" else "themeblack")
                    if rendered_themes[client.pid] != rendered_theme:
                        wait_until(
                            lambda: expected_backgrounds[rendered_theme] in client.output,
                            f"theme mode {expected} did not repaint the client's status bar",
                        )
                    rendered_themes[client.pid] = rendered_theme
            first.press(b"\x1bOS")
            wait_until(lambda: tmux("show-options", "-t", "verify", "-v", "key-table") == "off",
                       "F4 did not suspend prefix handling")
            first.press(b"\x1bOS")
            wait_until(lambda: tmux("display-message", "-p", "-t", "verify", "#{prefix}") == "M-;",
                       "F4 did not restore the prefix")
            print("PASS real keyboard input for theme cycle and F4 nesting")

            first.press(b"\x1b-")
            wait_until(
                lambda: tmux("display-message", "-p", "-t", "verify:1",
                             "#{window_panes}") == "2",
                "Alt+- did not split the pane",
            )
            tmux("copy-mode", "-t", "verify:1.1")
            assert tmux("display-message", "-p", "-t", "verify:1.1", "#{pane_in_mode}") == "1"
            tmux("send-keys", "-t", "verify:1.1", "-X", "cancel")
            assert tmux("display-message", "-p", "-t", "verify:1.1", "#{pane_in_mode}") == "0"
            print("PASS pane split and copy-mode entry/exit")

            shell_report = Path(temporary) / "shell-report.txt"
            wait_until(
                lambda: "❯" in tmux("capture-pane", "-p", "-t", "verify:1.2"),
                "the configured interactive zsh did not reach its normal prompt",
            )
            command = "printf '%s\\n' \"$ZSH_VERSION\" \"${functions[_zsh_tmux_plugin_run]}\" > " + shlex.quote(str(shell_report))
            tmux("send-keys", "-t", "verify:1.2", "-l", command)
            tmux("send-keys", "-t", "verify:1.2", "Enter")
            wait_until(
                lambda: shell_report.exists() and ".local/bin/tmux" in shell_report.read_text(),
                "zsh startup did not install the absolute tmux frontend",
            )
            report = shell_report.read_text()
            assert report.startswith(("5.8", "5.9")), report[:100]
            assert ".local/bin/tmux" in report, "the zsh frontend still resolves tmux through PATH"
            screen = tmux("capture-pane", "-p", "-t", "verify:1.2")
            assert not re.search(r"parse error|no such option|unknown file attribute", screen), screen
            expected_version = f"tmux {ver}"
            has_local_wrapper = os.access(Path.home() / ".local/bin/tmux", os.X_OK)
            if has_local_wrapper:
                test_paths = [
                    "$HOME/miniconda3/bin:$PATH",
                    "$HOME/src/fserver/.venv/bin:$HOME/.local/bin:/usr/bin:/bin",
                ]
            else:
                test_paths = [
                    "$HOME/miniconda3/bin:$PATH",
                    f"{Path(binary).parent}:/usr/bin:/bin",
                ]
            for index, path in enumerate(test_paths):
                version_report = Path(temporary) / f"launcher-version-{index}.txt"
                tmux("send-keys", "-t", "verify:1.2", "-l", f'export PATH="{path}"')
                tmux("send-keys", "-t", "verify:1.2", "Enter")
                command = "tmux -V > " + shlex.quote(str(version_report))
                tmux("send-keys", "-t", "verify:1.2", "-l", command)
                tmux("send-keys", "-t", "verify:1.2", "Enter")
                wait_until(
                    lambda: version_report.exists()
                    and version_report.read_text().strip() == expected_version,
                    f"the tmux frontend did not report {expected_version}",
                )
                assert version_report.read_text().strip() == expected_version
            print("PASS real zsh startup and tmux launcher under PATH changes")

            ready_path = Path(temporary) / "key-input-ready"
            result_path = Path(temporary) / "key-input.json"
            reader_code = f"""
import json, os, select, time, tty
from pathlib import Path
tty.setraw(0)
Path({str(ready_path)!r}).write_text("ready")
keys = []
for _ in range(2):
    if not select.select([0], [], [], 10)[0]:
        raise SystemExit("input timeout")
    keys.append(os.read(0, 64).hex())
    temporary = Path({str(result_path)!r}).with_suffix(".tmp")
    temporary.write_text(json.dumps(keys))
    temporary.replace({str(result_path)!r})
time.sleep(10)
"""
            command = "python3 -c " + shlex.quote(reader_code)
            tmux("new-window", "-d", "-t", "verify", "-n", "key-input", command)
            tmux("select-window", "-t", "verify:key-input")
            wait_until(ready_path.exists, "raw input reader did not start")
            first.press(b"\r")
            wait_until(
                lambda: result_path.exists() and len(json.loads(result_path.read_text())) == 1,
                "plain Enter was not delivered",
            )
            first.press(b"\x1b[13;2u")
            wait_until(
                lambda: len(json.loads(result_path.read_text())) == 2,
                "Shift+Enter was not delivered",
            )
            assert json.loads(result_path.read_text()) == ["0d", "1b5b31333b3275"]
            print("PASS Enter and Shift+Enter reach the application as distinct CSI-u input")

            second = clients.pop()
            second.close()
            palette_report = Path(temporary) / "application-palette.txt"
            palette_code = f"""
import os, select, time, tty
from pathlib import Path
tty.setraw(0)
os.write(1, b"\\x1b]10;?\\x1b\\\\\\x1b]11;?\\x1b\\\\")
reply = b""
deadline = time.monotonic() + 5
while time.monotonic() < deadline:
    if select.select([0], [], [], 0.2)[0]:
        reply += os.read(0, 4096)
    if b"]10;rgb:" in reply and b"]11;rgb:" in reply:
        Path({str(palette_report)!r}).write_bytes(reply)
        break
time.sleep(5)
"""
            command = "python3 -c " + shlex.quote(palette_code)
            tmux("new-window", "-d", "-t", "verify", "-n", "palette-probe", command)
            tmux("select-window", "-t", "verify:palette-probe")
            wait_until(palette_report.exists, "the application did not receive OSC 10/11 colour replies")
            replies = re.findall(
                rb"\x1b\](10|11);rgb:([0-9a-fA-F]{2,4})/([0-9a-fA-F]{2,4})/([0-9a-fA-F]{2,4})",
                palette_report.read_bytes(),
            )
            colors = {
                int(slot): tuple(int(channel[:2], 16) for channel in (red, green, blue))
                for slot, red, green, blue in replies
            }
            assert colors == {10: (38, 40, 46), 11: (248, 246, 242)}, colors
            print("PASS application OSC 10/11 queries receive the terminal's light foreground/background")

            pairs = {
                "Monokai-Tuned Light text": ("#26282e", "#f8f6f2"),
                "Monokai-Tuned Light muted": ("#5e6370", "#f8f6f2"),
                "Monokai-Tuned Light selection": ("#26282e", "#e5e0d6"),
                "Monokai-Tuned Light accent": ("#ffffff", "#0b7285"),
                "Monokai-Tuned Light alert": ("#f8f6f2", "#c41a5c"),
                "Monokai-Tuned Dark text": ("#f4f4ef", "#25262b"),
                "Monokai-Tuned Dark muted": ("#9a9ea8", "#25262b"),
                "Monokai-Tuned Dark selection": ("#f4f4ef", "#343640"),
                "Monokai-Tuned Dark accent": ("#25262b", "#66d9ef"),
                "Monokai-Tuned Dark alert": ("#25262b", "#ff5c8a"),
            }
            for label, pair in pairs.items():
                ratio = contrast(*pair)
                assert ratio >= 4.5, (label, ratio)
                print(f"PASS contrast {label} {ratio:.2f}:1")

            logs = tmux("show-messages")
            errors = [
                line for line in logs.splitlines()
                if re.search(r"message: (?:invalid|unknown)", line, re.IGNORECASE)
            ]
            assert not errors, "\n".join(errors)
        finally:
            for client in clients:
                client.close()
            tmux("kill-server", check=False)

        if legacy_binary:
            legacy_socket = str(Path(temporary) / "legacy.sock")
            try:
                subprocess.run(
                    [legacy_binary, "-S", legacy_socket, "-f", str(config),
                     "new-session", "-d", "-s", "verify", "sleep 60"],
                    env=environment, check=True, capture_output=True, timeout=20,
                )
                result = subprocess.check_output(
                    [legacy_binary, "-S", legacy_socket, "show-options",
                     "-gqv", "@theme-file"], env=environment, text=True,
                ).strip()
                assert result.endswith("/legacy-theme.conf"), result
                print("PASS existing tmux 3.3a server loads the baseline configuration")
            finally:
                subprocess.run(
                    [legacy_binary, "-S", legacy_socket, "kill-server"],
                    env=environment, capture_output=True,
                )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tmux", required=True, help="Path to the tmux 3.8 executable")
    parser.add_argument("--config", type=Path,
                        default=Path(__file__).resolve().parents[1] / "tmux.conf")
    parser.add_argument("--legacy-tmux", help="Optional tmux 3.3a executable")
    args = parser.parse_args()
    verify(args.tmux, args.config, args.legacy_tmux)
