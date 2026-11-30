#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT
APP="$TEMP/QR Pocket.app"
BIN="$TEMP/bin"
mkdir -p "$APP/Contents/MacOS"
printf '#!/bin/bash\nprintf "%%s\\n" "$@"\n' > "$APP/Contents/MacOS/qrcli"
chmod +x "$APP/Contents/MacOS/qrcli"
bash "$ROOT/scripts/install-cli.sh" "$APP" "$BIN"
[[ -L "$BIN/qrcli" ]]
[[ "$(PATH="$BIN:$PATH" qrcli --help)" == "--help" ]]
# Reinstall is idempotent; it must not touch the application or data directories.
bash "$ROOT/scripts/install-cli.sh" "$APP" "$BIN"
printf 'existing command\n' > "$TEMP/qrcli"
if bash "$ROOT/scripts/install-cli.sh" "$APP" "$TEMP"; then
    echo "Installer overwrote an existing command" >&2
    exit 1
fi
[[ "$(cat "$TEMP/qrcli")" == "existing command" ]]
if bash "$ROOT/scripts/install-cli.sh" "$TEMP/missing.app" "$TEMP/missing-bin"; then
    echo "Installer accepted a missing app" >&2
    exit 1
fi
[[ ! -e "$TEMP/missing-bin" ]]
echo "CLI installation tests passed."
