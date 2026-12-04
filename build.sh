#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
bundle="$stage/EOS Re-Connect.app"
resources="$bundle/Contents/Resources"
icons="$stage/AppIcon.iconset"
mkdir -p "$bundle/Contents/MacOS" "$resources" "$icons"
cp Info.plist "$bundle/Contents/"
cp Assets/camera.jpg "$resources/"

for size in 16 32 128 256 512; do
    sips -z "$size" "$size" icon.png --out "$icons/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" icon.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$resources/AppIcon.icns"

for arch in arm64 x86_64; do
    /usr/bin/xcrun swiftc -parse-as-library -O -target "$arch-apple-macos13.0" \
        EOSConnect.swift RecoveryView.swift -o "$stage/EOSConnect-$arch"
done
lipo -create "$stage/EOSConnect-arm64" "$stage/EOSConnect-x86_64" \
    -output "$bundle/Contents/MacOS/EOSConnect"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"

ditto "$bundle" "EOS Re-Connect.app"
codesign --verify --strict "EOS Re-Connect.app"
echo "Built EOS Re-Connect.app"
