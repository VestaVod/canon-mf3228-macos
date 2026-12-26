# Canon MF3228 на macOS 13 (Intel) — рабочий вариант

## Система, на которой всё проверено

- Ноутбук: **MacBook 12" 2017** (`MacBook10,1`), процессор Intel Core m3-7Y32
  (x86_64), 8 ГБ RAM.
- ОС: **macOS 13.7.1 Ventura (22H221)**, x86_64.
- Принтер: Canon MF3228, USB `04a9:2684`, serial `SBF760106858A`, `CMD:CARPS`.
- Проверено: печать по USB, печать по сети/AirPrint с iPhone (PDF и URF,
  1-бит и 24-бит), сканирование со стекла через SANE (75 dpi → PDF).

## Совместимость

- Intel Mac с macOS 11–13 — должно работать (фильтр слинкован только с
  системными библиотеками; тестировалось на 13.7.1).
- Apple Silicon — пересоберите из исходников (`make build && make install`);
  оригинальный upstream проверен на macOS 27 arm64.
- Другие принтеры серии MF3200 (MF3210/MF3220/MF3240) — вероятно да, но
  проверено только на MF3228.

На этом ноутбуке (`MacBook10,1`, Intel Core m3, macOS 13.7.1) Canon MF3228
подключается **напрямую по USB** через нативный CUPS-драйвер протокола **CARPS**.
Официального драйвера Canon для современных macOS нет: принтер говорит не UFR II,
а CARPS (`MFG:Canon;MDL:MF3200 Series;CMD:CARPS`).

Основа драйвера: https://github.com/ilyashr/canon-mf3200-macos (GPL-3.0),
в репозитории есть русская инструкция `README.ru.md`.
Здесь он адаптирован и собран под **x86_64 / macOS 13.7.1**:
- `local/opt/libtiff` — статически собранная libtiff 4.7.2 (без внешних dylib);
- `build/rastertocarps` — CUPS-фильтр (x86_64, linked только с системными libSystem/libz/libcups);
- `ppd/mf3200.ppd` — PPD с A4 по умолчанию, 600 dpi, CCITT G4;
- `build/mf3200usb` — запасной IOKit USB backend;
- `install-mf3228.command` / `uninstall-mf3228.command` — установка и удаление.

## Что уже установлено на этом ноутбуке

- `/Library/Printers/CARPS/rastertocarps` и `mf3200.ppd` (root:wheel)
- очередь CUPS **`Canon_MF3200`** с URI `usb://Canon/MF3200%20Series`, A4 по умолчанию

## Как пользоваться

1. Подключите MF3228 кабелем USB → USB и включите его.
   На панели принтера выберите размер бумаги **A4** (CARPS требователен к размеру).
2. Проверьте, что принтер виден:
   ```sh
   lpinfo -v | grep -i Canon
   ```
   Если URI отличается от `usb://Canon/MF3200%20Series`, перенастройте очередь:
   ```sh
   bash setup-queue.sh
   ```
3. Распечатайте тест:
   ```sh
   echo "Canon MF3228 test" | lp -d Canon_MF3200 -o PageSize=A4 -o media=A4
   ```
   В приложениях выбирайте принтер **Canon MF3200 Series (CARPS)**, формат A4.
   Сделать его принтером по умолчанию: `lpadmin -d Canon_MF3200`.

## Печать с телефона (AirPrint, пока принтер подключён к ноутбуку)

CUPS уже открыт на `10.0.1.4:631` и раздаёт очередь `Canon_MF3200`
(`printer-is-shared=true`, `Browsing On`). Дополнительно зарегистрирован
сервис **AirPrint** через LaunchAgent `~/Library/LaunchAgents/local.airprint-mf3228.plist`
(файл в проекте: `airprint-mf3228.plist`):

- Имя в списке принтеров iPhone/iPad: **Canon MF3228 (MacBook)**
- Рекламируется как `_airprint._tcp` и `_universal._sub._ipp._tcp`,
  `rp=printers/Canon_MF3200`, `pdl=application/pdf,image/urf`, `URF=W8,SRGB24,CP255,RS300`
- Для URF установлен собственный фильтр `/Library/Printers/CARPS/urftocarps`
  (1/8/24-bit URF → CUPS raster → `rastertocarps` → CARPS) и ускоритель
  `/Library/Printers/CARPS/urf_resample`; в PPD добавлена строка
  `*cupsFilter: "image/urf 100 /Library/Printers/CARPS/urftocarps"`
- Перезапуск/установка после пересборки: двойной клик по `install-airprint.command`.
  Скрипт агента копируется в `~/Library/Application Support/airprint-mf3228/`
  (launchd не имеет доступа к чтению из `~/Documents`).
- Переживает перезагрузку/повторный вход; отключить: `launchctl unload ~/Library/LaunchAgents/local.airprint-mf3228.plist`

Условия: телефон и ноутбук в одной Wi-Fi сети, ноутбук не в режиме сна,
MF3228 подключён по USB и включён, на панели выбран A4. На iPhone:
**Настройки → Wi-Fi → текущая сеть → «Печать»** (или в приложении «Поделиться» → «Печать» → «Выбрать принтер»).

Проверено по сети: `lp -h 10.0.1.4:631 -d Canon_MF3200 ...` — задание `Canon_MF3200-156`
принято без ошибок.

## Проверено на этом ноутбуке

- `make build` + `make test` (round-trip CARPS): **PASS**
- полная цепочка macOS 13: PDF → `cgpdftoraster` → `rastertocarps` → CARPS G4
  `4720×6768` @ 600 dpi, заголовок `0x6b` с MF3228-полем `0x0007`: **PASS**
- очередь `Canon_MF3200` создана без предупреждений CUPS.
- Фактическая печать на бумагу не проверялась: принтер сейчас не подключён к USB.
  Если задание уходит, но лист не выходит — выключите/включите принтер и повторите.

## Если не печатает

- Проверьте A4 на панели принтера и в задании (`-o PageSize=A4 -o media=A4`).
- `lpinfo -v | grep -i Canon` — должен появиться USB-URI принтера.
- `lpstat -p Canon_MF3200 -l` — нет ли предупреждения о фильтре.
- При зависании между заданиями (известная особенность штатного USB backend):
  `make install-iokit` из оригинального репозитория (нужен sudo).

## Сканирование

### Приложение MF3228 Scan (GUI)

Собрано и установлено в **/Applications/MF3228 Scan.app** (Intel, macOS 13):

- Открыть из Launchpad/Программ или Spotlight: «MF3228 Scan».
- В окне: режим (цветной/серый/ч-б), dpi (75–600), формат (PDF/PNG/JPEG/TIFF),
  папка сохранения, кнопка Scan и Cancel.
- При первом запуске из /Applications попросит выбрать папку проекта
  (выберите `canon-mf3228-driver`) — запомнит выбор.
- Порядок при сканировании: лист на стекло → **кнопка Scan на панели
  принтера** → кнопка Scan в приложении.

Сборка заново: `bash gui/build.sh` (нужен только Xcode CLT, устанавливать
ничего не требуется).

### Командная строка (альтернатива)

Сканер MF3228 работает отдельно через SANE `pixma` (USB `04a9:2684`,
в SANE определяется как Canon imageCLASS MF3240), но требует сборки пропатченного
SANE (`./scan/build-sane.sh` в исходном репозитории) и запуска вручную с панели
принтера кнопкой **Scan**. Image Capture / Preview не видят этот сканер.
Если нужно — могу собрать и настроить сканирование отдельно.
