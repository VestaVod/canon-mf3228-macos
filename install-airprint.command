#!/bin/bash
# Добавляет поддержку AirPrint / URF для Canon MF3228 на этом Mac.
# Запуск: двойной клик в Finder (потребуется пароль администратора)
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    exec sudo /bin/bash "$0" "$@"
fi

HERE="$(cd "$(dirname "$0")" && pwd)"
DIR=/Library/Printers/CARPS
PPD="$DIR/mf3200.ppd"
USER_NAME="${SUDO_USER:-root}"
USER_HOME="$(eval echo "~$USER_NAME")"
AGENT="$USER_HOME/Library/LaunchAgents/local.airprint-mf3228.plist"

echo "==> Устанавливаю фильтр URF -> CARPS"
mkdir -p "$DIR"
install -m 755 "$HERE/urftocarps" "$DIR/urftocarps"
install -m 755 "$HERE/urf_resample" "$DIR/urf_resample"
chown root:wheel "$DIR/urftocarps" "$DIR/urf_resample"

echo "==> Обновляю PPD (включая image/urf)"
cp "$HERE/ppd/mf3200.ppd" "$PPD"
chown root:wheel "$PPD"
chmod 644 "$PPD"

echo "==> Перезапускаю AirPrint-агент"
launchctl bootout "gui/$(id -u "$USER_NAME")/local.airprint-mf3228" 2>/dev/null || true
cp "$HERE/airprint-mf3228.plist" "$AGENT"
chown "$USER_NAME" "$AGENT"

echo "==> Обновляю очередь и агент от имени $USER_NAME"
su - "$USER_NAME" -c "bash \"$HERE/setup-queue.sh\""
su - "$USER_NAME" -c "launchctl load \"$AGENT\""

echo
echo "Готово. На телефоне ищите принтер «Canon MF3228 (MacBook)»."
