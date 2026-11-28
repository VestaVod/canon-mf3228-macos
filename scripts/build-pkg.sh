#!/usr/bin/env bash
# Build an unsigned .pkg release artifact.
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail

cd "$(dirname "$0")/.."

VERSION="$(cat VERSION)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "=== Building driver ==="
make build

PAYLOAD="$WORK/payload"
SCRIPTS="$WORK/scripts"
mkdir -p "$PAYLOAD/Library/Printers/CARPS" "$SCRIPTS"

install -m 755 build/rastertocarps "$PAYLOAD/Library/Printers/CARPS/rastertocarps"
install -m 644 ppd/mf3200.ppd "$PAYLOAD/Library/Printers/CARPS/mf3200.ppd"

# Avoid AppleDouble (._*) entries in the payload.
export COPYFILE_DISABLE=1
xattr -cr "$PAYLOAD" "$SCRIPTS" 2>/dev/null || true
find "$PAYLOAD" "$SCRIPTS" -name '._*' -delete 2>/dev/null || true

cat >"$SCRIPTS/postinstall" <<'POSTINSTALL'
#!/bin/bash
set -e
INSTALL_DIR="/Library/Printers/CARPS"
PPD="$INSTALL_DIR/mf3200.ppd"

if [[ ! -f "$PPD" ]]; then
    exit 0
fi

# Discover the connected MF3200 Series printer; fall back to the generic URI.
URI="$(/usr/sbin/lpinfo -v 2>/dev/null | awk '/usb:\/\/Canon\/MF3200/{print $2; exit}')"
if [[ -z "$URI" ]]; then
    URI="usb://Canon/MF3200%20Series"
fi

/usr/sbin/lpadmin -p Canon_MF3200 -E -v "$URI" -P "$PPD" \
    -D "Canon MF3200 Series (CARPS)" -L "USB" 2>/dev/null || \
/usr/sbin/lpadmin -p Canon_MF3200 -E -v "$URI" -P "$PPD" 2>/dev/null || true

/usr/sbin/lpadmin -p Canon_MF3200 -o PageSize=A4 -o media=A4 2>/dev/null || true
exit 0
POSTINSTALL
chmod 755 "$SCRIPTS/postinstall"

ARCH="$(uname -m)"
mkdir -p dist
OUT="dist/Canon-MF3200-Driver-$VERSION-$ARCH.pkg"

pkgbuild \
    --root "$PAYLOAD" \
    --scripts "$SCRIPTS" \
    --identifier "io.github.canon-mf3200-macos.driver" \
    --version "$VERSION" \
    --install-location / \
    "$OUT"

echo
echo "Built: $OUT"
echo "The package is unsigned and not notarized."
echo "Install with: sudo installer -pkg \"$OUT\" -target /"
echo "If Gatekeeper blocks it, allow it in System Settings → Privacy & Security."
echo "Note: pkgbuild on macOS 27 may add harmless AppleDouble ._ entries"
echo "because of the protected com.apple.provenance xattr. Build on an older"
echo "macOS runner if you need a completely clean payload."
