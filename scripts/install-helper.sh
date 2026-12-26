#!/usr/bin/env zsh
set -euo pipefail
ROOT="${0:A:h:h}"
SRC="$ROOT/build/com.minifan.smcwrite"
DST="/Library/PrivilegedHelperTools/com.minifan.smcwrite"
[[ -x "$SRC" ]] || { echo "请先运行 scripts/build.sh"; exit 1; }
sudo install -o root -g wheel -m 4755 "$SRC" "$DST"
echo "已安装特权 helper：$DST"
echo "卸载：sudo rm -f \"$DST\""
