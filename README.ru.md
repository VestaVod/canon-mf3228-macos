# Canon MF3200 Series (MF3228) — нативный драйвер для macOS

> **Это форк** [`ilyashr/canon-mf3200-macos`](https://github.com/ilyashr/canon-mf3200-macos),
> автор и мейнтейнер форка — **[@VestaVod](https://github.com/VestaVod)**.
> Адаптирован и проверен на **Intel Mac с macOS 13.7.1**, с добавленной
> поддержкой **AirPrint** (печать с iPhone/iPad через `image/urf`),
> установкой в один клик и полными уведомлениями о сторонних лицензиях.
> Подробности: [`README-FORK.md`](README-FORK.md) (англ.),
> [`README-ЭТОТ-НОУТБУК.md`](README-ЭТОТ-НОУТБУК.md) (инструкция для этого ноутбука),
> [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) (лицензии).

## Проверенная система и совместимость

Форк проверен на такой конфигурации:

| | |
|---|---|
| Ноутбук | Apple MacBook 12" 2017 (`MacBook10,1`) |
| Процессор | Intel Core m3-7Y32 (**x86_64**) |
| Память | 8 ГБ |
| macOS | **13.7.1 Ventura (22H221)**, x86_64 |
| Принтер | Canon MF3228, USB `04a9:2684`, `CMD:CARPS` |

На этой машине проверено всё: печать по USB, AirPrint с iPhone (PDF и URF,
1-бит и 24-бит), задания по сети (IPP), сканирование со стекла через SANE.

**Запустится ли у вас:**

- **Intel Mac, macOS 11–13** — должно работать: фильтр — обычный x86_64-бинарник,
  слинкован только с системными библиотеками (`libSystem`, `libz`, `libcups`,
  `libcupsimage`). Тестировалось именно на macOS 13.7.1.
- **Apple Silicon (arm64)** — должно работать: upstream-оригинал проверен на
  macOS 27 arm64, пересоберите теми же командами (`make build && make install`).
- **Принтер** — любой из серии MF3200 с CARPS по USB (`MF3210/MF3220/MF3228/
  MF3240`); проверьте `lpinfo -v`. Для MF3228 включён обязательный фикс
  username `0x0007`.
- **AirPrint** — телефон и Mac в одной Wi-Fi сети, Mac не спит, принтер
  включён и подключён по USB.
- **Сканер** — только CLI через пропатченный SANE (не «Захват изображений»),
  при сборке нужны пакеты Homebrew из `README-FORK.md`.

**Нативный драйвер для Canon imageCLASS / i-SENSYS MF3200 Series под macOS 27
по USB: печать через CARPS/CUPS и сканирование со стекла через пропатченный
SANE. Проверен на Apple Silicon (macOS 27) — и в этом форке на Intel
(macOS 13.7.1, MacBook10,1).**

![Platform](https://img.shields.io/badge/platform-macOS%2027%20%7C%20arm64%20%7C%20macOS%2013.7%20Intel%20tested-blue)
![License](https://img.shields.io/badge/license-GPL--3.0-green)
![Scanning](https://img.shields.io/badge/scanning-SANE%20CLI-blue)
![AirPrint](https://img.shields.io/badge/AirPrint-iPhone%20%2F%20iPad%20✅-success)
[![Build](https://github.com/ilyashr/canon-mf3200-macos/actions/workflows/build.yml/badge.svg)](https://github.com/ilyashr/canon-mf3200-macos/actions/workflows/build.yml)

## 🖨️ AirPrint — печать с iPhone/iPad (это добавлено в форке)

Оригинальный драйвер печатает только с самого Mac. **В этом форке добавлен
AirPrint**: Mac работает как принт-сервер, и MF3228 появляется в стандартном
диалоге печати на **iPhone/iPad** (AirPrint) и у любого IPP-клиента в сети —
без лишних приложений и без Windows/Linux-сервера.

- Собственный фильтр `urftocarps`: Apple Raster / UNIRAST (1/8/24-бит) → CARPS,
  задания iOS печатаются нативно (`URF=W8,SRGB24,CP255,RS300`).
- Анонс Bonjour через LaunchAgent: `_airprint._tcp` +
  `_universal._sub._ipp._tcp`, запускается автоматически при входе в систему.
- Условия: телефон и Mac в одной Wi-Fi сети, Mac не спит, принтер подключён
  по USB.
- Проверено на реальном MF3228: задания с iPhone в форматах PDF и URF
  напечатались успешно.
- Настройка: один раз запустить `install-airprint.command` (подробности в
  [`README-FORK.md`](README-FORK.md) и
  [`README-ЭТОТ-НОУТБУК.md`](README-ЭТОТ-НОУТБУК.md)).

Canon не выпустила рабочий драйвер для MF3200 Series под macOS 27. Этот проект
позволяет печатать с современного Mac на **MF3228** (и, вероятно, на MF3220 /
MF3240) напрямую по USB, без Linux/Windows-принт-сервера.

**English version:** [README.md](README.md)

---

## Почему это вообще работает

Проверенная прошивка MF3200 Series использует **не UFR II**, а **CARPS**
(Canon Advanced Raster Printing System). Это видно по ответу принтера на USB
`GET_DEVICE_ID`:

```text
MFG:Canon;MDL:MF3200 Series;CMD:CARPS;CLS:PRINTER;DES:Canon MF3200 Series;
```

Если отправить UFR II или PCL, принтер молча принимает данные по USB и
остаётся в режиме ожидания.

Вторая особенность касается именно MF3228: в новом заголовке документа `0x6b`
запись **username** должна содержать фиксированное поле **`0x0007`**. В
универсальном upstream-фильтре туда пишется `длина_имени + 3`; при коротком
имени принтер снова принимает все байты и ничего не печатает. В этом
репозитории исправление уже есть.

Геометрия A4 — **4720 × 6768 точек при 600 dpi** (из Windows-описания
`MF3200AU.XPD`), сжатие — **CCITT G4**.

Подробности расследования: [docs/FINDINGS.md](docs/FINDINGS.md).

## Поддерживаемое оборудование

| Модель | Статус |
|---|---|
| imageCLASS / i-SENSYS **MF3228** | ✅ проверено на macOS 27.2.1 arm64 |
| MF3220 / MF3240 | ожидается поддержка (тот же протокол MF3200 Series) |
| MF8100 Series | ❌ другой цветной формат CARPS |
| Сканирование со стекла | ✅ проверено через SANE `pixma` ([инструкция](scan/README.md)) |
| Факс | ❌ не поддерживается |

Требования:

- macOS 27, проверено на 27.2.1 arm64; на более ранних версиях с поддержкой
  CUPS PPD драйвер, вероятно, тоже работает. Исходники архитектурно
  нейтральны и должны собираться на Intel, но физически проверен только arm64.
- Подключение по USB (используется штатный macOS `usb` backend).
- На панели принтера должен быть выбран размер бумаги **A4**.

## Установка

```sh
git clone https://github.com/ilyashr/canon-mf3200-macos.git
cd canon-mf3200-macos
./install.sh
```

Установщик:

1. проверяет Xcode Command Line Tools и библиотеки Homebrew;
2. собирает статически слинкованный CUPS-фильтр и PPD;
3. устанавливает `/Library/Printers/CARPS/rastertocarps` и `mf3200.ppd`;
4. создаёт очередь CUPS **`Canon_MF3200`** через штатный USB backend.

Понадобится пароль администратора: запись идёт в `/Library/Printers` и в
системную конфигурацию CUPS.

Зависимости для сборки (один раз):

```sh
brew install libtiff zstd xz jpeg-turbo webp
```

## Тестовая печать

```sh
make print-test
# или
echo "Canon MF3228 test $(date)" | lp -d Canon_MF3200 -o PageSize=A4 -o media=A4
```

На панели принтера должен быть **A4** — CARPS строго проверяет соответствие
размера бумаги.

## Сканирование

Сканер работает через imageCLASS-бэкенд `pixma` из SANE. Репозиторий собирает
собственную пропатченную SANE в `scan/.sane/` и оборачивает её в небольшой CLI;
в Image Capture устройство пока не появляется.

```sh
brew install autoconf automake libtool autoconf-archive \
             jpeg-turbo libtiff libpng libusb gettext
./scan/build-sane.sh    # один раз: клон, патч и сборка SANE master
./scan/mf3200scan       # цветной PDF 300 dpi на Рабочий стол
```

Перед сканированием положите лист на стекло и нажмите **Scan** на панели
принтера — сканер должен быть в режиме Scan. Другие варианты:

```sh
./scan/mf3200scan --gray --dpi 300
./scan/mf3200scan --format png --output ~/Desktop/page.png
./scan/mf3200scan --list
```

Подробности (патч таймаута SANE, режимы, диагностика) — в
[scan/README.md](scan/README.md).

### Графическое приложение

Для того же процесса есть небольшое нативное окно:

```sh
./gui/build.sh
open "dist/MF3228 Scan.app"
```

Выберите режим, разрешение и формат и нажмите **Сканировать**. Приложение
вызывает тот же `scan/mf3200scan` и запоминает папку проекта и папку
сохранения. Подробности — в [gui/README.md](gui/README.md).

## Как это работает

```mermaid
flowchart LR
    A["Приложение macOS / lp"] --> B["cgpdftoraster<br/>600 dpi, A4, 4720×6768"]
    B --> C["rastertocarps<br/>CARPS G4 + заголовок 0x6b"]
    C --> D["штатный macOS CUPS usb backend"]
    D --> E["Canon MF3228"]
```

- `rastertocarps` читает CUPS raster, формирует новый заголовок `0x6b`,
  параметры страницы (`ESC[600;1;0;256;;0;0'c`) и G4-полосы.
- Фильтр статически слинкован с libtiff/zstd/xz/jpeg-turbo/webp, чтобы
  работать в sandbox CUPS без Homebrew dylib.
- Штатный `usb` backend macOS отправляет поток в printer-class интерфейс
  (interface 1, bulk OUT `0x04`).

Для редких случаев, когда штатный backend «зависает» между заданиями, есть
опциональный постоянный IOKit-backend (`macos/mf3200usb.c` + LaunchDaemon):

```sh
make install-iokit
```

## Сборка и тесты

```sh
make build     # фильтр + опциональный backend + carps-decode + PPD
make test      # CUPS raster → CARPS → декодирование
make status    # установленные файлы, очередь, USB URI, зависимости фильтра
make probe     # USB-интерфейсы/эндпоинты и статус принтера
make package   # неподписанный .pkg под архитектуру сборки в dist/ (опционально)
```

Round-trip тест проверяет:

- геометрию полосы `4720×6768`, сжатие G4 (тип 16);
- отсутствие ошибок декодера (underflow / unknown compression);
- запись username в форме MF3200 `00 06 00 07 00 11 …`.

CI выполняет те же шаги на macOS GitHub runner
(`.github/workflows/build.yml`).

## Ограничения

- **Нет интеграции с Image Capture.** Сканирование — это CLI/PDF-процесс
  (`./scan/mf3200scan`); Image Capture, «Импорт со сканера» в Preview и
  ICA/TWAIN-приложения устройство пока не видят.
- **Факс** не поддерживается.
- Проверен только **MF3228**. MF3220/MF3240, вероятно, работают, но нужны
  отчёты с реального железа.
- На некоторых экземплярах штатный USB backend может зависать между
  заданиями; запасной вариант — `make install-iokit`.
- `make package` собирает пакет под архитектуру хоста и на macOS 27 может
  добавить в payload безвредные AppleDouble `._*` из-за защищённого xattr
  `com.apple.provenance`. Рекомендуемый способ установки — `install.sh`; для
  чистого `.pkg` собирайте его на более старой macOS/CI.

## Если не печатает

| Симптом | Что проверить |
|---|---|
| Задание завершается, но печати нет | На панели принтера должен быть **A4**; после неудачного задания выключить и включить принтер. |
| Нет очереди | `lpstat -p Canon_MF3200`; повторить `sudo make install`. |
| Принтер не найден | `lpinfo -v \| grep -i Canon`; переподключить USB. |
| Фильтр не запускается | `sudo tail -n 100 /var/log/cups/error_log`; `otool -L /Library/Printers/CARPS/rastertocarps` не должен показывать Homebrew dylib. |
| Второе задание подряд зависает | `make install-iokit` и повторить печать. |
| Скан не идёт, зависает или `EIO` | Сначала нажать **Scan** на панели принтера; после неудачи выключить и включить принтер. См. [scan/README.md](scan/README.md). |
| Предупреждение macOS о карантине | Установщик снимает `com.apple.quarantine` с `/Library/Printers/CARPS`. |

Для issue приложите версию macOS, модель принтера, вывод `lpstat -p`,
`lpinfo -v`, `make status` и строки из CUPS error log.

## Удаление

```sh
./uninstall.sh
# или
make uninstall
```

## Структура проекта

```text
rastertocarps.c        CUPS-фильтр (CARPS G4)
carps.h                структуры протокола CARPS
carps.drv              исходник PPD (только MF3200)
macos/mf3200usb.c      опциональный постоянный IOKit USB backend
macos/*.plist          LaunchDaemon для него
tools/carps-decode.c   утилита разбора CARPS
tests/roundtrip.sh     round-trip тест
docs/PROTOCOL.md       описание протокола CARPS
docs/MF3200.md         особенности формата MF3200
docs/HARDWARE.md       USB-дескрипторы и поведение принтера
docs/FINDINGS.md       история реверс-инжиниринга
scripts/build-pkg.sh   сборка .pkg
scan/build-sane.sh     сборка пропатченной SANE (только pixma)
scan/mf3200scan        CLI сканирования (PDF/PNG/TIFF/JPEG)
scan/README.md         инструкция по сканированию и патчу SANE
scan/patches/          патчи SANE (thread-local таймаут, clear-halt)
gui/build.sh           сборка «MF3228 Scan.app» (AppKit, без Xcode)
gui/main.swift         исходник GUI
```

`build/` и `ppd/*.ppd` генерируются и не коммитятся.

## Лицензия и благодарности

Проект распространяется под **GPL-3.0** и основан на:

- [ondrej-zary/carps-cups](https://github.com/ondrej-zary/carps-cups) —
  протокол CARPS, фильтр и PPD (© 2014 Ondrej Zary, GPL-3.0);
- [BrunoO/canon-mf3110-macos](https://github.com/BrunoO/canon-mf3110-macos) —
  macOS-фиксы фильтра и шаблон IOKit USB backend (GPL-3.0);
- [redjoe/carps-cups](https://github.com/redjoe/carps-cups) — анализ
  MF3200 G4/CARPS и проверенный MF3200-фильтр (GPL-3.0).
- SANE `pixma` — протокол сканирования imageCLASS (© Rolf Bensch и участники,
  GPL-2.0-or-later с исключением для линковки SANE).

Подробности в [NOTICE.md](NOTICE.md). Canon, imageCLASS, i-SENSYS, MF3200 и
MF3228 — товарные знаки Canon Inc. Проект не связан с Canon и не
поддерживается ею.
