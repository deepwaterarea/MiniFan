#!/usr/bin/env zsh
set -euo pipefail
ROOT="${0:A:h:h}"
BUILD="$ROOT/build"
SDK="$(xcrun --show-sdk-path)"
CACHE="/tmp/minifan-module-cache"
mkdir -p "$BUILD" "$CACHE"

echo "[1/3] CSMCKit"
clang -c -O2 -fPIC -arch arm64 -mmacosx-version-min=14.0 -isysroot "$SDK" \
  -I"$ROOT/Sources/CSMCKit" "$ROOT/Sources/CSMCKit/CSMCKit.c" -o "$BUILD/CSMCKit.o"
ar rcs "$BUILD/libCSMCKit.a" "$BUILD/CSMCKit.o"

echo "[2/3] MiniFan menu bar app"
swiftc -O -target arm64-apple-macosx14.0 -sdk "$SDK" -module-cache-path "$CACHE" \
  -I"$ROOT/Sources/CSMCKit" -L"$BUILD" -lCSMCKit \
  -framework AppKit -framework QuartzCore -framework IOKit -framework CoreFoundation \
  "$ROOT/Sources/Core/ThermalReader.swift" \
  "$ROOT/Sources/Core/FanController.swift" \
  "$ROOT/Sources/Core/Config.swift" \
  "$ROOT/Sources/Core/LaunchAtLogin.swift" \
  "$ROOT/Sources/App/MenuBarView.swift" \
  "$ROOT/Sources/App/main.swift" \
  -o "$BUILD/MiniFan"

echo "[3/3] privileged SMC helper"
swiftc -O -target arm64-apple-macosx14.0 -sdk "$SDK" -module-cache-path "$CACHE" \
  -I"$ROOT/Sources/CSMCKit" -L"$BUILD" -lCSMCKit \
  -framework IOKit -framework CoreFoundation \
  "$ROOT/Sources/Helper/main.swift" \
  -o "$BUILD/com.minifan.smcwrite"

echo "[4/4] Bundle MiniFan.app"
APP="$BUILD/MiniFan.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BUILD/MiniFan" "$APP/Contents/MacOS/MiniFan"
if [[ ! -f "$ROOT/Resources/AppIcon.icns" ]]; then
  (cd "$ROOT" && swift scripts/generate_icon.swift "$ROOT/Resources" >/dev/null) || true
fi
[[ -f "$ROOT/Resources/AppIcon.icns" ]] && cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>MiniFan</string>
    <key>CFBundleDisplayName</key><string>MiniFan</string>
    <key>CFBundleExecutable</key><string>MiniFan</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>com.minifan.app</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleVersion</key><string>0.1</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
echo "[5/5] Ad-hoc codesign"
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "Build OK: $APP  $BUILD/com.minifan.smcwrite"
