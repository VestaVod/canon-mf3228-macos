#!/usr/bin/env bash
# Build "MF3228 Scan.app" without an Xcode project.
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail

GUI_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$GUI_DIR/.." && pwd)"
VERSION="$(cat "$ROOT/VERSION" 2>/dev/null || echo 0.0.0)"
OUT="${1:-$ROOT/dist}"
APP="$OUT/MF3228 Scan.app"

if ! command -v swiftc >/dev/null 2>&1; then
    echo "swiftc not found. Install the Command Line Tools:" >&2
    echo "  xcode-select --install" >&2
    exit 1
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$GUI_DIR/Info.plist" "$APP/Contents/Info.plist"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP/Contents/Info.plist"

ARCH="$(uname -m)"
swiftc -O -swift-version 5 -target "$ARCH-apple-macos13.0" -framework AppKit \
    "$GUI_DIR/main.swift" \
    -o "$APP/Contents/MacOS/MF3228Scan"

codesign --force --sign - "$APP" >/dev/null 2>&1 || true

echo "Built: $APP"
echo "Run:   open \"$APP\""
