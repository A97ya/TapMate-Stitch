#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/dist"
mkdir -p "$out"
work=$(mktemp -d "$out/.build.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/TapMate.app"
resources="$app/Contents/Resources"
icons="$work/TapMate.iconset"
mkdir -p "$app/Contents/MacOS" "$resources" "$icons"
cp macos/Info.plist "$app/Contents/"
cp assets/atlas.png assets/parts.json "$resources/"
plutil -lint "$app/Contents/Info.plist"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" assets/icon.png --out "$icons/icon_${size}x${size}.png" >/dev/null
    sips -z "$((size * 2))" "$((size * 2))" assets/icon.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$resources/TapMate.icns"
for arch in arm64 x86_64; do
    xcrun swiftc -swift-version 5 -O -whole-module-optimization -target "$arch-apple-macosx12.0" \
        macos/*.swift -framework AppKit -framework ImageIO -o "$work/$arch"
done
exe="$app/Contents/MacOS/TapMate"
lipo -create "$work/arm64" "$work/x86_64" -output "$exe"
lipo -verify_arch arm64 x86_64 "$exe"
lipo -archs "$exe"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
ditto -c -k --keepParent "$app" "$work/TapMate-Stitch-macOS.zip"
mv "$work/TapMate-Stitch-macOS.zip" "$out/"
