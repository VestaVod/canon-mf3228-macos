#!/usr/bin/env bash
# Регистрирует Canon MF3228 в Bonjour как AirPrint-принтер.
# Запускается через ~/Library/LaunchAgents/local.airprint-mf3228.plist
set -euo pipefail

NAME="Canon MF3228 (MacBook)"
HOST="$(scutil --get LocalHostName).local."
PORT="631"
UUID="$(python3 -c 'import uuid; print(uuid.uuid5(uuid.NAMESPACE_DNS, "MacBook-Apple/Canon_MF3200"))')"

TXT=(
    "txtvers=1"
    "qtotal=1"
    "rp=printers/Canon_MF3200"
    "ty=Canon MF3228"
    "product=(MF3200 Series)"
    "pdl=application/pdf,image/urf"
    "URF=W8,SRGB24,CP255,RS300"
    "Color=F"
    "Duplex=F"
    "priority=50"
    "usb_MFG=Canon"
    "usb_MDL=MF3200 Series"
    "air=none"
    "transparent=T"
    "binary=T"
    "UUID=$UUID"
)

/usr/bin/dns-sd -R "$NAME" _airprint._tcp local. "$PORT" "$HOST" "${TXT[@]}" &
P1=$!
/usr/bin/dns-sd -R "$NAME" _ipp._tcp,_universal local. "$PORT" "$HOST" "${TXT[@]}" &
P2=$!

trap 'kill "$P1" "$P2" 2>/dev/null || true' TERM INT
wait "$P1" "$P2"
