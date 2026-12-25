#!/bin/sh
# Retired legacy installer (previously invoked LunarVim/Ubuntu Bionic steps directly).
# Use Makefile targets instead:
#   make bootstrap  - full setup (tools + install + check)
#   make install    - offline idempotent config deployment
#   make doctor     - read-only environment diagnostics
#   make check      - strict verification gate
printf 'install.sh is retired. Use: make bootstrap | make install | make doctor | make check\n' >&2
exit 1
