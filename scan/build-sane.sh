#!/usr/bin/env bash
# Build a local, patched SANE (pixma backend only) for MF3200 scanning.
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail

SCAN_DIR="$(cd "$(dirname "$0")" && pwd)"
# SANE master is required: it contains the MF3200-specific 30 s image-read
# timeout (PIXMA_BULKIN_IMAGE_TIMEOUT), which is not in the 1.4.0 release.
SANE_VERSION="${SANE_VERSION:-master}"

# SANE's build system embeds absolute paths into -D flags without quoting, so
# neither the build tree nor the install prefix may contain spaces. If the
# repository lives in such a path, build in ~/Library/Caches and expose the
# installation as scan/.sane.
BUILD_ROOT="$SCAN_DIR/.build"
PREFIX="$SCAN_DIR/.sane"
if [[ "$SCAN_DIR" == *[[:space:]]* ]]; then
    BUILD_ROOT="$HOME/Library/Caches/canon-mf3200-sane"
    PREFIX="$BUILD_ROOT/prefix"
    if [[ "$BUILD_ROOT" == *[[:space:]]* ]]; then
        echo "Error: SANE cannot be built from a path containing spaces." >&2
        echo "Move the repository to a path without spaces, for example /Users/you/canon-mf3200-macos." >&2
        exit 1
    fi
    echo "=== Repository path contains spaces; building SANE in $BUILD_ROOT ==="
    rm -rf "$SCAN_DIR/.sane"
    mkdir -p "$BUILD_ROOT"
    ln -sfn "$PREFIX" "$SCAN_DIR/.sane"
fi
SRC="${SANE_SRC:-$BUILD_ROOT/backends}"

if ! command -v brew >/dev/null 2>&1; then
    echo "Homebrew is required: https://brew.sh" >&2
    exit 1
fi
BREW="$(brew --prefix)"
libtool_prefix="$(brew --prefix libtool 2>/dev/null || true)"
gettext_prefix="$(brew --prefix gettext 2>/dev/null || true)"

# libtool and gettext are keg-only, so their bin directories are not on PATH.
export PATH="$BREW/bin:$BREW/sbin${libtool_prefix:+:$libtool_prefix/bin}${gettext_prefix:+:$gettext_prefix/bin}:$PATH"

missing=()
for cmd in git patch autoconf automake glibtoolize autoreconf pkg-config; do
    command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
for formula in autoconf automake libtool autoconf-archive jpeg-turbo libtiff libpng libusb gettext; do
    brew list --versions "$formula" >/dev/null 2>&1 || missing+=("$formula")
done
if ((${#missing[@]})); then
    echo "Missing build dependencies: ${missing[*]}" >&2
    echo "Install them with:" >&2
    echo "  brew install autoconf automake libtool autoconf-archive jpeg-turbo libtiff libpng libusb gettext" >&2
    exit 1
fi
export PKG_CONFIG_PATH="$BREW/lib/pkgconfig:$BREW/opt/jpeg-turbo/lib/pkgconfig:$BREW/opt/libtiff/lib/pkgconfig:$BREW/opt/libpng/lib/pkgconfig:$BREW/opt/libusb/lib/pkgconfig"
export CPPFLAGS="-I$BREW/opt/jpeg-turbo/include -I$BREW/opt/libtiff/include -I$BREW/opt/libpng/include -I$BREW/opt/libusb/include/libusb-1.0"
export LDFLAGS="-L$BREW/opt/jpeg-turbo/lib -L$BREW/opt/libtiff/lib -L$BREW/opt/libpng/lib -L$BREW/opt/libusb/lib"

if [[ ! -f "$SRC/configure.ac" ]]; then
    echo "=== Cloning SANE $SANE_VERSION ==="
    rm -rf "$SRC"
    mkdir -p "$(dirname "$SRC")"
    if ! git clone --depth 1 --branch "$SANE_VERSION" \
        https://gitlab.com/sane-project/backends.git "$SRC"; then
        echo "Ref $SANE_VERSION not found, using the default branch" >&2
        git clone --depth 1 https://gitlab.com/sane-project/backends.git "$SRC"
    fi
fi

cd "$SRC"
if ! grep -q 'PIXMA_BULKIN_IMAGE_TIMEOUT' backend/pixma/pixma_io.h; then
    echo "Error: this SANE tree lacks the MF3200 image timeout." >&2
    echo "Use SANE master (tested: a749ae7) or a release that contains it." >&2
    exit 1
fi
# .tarball-version must be numeric even when building master.
printf '%s\n' "${SANE_TARBALL_VERSION:-1.4.0}" > .tarball-version

if grep -q '__thread int libusb_timeout' sanei/sanei_usb.c; then
    echo "=== SANE timeout patch already applied ==="
else
    echo "=== Applying MF3200 SANE timeout patch ==="
    patch -p1 < "$SCAN_DIR/patches/sane-thread-local-timeout.patch"
fi

if grep -q 'sanei_usb_clear_halt (dev)' backend/pixma/pixma_io_sanei.c; then
    echo "=== SANE clear-halt patch already applied ==="
else
    echo "=== Applying MF3200 SANE clear-halt patch ==="
    patch -p1 < "$SCAN_DIR/patches/pixma-clear-halt.patch"
fi

if [[ ! -x ./configure ]]; then
    echo "=== Generating configure ==="
    ./autogen.sh
fi

echo "=== Configuring SANE (pixma only) ==="
BACKENDS="pixma" ./configure \
    --prefix="$PREFIX" \
    --without-gphoto2 \
    --without-v4l

echo "=== Building SANE ==="
make -j"$(sysctl -n hw.ncpu)"

echo "=== Installing SANE to $PREFIX ==="
make install

cat <<EOF

Patched SANE installed:
  $PREFIX/bin/scanimage
  $PREFIX/lib/sane/libsane-pixma.1.so

Use it with:
  $SCAN_DIR/mf3200scan

The scanner must be put into Scan mode from the printer panel first.
EOF
