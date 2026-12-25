#!/usr/bin/env python3
"""Idempotently manage the single conf bootstrap block in ~/.zshenv."""

import pathlib
import re
import sys

if len(sys.argv) != 3:
    sys.stderr.write("usage: ensure-zshenv.py <CONF_DIR> <HOME_DIR>\n")
    sys.exit(2)

conf, home = sys.argv[1], sys.argv[2]
zshenv = pathlib.Path(home) / ".zshenv"
begin, end = "# >>> conf managed >>>", "# <<< conf managed <<<"
block = (
    f"{begin}\n"
    f'export CONF_DIR="{conf}"\n'
    f'[ -r "$CONF_DIR/profile" ] && . "$CONF_DIR/profile"\n'
    f"{end}\n"
)

old = zshenv.read_text(encoding="utf-8") if zshenv.exists() else ""
if begin in old and end in old:
    new = re.sub(
        rf"{re.escape(begin)}.*?{re.escape(end)}\n?",
        lambda _: block,
        old,
        count=1,
        flags=re.S,
    )
else:
    legacy_lines = {
        "source ~/conf/profile",
        'source "$HOME/conf/profile"',
        f"[ -f {conf}/profile ] && source {conf}/profile",
        f'export ZDOTDIR="{conf}/zsh"',
    }
    kept = [line for line in old.splitlines(keepends=True) if line.strip() not in legacy_lines]
    prefix = "".join(kept)
    if prefix and not prefix.endswith("\n"):
        prefix += "\n"
    new = prefix + block

if new == old:
    print("  \033[0;33m!\033[0m  ~/.zshenv managed block already up to date — skipping")
else:
    zshenv.parent.mkdir(parents=True, exist_ok=True)
    tmp = zshenv.with_name(".zshenv.tmp")
    tmp.write_text(new, encoding="utf-8")
    tmp.replace(zshenv)
    print(f"  \033[0;32m✓\033[0m  updated ~/.zshenv managed block → {conf}/profile")
