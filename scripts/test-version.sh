#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(bash "$ROOT/scripts/version.sh")"
[[ "$(bash "$ROOT/scripts/version.sh" "v$VERSION")" == "$VERSION" ]]
for TAG in "v$VERSION-mismatch" "$VERSION"; do
    if bash "$ROOT/scripts/version.sh" "$TAG"; then
        echo "Version check accepted an invalid release tag: $TAG" >&2
        exit 1
    fi
done
if bash "$ROOT/scripts/version.sh" "v$VERSION" extra; then
    echo "Version check accepted extra arguments" >&2
    exit 1
fi
echo "Release version checks passed."
