#!/usr/bin/env zsh
set -euo pipefail
ROOT="${0:A:h:h}"
VERSION="0.1.3"
DIST="$ROOT/dist"
STAGE="$ROOT/.build/pkg-root"
SCRIPTS="$ROOT/.build/pkg-scripts"

"$ROOT/scripts/build.sh" >/dev/null

rm -rf "$STAGE" "$SCRIPTS"
mkdir -p "$STAGE/Applications" "$STAGE/Library/PrivilegedHelperTools" "$SCRIPTS"

cp -R "$ROOT/build/MiniFan.app" "$STAGE/Applications/"
cp "$ROOT/build/com.minifan.smcwrite" "$STAGE/Library/PrivilegedHelperTools/"
chmod 4755 "$STAGE/Library/PrivilegedHelperTools/com.minifan.smcwrite"

cat > "$SCRIPTS/postinstall" <<'SH'
#!/bin/sh
HELPER="/Library/PrivilegedHelperTools/com.minifan.smcwrite"
chown root:wheel "$HELPER"
chmod 4755 "$HELPER"
pkill -f "/Applications/MiniFan.app/Contents/MacOS/MiniFan" 2>/dev/null || true
exit 0
SH
chmod +x "$SCRIPTS/postinstall"

mkdir -p "$DIST"
pkgbuild --root "$STAGE" --scripts "$SCRIPTS" \
  --identifier com.minifan.pkg --version "$VERSION" --ownership recommended \
  "$DIST/MiniFan-$VERSION.pkg"

rm -rf "$STAGE" "$SCRIPTS"
echo "PKG: $DIST/MiniFan-$VERSION.pkg"
