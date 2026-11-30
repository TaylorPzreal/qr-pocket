#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "QR Pocket releases must be built on macOS." >&2
    exit 1
fi
# An optional tag must agree with Cargo.toml before any build starts.
VERSION="$(bash "$ROOT/scripts/version.sh" "$@")"
ARCH="$(uname -m)"
case "$ARCH" in
    arm64|x86_64) ;;
    *) echo "Unsupported macOS architecture: $ARCH" >&2; exit 1 ;;
esac
bash "$ROOT/scripts/bundle-macos.sh"
APP="$ROOT/dist/QR Pocket.app"
lipo -verify_arch "$ARCH" "$APP/Contents/MacOS/QR Pocket"
lipo -verify_arch "$ARCH" "$APP/Contents/MacOS/qrcli"
ARCHIVE="QR-Pocket-$VERSION-macos-$ARCH.zip"
cd "$ROOT/dist"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ARCHIVE"
shasum -a 256 "$ARCHIVE" > "$ARCHIVE.sha256"
shasum -a 256 -c "$ARCHIVE.sha256"
echo "Release archive: $ROOT/dist/$ARCHIVE"
