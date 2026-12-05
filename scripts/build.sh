#!/bin/zsh
# Compila Portapapeles.app sin necesidad de Xcode (solo Command Line Tools).
# En un repo clonado la app queda en build/. En la carpeta de proyecto original, en ../output/.
set -euo pipefail

REPO="${0:A:h:h}"
if [[ "${REPO:t}" == "working" && -d "$REPO/../output" ]]; then
  OUT="${REPO:h}/output"
else
  OUT="$REPO/build"
fi
APP="$OUT/Portapapeles.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"

swiftc -O -swift-version 5 -target arm64-apple-macosx14.0 \
  "$REPO/src/main.swift" \
  -o "$APP/Contents/MacOS/Portapapeles"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Portapapeles</string>
  <key>CFBundleDisplayName</key><string>Portapapeles</string>
  <key>CFBundleIdentifier</key><string>com.rodrigoromero.portapapeles</string>
  <key>CFBundleExecutable</key><string>Portapapeles</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP"
echo "OK → $APP"
