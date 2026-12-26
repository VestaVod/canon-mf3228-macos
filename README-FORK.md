# Canon MF3228 on modern macOS (Intel + AirPrint + SANE)

**Fork author and maintainer: [@VestaVod](https://github.com/VestaVod)**
(upstream: [@ilyashr](https://github.com/ilyashr/canon-mf3200-macos)).

This fork, created and verified by [@VestaVod](https://github.com/VestaVod),
makes the **Canon imageCLASS / i-SENSYS MF3228** (MF3200 Series,
USB `04a9:2684`, CARPS protocol) work on an **Intel Mac running macOS 13.7.1**
both locally and **from iPhone/iPad via AirPrint**, plus flatbed scanning via
patched SANE.

Based on [`ilyashr/canon-mf3200-macos`](https://github.com/ilyashr/canon-mf3200-macos)
(GPL-3.0). See [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) for every
upstream project, license and attribution.

## What this fork adds over upstream
- Intel x86_64 / macOS 13 build (upstream was verified on macOS 27 arm64):
  locally built static `libtiff` so the CUPS filter has no Homebrew dylibs.
- **AirPrint support**: custom `urftocarps` filter (UNIRAST/Apple Raster →
  CUPS raster → CARPS) + `urf_resample.c`, `*cupsFilter: "image/urf ..."`
  in the PPD, and `airprint-mf3228.sh`/`.plist` LaunchAgent advertising
  `_airprint._tcp` and `_universal._sub._ipp._tcp` with
  `pdl=application/pdf,image/urf`, `URF=W8,SRGB24,CP255,RS300`.
- Russian/English installation and troubleshooting notes for this machine
  (`README-ЭТОТ-НОУТБУК.md`), one-click `.command` installers/uninstallers.

## Tested system (what this was verified on)

| Item | Value |
|---|---|
| Machine | Apple MacBook 12" 2017 (`MacBook10,1`) |
| CPU | Intel Core m3-7Y32, **x86_64** |
| RAM | 8 GB |
| macOS | **13.7.1 Ventura (22H221)**, x86_64 |
| CUPS | 2.3.x (system CUPS, `Port 631`) |
| Xcode CLT | `/Library/Developer/CommandLineTools`, SDK macOS |
| Homebrew | `/usr/local` (Intel layout) |
| Printer | Canon MF3228, USB `04a9:2684`, serial `SBF760106858A`, `CMD:CARPS` |

All features verified on this exact setup: USB printing, AirPrint from
iPhone (PDF and URF, 1-bit and 24-bit), network IPP jobs, SANE flatbed scan.

## Will it run on your system?

- **Intel Mac, macOS 11–13**: should work — the filter is a plain x86_64
  binary linked only against system libs (`libSystem`, `libz`, `libcups`,
  `libcupsimage`). macOS 13.7.1 is what it was tested on.
- **Apple Silicon (arm64)**: expected to work — upstream verified printing
  on macOS 27 arm64; rebuild with the same steps (`brew install libtiff …`,
  `make build && make install`).
- **macOS 10.15–13**: printing should work; AirPrint needs `rastertourf`
  (present on macOS 11+). On very old CUPS versions your mileage may vary.
- **Printer**: any MF3200-series device speaking CARPS over USB
  (`MF3210/MF3220/MF3228/MF3240`, USB `04a9:2684`/`2686`/`2737` — verify
  with `lpinfo -v`). MF3228 specifically needs the `0x0007` username fix,
  which is included.
- **Network/AirPrint**: phone and Mac must be on the same Wi-Fi; Mac must be
  awake (enable "Prevent automatic sleeping on power adapter" for a
  print-server role).
- **Scanning**: not Image Capture — patched SANE CLI only; needs
  `autoconf automake libtool autoconf-archive jpeg-turbo libtiff libpng
  libusb gettext` from Homebrew.

## Install (Intel macOS 13)

```sh
brew install libtiff zstd xz jpeg-turbo webp
./install.sh                  # upstream build + queue (needs sudo)
./install-airprint.command    # adds URF filter, PPD line and AirPrint agent
```
For detailed notes about this specific laptop, see `README-ЭТОТ-НОУТБУК.md`.

## Printing
- Connect the MF3228 over USB, set **A4** on the printer panel.
- Print from macOS: queue `Canon_MF3200`; from iPhone/iPad: **Canon MF3228 (MacBook)**
  in the AirPrint printer list (Mac awake, same Wi-Fi).

## Scanning
Flatbed only, via patched SANE `pixma` (CLI/PDF; not Image Capture):
```sh
brew install autoconf automake libtool autoconf-archive \
             jpeg-turbo libtiff libpng libusb gettext
./scan/build-sane.sh
./scan/mf3200scan --list
./scan/mf3200scan
```
Press **Scan** on the printer panel before scanning.

## License
GPL-3.0-only (same as upstream). Full third-party license texts in `licenses/`
and details in `THIRD_PARTY_NOTICES.md`.
