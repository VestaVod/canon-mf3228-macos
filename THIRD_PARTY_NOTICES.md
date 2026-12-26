# Сторонние компоненты, лицензии и атрибуция

Этот форк (автор и мейнтейнер — **[@VestaVod](https://github.com/VestaVod)**)
основан на работе нескольких проектов. Ниже перечислено всё, что было
взято, адаптировано или использовано как референс, с лицензиями и ссылками.
Тексты лицензий лежат в каталоге `licenses/`.

## 1. Основной upstream: `ilyashr/canon-mf3200-macos`
- Ссылка: https://github.com/ilyashr/canon-mf3200-macos (commit `1d30ee12`, v1.2.0)
- Лицензия: **GPL-3.0-only** (`licenses/GPL-3.0.txt`)
- Что взято: `rastertocarps.c`, `carps.h`, `carps.drv`, `macos/mf3200usb.c`,
  `tools/carps-decode.c`, `tests/roundtrip.sh`, `scan/build-sane.sh`,
  `scan/mf3200scan`, `scan/patches/*`, `gui/*`, `docs/*`, README/NOTICE/Makefile.
- Наши изменения: сборка под Intel x86_64 / macOS 13.7.1, локальная статическая
  libtiff, поддержка `image/urf` (AirPrint), скрипты установки и AirPrint-агент,
  README для этого ноутбука.
- Авторство upstream сохранено в заголовках исходников и в `NOTICE.md`.

## 2. Проекты, от которых происходит upstream-драйвер CARPS
(через `ilyashr/canon-mf3200-macos`, см. `NOTICE.md` upstream):

| Проект | Ссылка | Лицензия | Что использовано |
|---|---|---|---|
| `ondrej-zary/carps-cups` | https://github.com/ondrej-zary/carps-cups | **GPL-3.0** | Протокол CARPS, `rastertocarps`, PPD (`carps.drv`) |
| `BrunoO/canon-mf3110-macos` | https://github.com/BrunoO/canon-mf3110-macos | **GPL-3.0** | Паттерн статического CUPS-фильтра для macOS и IOKit USB backend |
| `redjoe/carps-cups` | https://github.com/redjoe/carps-cups (ветка `mf3200`) | **GPL-3.0** | MF3200-формат `0x6b` (фиксированное поле `0x0007`), геометрия A4 4720×6768, G4 |

## 3. SANE (сканер)
- Проект: https://gitlab.com/sane-project/backends (SANE master, commit `1f7a438`)
- Лицензия: **GPL-2.0-or-later с исключением для линковки SANE** (`licenses/SANE-GPL-2.0.txt`)
- Автор `pixma`: Rolf Bensch, Nicolas Martin, Dennis Lou и др.
- Что взято: бэкенд `pixma` (imageCLASS), собирается отдельно скриптом
  `scan/build-sane.sh` в приватный префикс. Патчи `scan/patches/` пришли из
  `ilyashr/canon-mf3200-macos` (GPL-3.0) и модифицируют `sanei/sanei_usb.c`
  и `backend/pixma/pixma_io_sanei.c`.
- Исходники SANE **не** включены в этот репозиторий: `scan/build-sane.sh`
  клонирует их при сборке (GPL-совместимость соблюдена).

## 4. LibTIFF (статически влинкована в `rastertocarps`)
- Проект: https://libtiff.gitlab.io/libtiff/ (версия 4.7.2)
- Лицензия: **LibTIFF License** + **BSD-3-Clause (UC Berkeley, `tif_lzw.c`)** —
  `licenses/LIBTIFF.txt`
- Авторы: Sam Leffler, Silicon Graphics, Inc.; The Regents of the University of California.
- Используется для генерации CCITT G4 в CUPS-фильтре; собирается локально из
  исходников, чтобы фильтр не зависел от dylib Homebrew внутри CUPS sandbox.

## 5. Zstandard / XZ (статические библиотеки в сборке `rastertocarps`)
- https://github.com/facebook/zstd — **BSD-3-Clause**
  (`licenses/ZSTD-BSD-3-Clause.txt`), Meta Platforms, Inc.
- https://tukaani.org/xz/ — **0BSD** (`licenses/XZ-0BSD.txt`), XZ Utils
- Влинкованы как статические архивы через Makefile/libtiff; уведомления сохранены.

## 6. Формат URF / AirPrint (референс, код не копировался)
- `OpenPrinting/cups-filters`, файл `filter/urftopdf.cpp`:
  https://github.com/OpenPrinting/cups-filters/blob/release-1-27-5/filter/urftopdf.cpp
  Лицензия репозитория Apache-2.0, но **этот файл** — **GPL-3.0-or-later**
  (Copyright © 2010 Neil Armstrong, © 2012 Tobias Hoffmann).
  Использован только как спецификация формата UNIRAST/URF (заголовки, PackBits,
  line-repeat); `urftocarps` и `urf_resample.c` написаны заново.
- `MacsInSpace/iOS-AirPrint-for-Mac`: https://github.com/MacsInSpace/iOS-AirPrint-for-Mac
  Файл `LICENSE` в upstream отсутствует; код не копировался — использована только
  публичная рецептура Bonjour TXT (`_ipp._tcp,_universal`,
  `URF=W8,SRGB24,CP255,RS300`, `transparent=T binary=T`) как справочная информация.

## 7. Системные компоненты macOS / Homebrew
- `cgpdftoraster`, `cupsd`, `ppdc`, `dns-sd`, `lpadmin`, `libcups`, `libz`, Python 3
  (PSF License) — поставляются с macOS / Xcode Command Line Tools, в репозиторий
  не включены и лицензируются их владельцами (Apple Inc., Python Software Foundation).
- Homebrew-формулы (`autoconf`, `automake`, `libtool`, `autoconf-archive`,
  `jpeg-turbo`, `libpng`, `libusb`, `gettext`) используются только как инструменты
  сборки и не распространяются с этим репозиторием.

## Итоговая лицензия форка
Новые файлы (`urftocarps`, `urf_resample.c`, `install-*.command`,
`airprint-mf3228.*`, `setup-queue.sh`, README) распространяются под **GPL-3.0-only**
(совместимо с лицензией upstream; полный текст в `licenses/GPL-3.0.txt`).
