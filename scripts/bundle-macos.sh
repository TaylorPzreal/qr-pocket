#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "QR Pocket can only be built on macOS." >&2
    exit 1
fi

VERSION="$(bash "$ROOT/scripts/version.sh")"
cargo build --locked --release
NATIVE="$(cargo run --locked --quiet --release -- --native-path)"
APP="$ROOT/dist/QR Pocket.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$NATIVE" "$APP/Contents/MacOS/QR Pocket"
chmod +x "$APP/Contents/MacOS/QR Pocket"
cp "$(dirname "$NATIVE")/qrcli" "$APP/Contents/MacOS/qrcli"
chmod +x "$APP/Contents/MacOS/qrcli"
# Include SwiftPM resources and a direct app resource for standalone launches.
NATIVE_DIR="$(dirname "$NATIVE")"
for RESOURCE in "$NATIVE_DIR"/*.bundle; do
    [[ -d "$RESOURCE" ]] || continue
    ditto "$RESOURCE" "$APP/Contents/Resources/$(basename "$RESOURCE")"
done
cp "$ROOT/native/Sources/assets/logo.webp" "$APP/Contents/Resources/logo.webp"
cp "$ROOT/scripts/install-cli.sh" "$APP/Contents/Resources/install-cli.sh"
ICONSET="$ROOT/.build-cache/AppIcon.iconset"
mkdir -p "$ICONSET"
for SIZE in 16 32 128 256 512; do
    sips -s format png -z "$SIZE" "$SIZE" "$ROOT/native/Sources/assets/logo.webp" --out "$ICONSET/icon_${SIZE}x${SIZE}.png" >/dev/null
    DOUBLE=$((SIZE * 2))
    sips -s format png -z "$DOUBLE" "$DOUBLE" "$ROOT/native/Sources/assets/logo.webp" --out "$ICONSET/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>QR Pocket</string>
    <key>CFBundleDisplayName</key><string>QR Pocket</string>
    <key>CFBundleIdentifier</key><string>com.qrpocket.manager</string>
    <key>CFBundleExecutable</key><string>QR Pocket</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

# Sign nested executables explicitly before sealing the outer bundle.
codesign --force --sign - "$APP/Contents/MacOS/qrcli"
codesign --force --sign - "$APP/Contents/MacOS/QR Pocket"
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"
plutil -lint "$APP/Contents/Info.plist"
echo "Built: $APP"
echo "Open it with: open \"$APP\""
echo "After copying to /Applications, install the global command with:"
echo '  sudo bash "/Applications/QR Pocket.app/Contents/Resources/install-cli.sh"'
