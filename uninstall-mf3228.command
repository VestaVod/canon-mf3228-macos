#!/bin/bash
# Удаление драйвера и очереди Canon MF3228.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    exec sudo /bin/bash "$0" "$@"
fi

QUEUE=Canon_MF3200
INSTALL_DIR=/Library/Printers/CARPS

lpadmin -x "$QUEUE" 2>/dev/null || true
rm -f "$INSTALL_DIR/rastertocarps" "$INSTALL_DIR/mf3200.ppd"
rmdir "$INSTALL_DIR" 2>/dev/null || true
echo "Драйвер и очередь $QUEUE удалены."
