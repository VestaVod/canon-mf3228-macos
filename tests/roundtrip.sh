#!/usr/bin/env bash
# CARPS encode/decode round-trip test for the MF3200 filter.
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"
PPD="$ROOT/ppd/mf3200.ppd"
FILTER="$ROOT/build/rastertocarps"
DECODER="$ROOT/build/carps-decode"
OUT="$ROOT/build/test"
CUPSFILTER="${CUPSFILTER:-/usr/sbin/cupsfilter}"

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

mkdir -p "$OUT"
make -s build

[[ -x "$FILTER" ]] || fail "missing $FILTER"
[[ -x "$DECODER" ]] || fail "missing $DECODER"
[[ -f "$PPD" ]] || fail "missing $PPD"
[[ -x "$CUPSFILTER" ]] || fail "missing cupsfilter at $CUPSFILTER"

# PPD sanity checks.
grep -q '^\*Compression: "G4"' "$PPD" || fail "PPD is not using G4"
grep -q '^\*NewDocInfo: "1"' "$PPD" || fail "PPD is not using the new 0x6b header"
grep -q '^\*ImageableArea A4/A4: "14.3 15.44 580.7 827.6"' "$PPD" \
    || fail "PPD A4 geometry is not 4720x6768"
grep -q '^\*cupsFilter: "application/vnd.cups-raster 100 /Library/Printers/CARPS/rastertocarps"' "$PPD" \
    || fail "PPD cupsFilter path is not the installed filter"

# PDF/text -> CUPS raster at 600 dpi, A4.
PPD="$PPD" "$CUPSFILTER" -p "$PPD" -m application/vnd.cups-raster \
    -o PageSize=A4 -o media=A4 tests/test-page.txt \
    >"$OUT/test.raster" 2>"$OUT/cupsfilter.log"

grep -q 'cupsWidth=4720, cupsHeight=6768' "$OUT/cupsfilter.log" \
    || fail "unexpected raster geometry (expected 4720x6768)"

# CUPS raster -> CARPS.
PPD="$PPD" "$FILTER" 1 test "Roundtrip test" 1 "" "$OUT/test.raster" \
    >"$OUT/test.carps" 2>"$OUT/filter.log"

# Decode the CARPS stream.
(
    cd "$OUT"
    "$DECODER" "$OUT/test.carps" >test.decode 2>&1
)

grep -q 'width=4720, height=6768, compression=16' "$OUT/test.decode" \
    || fail "decoded strip geometry/compression mismatch"
grep -q 'bytes of G4 data' "$OUT/test.decode" \
    || fail "no G4 payload in decoded stream"
if grep -qE 'DATA UNDERFLOW|UNKNOWN COMPRESSION' "$OUT/test.decode"; then
    cat "$OUT/test.decode" >&2
    fail "decoder reported underflow/unknown compression"
fi

# The MF3228 requires the fixed 0x0007 username record. For user "test"
# (length 4) the expected bytes are: 00 06 00 07 00 11 04.
hex="$(xxd -p "$OUT/test.carps" | tr -d '\n')"
case "$hex" in
    *00060007001104*) ;;
    *) fail "username record is not the MF3200 0x0007 form" ;;
esac

# New-style 0x6b block and document end.
case "$hex" in
    *cdca1000006b*) ;;
    *) fail "missing 0x6b new-style document header" ;;
esac
case "$hex" in
    *cdca100000130001*) ;;
    *) fail "missing document end block" ;;
esac

echo "OK: CARPS round-trip passed (4720x6768, G4, username 0x0007)"
