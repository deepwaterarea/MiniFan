#!/usr/bin/env zsh
set -euo pipefail
ROOT="${0:A:h:h}"
VERSION="0.1.1"
DIST="$ROOT/dist"
STAGE="$ROOT/.build/dmg-stage"

"$ROOT/scripts/build.sh"

rm -rf "$STAGE" "$DIST"
mkdir -p "$STAGE" "$DIST"

cp -R "$ROOT/build/MiniFan.app" "$STAGE/"
cp "$ROOT/build/com.minifan.smcwrite" "$STAGE/"
cp "$ROOT/README.md" "$ROOT/DEVLOG.md" "$ROOT/LICENSE" "$ROOT/LICENSE-CSMCKit.txt" "$STAGE/"

cat > "$STAGE/Install-Helper.command" <<'SH'
#!/bin/zsh
cd "$(dirname "$0")"
if [[ ! -f com.minifan.smcwrite ]]; then
  echo "找不到 com.minifan.smcwrite"
  exit 1
fi
echo "将安装特权 helper 到 /Library/PrivilegedHelperTools/，需要输入管理员密码。"
sudo install -o root -g wheel -m 4755 com.minifan.smcwrite /Library/PrivilegedHelperTools/com.minifan.smcwrite && echo "helper 已安装，可以打开 MiniFan.app 了。"
SH
chmod +x "$STAGE/Install-Helper.command"

hdiutil create -volname "MiniFan $VERSION" -srcfolder "$STAGE" -ov -format UDZO "$DIST/MiniFan-$VERSION.dmg"
rm -rf "$STAGE"
echo "DMG: $DIST/MiniFan-$VERSION.dmg"
