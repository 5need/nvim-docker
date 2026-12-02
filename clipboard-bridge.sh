#!/usr/bin/env bash
# Relays config/init.lua's clipboard provider to the real Windows clipboard.
#
# WSL interop (running a Windows .exe) can't be reached from inside the nvim
# container at all: it relies on a vsock connection that breaks across Docker's
# own PID/network namespaces. So this runs on the host instead, and nvim talks
# to it through named pipes under ~/.cache/nvim-docker-clipboard, which is
# inside the already-shared /home/mccullen bind mount.
#
# Uses win32yank.exe rather than clip.exe/powershell.exe: a fresh PowerShell
# process takes ~200ms to start up just for Get-Clipboard. win32yank is a tiny
# native binary, but still only fast (~35ms) when it runs from a real NTFS
# path - launched from this WSL-side filesystem it's just as slow (~150-200ms,
# DrvFs/9p overhead), so a cached copy is kept under the real Windows
# %LOCALAPPDATA% instead.
set -euo pipefail

BRIDGE_DIR="$HOME/.cache/nvim-docker-clipboard"
COPY_FIFO="$BRIDGE_DIR/copy.fifo"
PASTE_REQUEST_FIFO="$BRIDGE_DIR/paste-request.fifo"
PASTE_RESPONSE_FIFO="$BRIDGE_DIR/paste-response.fifo"

CMD_EXE=/mnt/c/Windows/System32/cmd.exe
if [ ! -x "$CMD_EXE" ] || ! command -v wslpath >/dev/null 2>&1; then
  # Not on WSL (or no interop) - nothing to bridge. config/init.lua falls
  # back to OSC 52 when these fifos don't exist.
  exit 0
fi

local_appdata_win=$("$CMD_EXE" /c "echo %LOCALAPPDATA%" 2>/dev/null | tr -d '\r\n')
local_appdata_wsl=$(wslpath -u "$local_appdata_win" 2>/dev/null || true)
[ -n "$local_appdata_wsl" ] && [ -d "$local_appdata_wsl" ] || exit 0

WIN32YANK_CACHE="$HOME/.local/share/win32yank/win32yank.exe"
if [ ! -x "$WIN32YANK_CACHE" ]; then
  mkdir -p "$(dirname "$WIN32YANK_CACHE")"
  tmp_zip="$(mktemp --suffix=.zip)"
  if curl -fsSL -o "$tmp_zip" "https://github.com/equalsraf/win32yank/releases/latest/download/win32yank-x64.zip"; then
    unzip -o -j "$tmp_zip" win32yank.exe -d "$(dirname "$WIN32YANK_CACHE")" >/dev/null
  fi
  rm -f "$tmp_zip"
fi
[ -x "$WIN32YANK_CACHE" ] || exit 0

WIN32YANK_NATIVE_DIR="$local_appdata_wsl/nvim-docker-win32yank"
WIN32YANK_NATIVE="$WIN32YANK_NATIVE_DIR/win32yank.exe"
mkdir -p "$WIN32YANK_NATIVE_DIR"
cp -f "$WIN32YANK_CACHE" "$WIN32YANK_NATIVE"

mkdir -p "$BRIDGE_DIR"
rm -f "$COPY_FIFO" "$PASTE_REQUEST_FIFO" "$PASTE_RESPONSE_FIFO"
mkfifo "$COPY_FIFO" "$PASTE_REQUEST_FIFO" "$PASTE_RESPONSE_FIFO"

while true; do
  "$WIN32YANK_NATIVE" -i --crlf < "$COPY_FIFO"
done &
copy_pid=$!

while true; do
  read -r _ < "$PASTE_REQUEST_FIFO"
  "$WIN32YANK_NATIVE" -o --lf > "$PASTE_RESPONSE_FIFO"
done &
paste_pid=$!

cleanup() {
  kill "$copy_pid" "$paste_pid" 2>/dev/null
  rm -f "$COPY_FIFO" "$PASTE_REQUEST_FIFO" "$PASTE_RESPONSE_FIFO"
}
trap cleanup EXIT

wait
