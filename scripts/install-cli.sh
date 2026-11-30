#!/bin/bash
set -euo pipefail

if [[ $# -gt 2 || "${1:-}" == "--help" ]]; then
    echo 'Usage: bash scripts/install-cli.sh ["/Applications/QR Pocket.app"] [/usr/local/bin]'
    exit 0
fi

APP="${1:-/Applications/QR Pocket.app}"
BIN="${2:-/usr/local/bin}"
if [[ ! -x "$APP/Contents/MacOS/qrcli" ]]; then
    echo "qrcli not found in: $APP. Install the latest bundled app first." >&2
    exit 1
fi
APP="$(cd "$APP" && pwd -P)"
SOURCE="$APP/Contents/MacOS/qrcli"
mkdir -p "$BIN"
BIN="$(cd "$BIN" && pwd -P)"
DEST="$BIN/qrcli"
if [[ -L "$DEST" && "$(readlink "$DEST")" == "$SOURCE" ]]; then
    echo "Already installed: $DEST"
elif [[ -e "$DEST" || -L "$DEST" ]]; then
    echo "Refusing to replace an existing command: $DEST" >&2
    exit 1
else
    ln -s "$SOURCE" "$DEST"
    echo "Installed: $DEST -> $SOURCE"
fi
case ":$PATH:" in
    *":$BIN:"*) ;;
    *) printf 'Add this directory to your shell PATH: %s\n' "$BIN" ;;
esac
