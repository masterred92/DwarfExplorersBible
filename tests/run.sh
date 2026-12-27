#!/bin/sh
# Offline checks: syntax, lint, mock-client tests, and (optional) API check against Blizzard's UI source.
# Usage: tests/run.sh [path to Gethe/wow-ui-source checkout, forever branch]
# Any failure stops the script with a non-zero exit code (so CI goes red).
set -e
cd "$(dirname "$0")/.."
# Optional Lua 5.1 bindir: export LUA51_BIN=<path to lua 5.1 bindir>. Otherwise lua and luacheck must already be on PATH.
[ -n "${LUA51_BIN:-}" ] && [ -d "$LUA51_BIN" ] && PATH="$LUA51_BIN:$PATH"
for f in *.lua; do luac -p "$f"; done
echo "luac -p OK"
luacheck . --formatter plain
echo "luacheck OK"
for t in tests/test_*.lua; do lua "$t"; done
for src in "$@"; do
  [ -n "$src" ] || continue
  python3 tools/verify_api.py "$src" *.lua > /tmp/verify_api.out || { cat /tmp/verify_api.out; exit 1; }
  echo "API check against $(cat "$src/version.txt" 2>/dev/null || echo unknown): $(tail -1 /tmp/verify_api.out)"
done
