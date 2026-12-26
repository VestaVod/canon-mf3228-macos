#!/bin/bash
# Создание/обновление очереди печати Canon_MF3200 (обычный пользователь, без sudo).
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
PPD="/Library/Printers/CARPS/mf3200.ppd"
QUEUE="Canon_MF3200"
FALLBACK_URI="usb://Canon/MF3200%20Series"

if [ ! -f "$PPD" ]; then
    echo "Нет $PPD — сначала выполните install-mf3228.command" >&2
    exit 1
fi

URI="$(lpinfo -v 2>/dev/null | awk '/usb:\/\/Canon\/MF3200/{print $2; exit}' || true)"
if [ -z "${URI:-}" ]; then
    URI="$FALLBACK_URI"
    echo "==> Принтер по USB сейчас не виден, используется URI: $URI"
fi

echo "==> Создаю очередь $QUEUE -> $URI"
lpadmin -p "$QUEUE" -E -v "$URI" -P "$PPD" -D "Canon MF3200 Series (CARPS)" -L "USB" 2>/dev/null || \
lpadmin -p "$QUEUE" -E -v "$URI" -P "$PPD"
lpadmin -p "$QUEUE" -o PageSize=A4 -o media=A4
cupsenable "$QUEUE" >/dev/null 2>&1 || true
cupsaccept "$QUEUE" >/dev/null 2>&1 || true

lpstat -p "$QUEUE" -v "$QUEUE"
