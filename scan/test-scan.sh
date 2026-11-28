#!/usr/bin/env bash
# Smoke test for the patched SANE build (no scanning hardware required).
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail

SCAN_DIR="$(cd "$(dirname "$0")" && pwd)"
PREFIX="$SCAN_DIR/.sane"
SCANIMAGE="$PREFIX/bin/scanimage"

if [[ ! -x "$SCANIMAGE" ]]; then
    cat >&2 <<EOF
FAIL: patched SANE is not built ($SCANIMAGE missing).

Run once:
  $SCAN_DIR/build-sane.sh
EOF
    exit 1
fi

export SANE_CONFIG_DIR="$PREFIX/etc/sane.d"
export DYLD_LIBRARY_PATH="$PREFIX/lib${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"

echo "== scanimage =="
"$SCANIMAGE" --version 2>/dev/null | head -n 1

echo "== patches =="
for src in "$SCAN_DIR/.build/backends" "$HOME/Library/Caches/canon-mf3200-sane/backends"; do
    if [[ -f "$src/sanei/sanei_usb.c" ]]; then
        if grep -q '__thread int libusb_timeout' "$src/sanei/sanei_usb.c"; then
            echo "OK: thread-local libusb_timeout applied ($src)"
        else
            echo "FAIL: $src is missing the timeout patch" >&2
            exit 1
        fi
        if grep -q 'sanei_usb_clear_halt (dev)' "$src/backend/pixma/pixma_io_sanei.c"; then
            echo "OK: clear-halt patch applied"
        else
            echo "FAIL: $src is missing the clear-halt patch" >&2
            exit 1
        fi
        break
    fi
done

echo "== detected scanners =="
devices="$("$SCANIMAGE" -L 2>/dev/null || true)"
if grep -q '^device `pixma:' <<<"$devices"; then
    grep '^device `pixma:' <<<"$devices"
    echo "OK: scanner detected"
else
    echo "NOTE: no pixma scanner detected."
    echo "      Connect the printer by USB and press Scan on its panel, then retry."
fi

echo "OK: patched SANE is usable."
