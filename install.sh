#!/usr/bin/env bash
# Canon MF3200 Series macOS driver installer
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail

cd "$(dirname "$0")"

if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "This installer is for macOS only." >&2
    exit 1
fi

if ! command -v xcrun >/dev/null 2>&1 || ! xcrun --show-sdk-path >/dev/null 2>&1; then
    echo "Xcode Command Line Tools are required: xcode-select --install" >&2
    exit 1
fi

if ! command -v brew >/dev/null 2>&1; then
    echo "Homebrew is required for the static build libraries: https://brew.sh" >&2
    exit 1
fi

missing=()
for formula in libtiff zstd xz jpeg-turbo webp; do
    brew list --versions "$formula" >/dev/null 2>&1 || missing+=("$formula")
done
if ((${#missing[@]})); then
    echo "Missing Homebrew libraries: ${missing[*]}" >&2
    echo "Install them with: brew install ${missing[*]}" >&2
    exit 1
fi

if ! command -v ppdc >/dev/null 2>&1; then
    echo "ppdc not found. It is part of the macOS CUPS tools." >&2
    exit 1
fi

echo "=== Building ==="
make build

echo
echo "=== Installing (administrator password required) ==="
make install

echo
echo "=== Status ==="
make status || true

cat <<'EOF'

Done.

Print a test page:
    make print-test
or:
    echo "hello" | lp -d Canon_MF3200 -o PageSize=A4 -o media=A4

Make sure the printer panel paper size is A4.
If consecutive jobs wedge, install the optional persistent USB backend:
    make install-iokit
EOF
