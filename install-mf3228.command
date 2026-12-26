#!/bin/bash
# Установка драйвера Canon MF3228 (CARPS/CUPS) на macOS.
# Запуск: двойной клик в Finder или  sudo bash "install-mf3228.command"
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    exec sudo /bin/bash "$0" "$@"
fi

HERE="$(cd "$(dirname "$0")" && pwd)"
FILTER_SRC="$HERE/build/rastertocarps"
PPD_SRC="$HERE/ppd/mf3200.ppd"
INSTALL_DIR=/Library/Printers/CARPS

if [ ! -f "$FILTER_SRC" ] || [ ! -f "$PPD_SRC" ]; then
    echo "Нет собранных файлов: $FILTER_SRC / $PPD_SRC" >&2
    exit 1
fi

echo "==> Устанавливаю фильтр и PPD в $INSTALL_DIR"
mkdir -p "$INSTALL_DIR"
install -m 755 "$FILTER_SRC" "$INSTALL_DIR/rastertocarps"
install -m 755 "$HERE/urftocarps" "$INSTALL_DIR/urftocarps"
install -m 755 "$HERE/urf_resample" "$INSTALL_DIR/urf_resample"
install -m 644 "$PPD_SRC" "$INSTALL_DIR/mf3200.ppd"
xattr -dr com.apple.quarantine "$INSTALL_DIR" 2>/dev/null || true
chown root:wheel "$INSTALL_DIR" "$INSTALL_DIR/rastertocarps" "$INSTALL_DIR/urftocarps" "$INSTALL_DIR/urf_resample" "$INSTALL_DIR/mf3200.ppd"

echo "==> Настраиваю очередь печати от имени пользователя ${SUDO_USER:-$USER}"
if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
    su - "$SUDO_USER" -c "bash \"$HERE/setup-queue.sh\""
else
    bash "$HERE/setup-queue.sh"
fi

cat <<'EOF'

Готово.

Проверка печати (на панели принтера должен быть выбран размер A4!):
    echo "Canon MF3228 test" | lp -d Canon_MF3200 -o PageSize=A4 -o media=A4

Если задание уходит, но страница не печатается — выключите и включите
принтер, затем повторите печать.
EOF
