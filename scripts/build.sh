#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="dist/GlintIsland.app"
mkdir -p .build/AppIcon.iconset "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/Info.plist "$app/Contents/"
install -m 755 scripts/codex-hook.sh "$app/Contents/Resources/"
plutil -lint "$app/Contents/Info.plist"
swift scripts/Icon.swift
iconutil -c icns .build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
for arch in arm64 x86_64; do
  swiftc -O -whole-module-optimization -warnings-as-errors -target "$arch-apple-macos14.0" Sources/*.swift -o ".build/glint-$arch"
done
binary="$app/Contents/MacOS/GlintIsland"
lipo -create .build/glint-arm64 .build/glint-x86_64 -output "$binary"
lipo "$binary" -verify_arch arm64 x86_64
lipo -archs "$binary"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
echo "$app"
