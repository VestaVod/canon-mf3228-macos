# Canon MF3200 Series (MF3228) — native macOS CUPS driver

> **This is a fork** of [`ilyashr/canon-mf3200-macos`](https://github.com/ilyashr/canon-mf3200-macos)
> by **[@VestaVod](https://github.com/VestaVod)**, adapted and verified on
> **Intel Mac, macOS 13.7.1**, with added **AirPrint support**
> (iPhone/iPad printing via `image/urf`), one-click installers and
> full third-party license attribution. See
> [`README-FORK.md`](README-FORK.md) and
> [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
> Русская версия: [`README.ru.md`](README.ru.md).

**Native macOS 27 driver for the Canon imageCLASS / i-SENSYS MF3200 Series
over USB: CARPS printing through CUPS and flatbed scanning through a patched
SANE. Verified on Apple Silicon (macOS 27) — and in this fork on Intel
(macOS 13.7.1, MacBook10,1) as well.**

![Platform](https://img.shields.io/badge/platform-macOS%2027%20%7C%20arm64%20%7C%20macOS%2013.7%20Intel%20tested-blue)
![License](https://img.shields.io/badge/license-GPL--3.0-green)
![Scanning](https://img.shields.io/badge/scanning-SANE%20CLI-blue)
![AirPrint](https://img.shields.io/badge/AirPrint-iPhone%20%2F%20iPad%20✅-success)
[![Build](https://github.com/ilyashr/canon-mf3200-macos/actions/workflows/build.yml/badge.svg)](https://github.com/ilyashr/canon-mf3200-macos/actions/workflows/build.yml)

## 🖨️ AirPrint — print from iPhone/iPad (this fork)

The upstream driver prints from the Mac only. **This fork adds AirPrint**:
with the Mac acting as a print server, the MF3228 appears in the standard
print dialog on **iPhone/iPad** (AirPrint) and in any IPP client on the
network — no extra apps, no Windows/Linux server.

- Custom `urftocarps` filter: Apple Raster / UNIRAST (1/8/24-bit) → CARPS,
  so iOS jobs print natively (`URF=W8,SRGB24,CP255,RS300`).
- Bonjour advertisement via a LaunchAgent: `_airprint._tcp` +
  `_universal._sub._ipp._tcp`, starts automatically at login.
- Requirements: phone and Mac on the same Wi-Fi, Mac awake, printer on USB.
- Verified on a real MF3228: iPhone print jobs in both PDF and URF printed
  successfully.
- Setup: run `install-airprint.command` once (details in
  [`README-FORK.md`](README-FORK.md), по-русски —
  [`README-ЭТОТ-НОУТБУК.md`](README-ЭТОТ-НОУТБУК.md)).

Canon does not provide a working macOS 27 driver for the MF3200 Series. This
project makes the **MF3228** (and likely its MF3220/MF3240 siblings) print from
modern macOS without a Linux/Windows print server.

**Русская версия:** [README.ru.md](README.ru.md)

---

## Why this driver exists

The tested MF3200 Series firmware does **not** use UFR II, despite what some
sources suggest. Its USB Device ID reports:

```text
MFG:Canon;MDL:MF3200 Series;CMD:CARPS;CLS:PRINTER;DES:Canon MF3200 Series;
```

The printer speaks **CARPS** (Canon Advanced Raster Printing System). Sending
UFR II or PCL data results in a silent no-op: the printer accepts the USB
transfer and stays idle.

A second gotcha is specific to the MF3228: in the new-style `0x6b` document
header, the username record must contain the **fixed field `0x0007`**. The
generic upstream implementation writes `username_length + 3` instead. With a
short username the printer again accepts every byte and prints nothing. This
repository contains the fix.

The A4 raster geometry is **4720 × 6768 dots at 600 dpi**, taken from the
Windows driver's `MF3200AU.XPD`, and the page is encoded as **CCITT G4**.

See [docs/FINDINGS.md](docs/FINDINGS.md) for the full investigation.

## Supported hardware

| Model | Status |
|---|---|
| imageCLASS / i-SENSYS **MF3228** | ✅ tested on macOS 27.2.1 arm64 |
| MF3220 / MF3240 | expected to work (same MF3200 Series CARPS protocol) |
| MF8100 Series | ❌ different color CARPS format |
| Flatbed scanning | ✅ tested via SANE `pixma` ([guide](scan/README.md)) |
| Fax | ❌ not supported |

Requirements:

- macOS 27, tested on 27.2.1 arm64; recent earlier macOS versions with CUPS
  PPD support may also work. The source is architecture-neutral and should
  build on Intel Macs, but only arm64 has been physically verified.
- USB connection (the stock macOS `usb` backend is used).
- Printer panel paper size set to **A4**.

## Install

```sh
git clone https://github.com/ilyashr/canon-mf3200-macos.git
cd canon-mf3200-macos
./install.sh
```

The installer:

1. checks Xcode Command Line Tools and Homebrew build libraries;
2. builds a statically linked CUPS filter and the PPD;
3. installs `/Library/Printers/CARPS/rastertocarps` and `mf3200.ppd`;
4. creates the CUPS queue **`Canon_MF3200`** using the stock USB backend.

It asks for your administrator password because `/Library/Printers` and the
CUPS queue are system-wide.

Dependencies for building (installed once via Homebrew):

```sh
brew install libtiff zstd xz jpeg-turbo webp
```

## Print a test page

```sh
make print-test
# or
echo "Canon MF3228 test $(date)" | lp -d Canon_MF3200 -o PageSize=A4 -o media=A4
```

The printer panel must show **A4**; CARPS is strict about paper-size matching.

## Scan

The flatbed scanner works through SANE's `pixma` imageCLASS backend. This
repository builds a private patched SANE in `scan/.sane/` and wraps it in a
small CLI; macOS Image Capture does not list the device.

```sh
brew install autoconf automake libtool autoconf-archive \
             jpeg-turbo libtiff libpng libusb gettext
./scan/build-sane.sh    # once: clone, patch and build SANE master
./scan/mf3200scan       # color 300 dpi PDF on the Desktop
```

Before scanning, put the page on the glass and press **Scan** on the printer
panel; the scanner must be in Scan mode. Other options:

```sh
./scan/mf3200scan --gray --dpi 300
./scan/mf3200scan --format png --output ~/Desktop/page.png
./scan/mf3200scan --list
```

See [scan/README.md](scan/README.md) for the SANE timeout patch, supported
modes and troubleshooting.

### GUI

A small native window is included for the same workflow:

```sh
./gui/build.sh
open "dist/MF3228 Scan.app"
```

Choose mode, resolution and format, then click **Scan**. The app uses the same
`scan/mf3200scan` script and remembers the project and output folders. See
[gui/README.md](gui/README.md).

## How it works

```mermaid
flowchart LR
    A["macOS app / lp"] --> B["cgpdftoraster<br/>600 dpi, A4, 4720×6768"]
    B --> C["rastertocarps<br/>CARPS G4 + 0x6b header"]
    C --> D["macOS CUPS usb backend"]
    D --> E["Canon MF3228"]
```

- `rastertocarps` reads CUPS raster data, emits the MF3200 new-style `0x6b`
  document header, page parameters (`ESC[600;1;0;256;;0;0'c`), and G4 strips.
- The filter is statically linked against libtiff/zstd/xz/jpeg-turbo/webp so it
  runs inside the macOS CUPS filter sandbox without Homebrew dylibs.
- The stock macOS `usb` backend sends the stream to the printer-class
  interface (interface 1, bulk OUT `0x04`).

An optional persistent IOKit backend (`macos/mf3200usb.c` + LaunchDaemon) is
included for the rare case where the stock backend wedges between consecutive
jobs:

```sh
make install-iokit
```

## Build and test

```sh
make build     # filter + optional backend + carps-decode + PPD
make test      # CUPS raster → CARPS → decode round-trip
make status    # installed files, queue, USB URI, filter dylibs
make probe     # USB interfaces/endpoints and printer status
make package   # unsigned, host-architecture .pkg in dist/ (optional)
```

The round-trip test verifies:

- strip geometry `4720×6768`, G4 compression (type 16);
- no decoder underflows/unknown compression;
- the username record is the MF3200-specific `00 06 00 07 00 11 …` form.

CI runs the same build and test on a macOS GitHub runner
(`.github/workflows/build.yml`).

## Known limitations

- **No Image Capture integration.** Scanning is a CLI/PDF workflow
  (`./scan/mf3200scan`); Image Capture, Preview's "Import from Scanner" and
  other ICA/TWAIN apps do not list the scanner yet.
- **Fax** is not supported.
- Only the **MF3228** has been verified. MF3220/MF3240 are expected to work
  but need hardware reports.
- Some units may wedge between consecutive jobs with the stock USB backend;
  `make install-iokit` is the fallback.
- `make package` builds for the host architecture and, on macOS 27, can
  include harmless AppleDouble `._*` entries in the payload (protected
  `com.apple.provenance` xattr). The shell installer is the recommended path;
  build the `.pkg` on an older macOS/CI runner for a clean payload.

## Troubleshooting

| Symptom | Check |
|---|---|
| Job completes but nothing prints | Printer panel paper size must be **A4**; power-cycle the printer after a failed job. |
| Queue missing | `lpstat -p Canon_MF3200`; re-run `sudo make install`. |
| Printer not found | `lpinfo -v \| grep -i Canon`; reconnect USB. |
| Filter fails to load | `sudo tail -n 100 /var/log/cups/error_log`; check `otool -L /Library/Printers/CARPS/rastertocarps` for Homebrew dylibs. |
| Second job wedges | `make install-iokit` and print again. |
| Scan fails, hangs or ends with `EIO` | Press **Scan** on the printer panel first; power-cycle after a failed attempt. See [scan/README.md](scan/README.md). |
| macOS quarantine warning | The installer clears `com.apple.quarantine` on `/Library/Printers/CARPS`. |

For a bug report, include your macOS version, printer model, `lpstat -p`,
`lpinfo -v`, `make status`, and the relevant CUPS error-log lines.

## Uninstall

```sh
./uninstall.sh
# or
make uninstall
```

## Project layout

```text
rastertocarps.c        CUPS filter (CARPS G4 encoder)
carps.h                CARPS protocol structures
carps.drv              PPD source (MF3200 only)
macos/mf3200usb.c      optional persistent IOKit USB backend
macos/*.plist          LaunchDaemon for the optional backend
tools/carps-decode.c   CARPS debug/verification tool
tests/roundtrip.sh     build-time CARPS round-trip test
docs/PROTOCOL.md       CARPS protocol notes
docs/MF3200.md         MF3200-specific format notes
docs/HARDWARE.md       USB descriptors and printer behavior
docs/FINDINGS.md       how the driver was reverse-engineered
scripts/build-pkg.sh   unsigned .pkg package builder
scan/build-sane.sh     builds a private patched SANE (pixma only)
scan/mf3200scan        scan CLI (PDF/PNG/TIFF/JPEG)
scan/README.md         scanning guide and SANE patch notes
scan/patches/          SANE patches (thread-local timeout, clear-halt)
gui/build.sh           builds "MF3228 Scan.app" (AppKit, no Xcode)
gui/main.swift         GUI source
```

`build/` and `ppd/*.ppd` are generated and ignored by git.

## Credits and license

This project is **GPL-3.0** and is based on:

- [ondrej-zary/carps-cups](https://github.com/ondrej-zary/carps-cups) —
  CARPS protocol, filter and PPD (Copyright © 2014 Ondrej Zary, GPL-3.0).
- [BrunoO/canon-mf3110-macos](https://github.com/BrunoO/canon-mf3110-macos) —
  macOS filter fixes and the IOKit USB backend pattern (GPL-3.0).
- [redjoe/carps-cups](https://github.com/redjoe/carps-cups) — MF3200 G4/CARPS
  analysis and the tested MF3200 filter (GPL-3.0).
- SANE `pixma` backend — imageCLASS scanning protocol (Copyright © Rolf Bensch
  and contributors, GPL-2.0-or-later with the SANE linking exception).

See [NOTICE.md](NOTICE.md) for details. Canon, imageCLASS, i-SENSYS, MF3200 and
MF3228 are trademarks of Canon Inc. This project is not affiliated with or
endorsed by Canon.
