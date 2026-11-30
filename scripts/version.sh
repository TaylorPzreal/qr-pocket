#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
PACKAGE_ID="$(cargo pkgid --offline --locked)"
VERSION="${PACKAGE_ID##*#}"
VERSION="${VERSION##*@}"
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Release packaging requires an X.Y.Z version in Cargo.toml: $VERSION" >&2
    exit 1
fi
if [[ $# -gt 1 || ( $# -eq 1 && "$1" != "v$VERSION" ) ]]; then
    echo "Expected release tag v$VERSION, got: $*" >&2
    exit 1
fi
printf '%s\n' "$VERSION"
