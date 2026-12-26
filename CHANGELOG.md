# Changelog

All notable changes to this project are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and this project uses [Semantic Versioning](https://semver.org/).

## [1.3.0-fork] — 2026-12-26 (by [@VestaVod](https://github.com/VestaVod))

### Added

- **Intel x86_64 / macOS 13.7 support**: locally built static `libtiff` 4.7.2
  so the CUPS filter links only against system libraries (no Homebrew dylibs
  inside the CUPS sandbox). Verified end-to-end on a MacBook10,1
  (Intel Core m3, macOS 13.7.1).
- **AirPrint support for iPhone/iPad**: new `urftocarps` filter
  (UNIRAST / Apple Raster 1/8/24-bit → CUPS raster → CARPS) written from
  scratch, plus `urf_resample.c`, a fast nearest-neighbour 1-bit resampler.
  The PPD now declares `*cupsFilter: "image/urf ..."` and the new
  `airprint-mf3228.sh` LaunchAgent advertises `_airprint._tcp` and
  `_universal._sub._ipp._tcp` with `URF=W8,SRGB24,CP255,RS300`.
- One-click installers: `install-mf3228.command`, `install-airprint.command`,
  `uninstall-mf3228.command`, `setup-queue.sh`.
- `THIRD_PARTY_NOTICES.md` with full attribution of every upstream project
  and a `licenses/` directory with the complete license texts.
- `README-FORK.md` and a Russian machine-specific guide
  `README-ЭТОТ-НОУТБУК.md`.

### Verified on real hardware (MF3228, serial SBF760106858A)

- USB printing from macOS (jobs 149–160, no CUPS errors).
- Network / AirPrint-style IPP jobs (`lp -h <ip>:631`) — printed.
- URF jobs: both 1-bit and 24-bit RGB — printed.
- SANE `pixma` flatbed scan → PDF (640×877 @ 75 dpi) — captured.

## [1.2.0] — 2026-11-28

### Added

- **MF3228 Scan.app**: a small native AppKit GUI for scanning (mode,
  resolution, format, output folder, cancel, open result). It wraps the same
  `scan/mf3200scan` script and is built without an Xcode project by
  `gui/build.sh`. The folder and project paths are remembered between runs.
- Headless modes in the GUI binary: `--check` reports the detected project and
  SANE status, `--scan` runs the same code path as the Scan button.

### Changed

- README (English and Russian) and `scan/README.md` document the GUI.

## [1.1.0] — 2026-11-28

### Added

- **Flatbed scanning** through SANE's `pixma` imageCLASS backend, with
  `scan/build-sane.sh` (builds a private patched SANE in `scan/.sane/`),
  `scan/mf3200scan` (scan to PDF/PNG/TIFF/JPEG) and `scan/README.md`.
- SANE patch `scan/patches/sane-thread-local-timeout.patch`: makes
  `libusb_timeout` thread-local so the 30-second image-read timeout is not
  overwritten by the pixma reader thread.
- SANE patch `scan/patches/pixma-clear-halt.patch`: clears a stale bulk
  endpoint halt when the device is opened, so an aborted session does not
  require re-plugging the USB cable.
- `scan/build-sane.sh` tracks SANE master, because the MF3200-specific
  30-second image timeout is not in the 1.4.0 release.

### Changed

- README (English and Russian) now documents scanning and no longer describes
  the project as print-only.
- `docs/FINDINGS.md` and `docs/HARDWARE.md` document the scanner protocol and
  the timeout race.

### Verified

- Gray 150 dpi PNG and color 300 dpi PDF scans from the MF3228 flatbed on
  macOS 27.2.1 arm64, including a page printed by this driver and scanned
  back.
- Cold start: printer powered off and on, then **Scan** on the panel — the
  scan completed on the first attempt. Consecutive scans also worked while
  the scanner stayed awake.

## [1.0.0] — 2026-11-28

### Added

- Native print-only CUPS driver for the Canon MF3200 Series (CARPS, G4) on
  macOS 27, verified on Apple Silicon (source expected to build on Intel).
- MF3200-specific PPD with A4 geometry 4720×6768 dots at 600 dpi.
- Static macOS CUPS filter (`rastertocarps`) that runs inside the CUPS filter
  sandbox without Homebrew dylibs.
- One-command installer that creates the `Canon_MF3200` CUPS queue through the
  stock macOS USB backend.
- Optional persistent IOKit USB backend and LaunchDaemon for consecutive-job
  lockups.
- `carps-decode` diagnostic tool and a CARPS encode/decode round-trip test.
- GitHub Actions build/test workflow and an unsigned `.pkg` release builder.
- English and Russian documentation, protocol/hardware notes, and the
  reverse-engineering findings.

### Fixed

- **MF3228 silent no-print:** the `0x6b` document header must use the fixed
  username field `0x0007`. Upstream's `username_length + 3` value caused the
  printer to accept USB data and never print.
- Document title and username are truncated to the Windows-driver limits
  (32 and 55 bytes).
- macOS/BSD `fls()` collision that corrupted Canon-compression run lengths.

### Verified

- Canon imageCLASS / i-SENSYS MF3228, USB `04a9:2684`, firmware with
  `CMD:CARPS`.
- macOS 27.2.1 (build 26B131), arm64.
- A4 test page printed successfully through the stock macOS USB backend.

[1.2.0]: https://github.com/ilyashr/canon-mf3200-macos/releases/tag/v1.2.0
[1.1.0]: https://github.com/ilyashr/canon-mf3200-macos/releases/tag/v1.1.0
[1.0.0]: https://github.com/ilyashr/canon-mf3200-macos/releases/tag/v1.0.0
