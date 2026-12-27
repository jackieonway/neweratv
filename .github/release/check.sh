#!/usr/bin/env bash
set -euo pipefail
cd "$1"
test "$(find . -mindepth 1 -printf '%P\n' | LC_ALL=C sort)" = $'LICENSE\nneweratv-server'
test -z "$(find . -mindepth 1 ! -type f -print -quit)"
test -s LICENSE
test "$(stat -c %s LICENSE)" -lt 65536
test "$(stat -c %s neweratv-server)" -lt 104857600
case "$ARCH" in
  amd64) machine='Advanced Micro Devices X86-64' ;;
  arm64) machine='AArch64' ;;
  *) exit 1 ;;
esac
readelf -h neweratv-server | grep -F "Machine:" | grep -F "$machine"
readelf -S neweratv-server > "$RUNNER_TEMP/sections"
if grep -Eq '\.debug_|\.symtab' "$RUNNER_TEMP/sections"; then exit 1; fi
if grep -aEq 'BEGIN [A-Z ]*PRIVATE KEY|/home/runner/work/|gh[pousr]_[A-Za-z0-9]{36}|sourceMappingURL=data:' LICENSE neweratv-server; then exit 1; fi
