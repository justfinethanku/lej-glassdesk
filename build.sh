#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=15.0
app=.build/GlassDesk.app
tmp=$(mktemp -d)
trap 'rm -f "$tmp/Virtual.o" "$tmp/GlassDesk.iconset/"*.png; rmdir "$tmp/GlassDesk.iconset" "$tmp"' EXIT
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$tmp/GlassDesk.iconset"
cp Info.plist "$app/Contents/Info.plist"
for size in 16 32 128 256 512; do
  base="$tmp/GlassDesk.iconset/icon_${size}x${size}"
  sips -z "$size" "$size" Assets/GlassDesk.png --out "$base.png" >/dev/null
  sips -z "$((size * 2))" "$((size * 2))" Assets/GlassDesk.png --out "$base@2x.png" >/dev/null
done
iconutil -c icns "$tmp/GlassDesk.iconset" -o "$app/Contents/Resources/GlassDesk.icns"
xcrun clang -fobjc-arc -Wall -Wextra -c Sources/Virtual.m -o "$tmp/Virtual.o"
xcrun swiftc -swift-version 5 -O -import-objc-header Sources/Virtual.h Sources/*.swift "$tmp/Virtual.o" -o "$app/Contents/MacOS/GlassDesk"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/GlassDesk" --self-test
