#!/usr/bin/env bash
# Remove the Canon MF3200 Series driver, queue and optional USB daemon.
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail

cd "$(dirname "$0")"

cat <<'EOF'
This removes:
  - CUPS queue Canon_MF3200
  - /Library/Printers/CARPS/rastertocarps
  - /Library/Printers/CARPS/mf3200.ppd
  - optional mf3200usb backend and LaunchDaemon

EOF

read -r -p "Continue? [y/N] " answer
case "$answer" in
    y|Y|yes|YES) ;;
    *) echo "Cancelled."; exit 0 ;;
esac

make uninstall
echo "Removed."
