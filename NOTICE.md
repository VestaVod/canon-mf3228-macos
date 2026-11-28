# Notices and third-party components

This project is licensed under the **GNU General Public License v3.0**
(see [LICENSE](LICENSE)). It is a derivative work of the following GPL-3.0
projects:

## carps-cups

- Upstream: https://github.com/ondrej-zary/carps-cups
- Author: Ondrej Zary and contributors
- License: GPL-3.0
- Used for: CARPS protocol structures, `rastertocarps.c` encoder, `carps.drv`
  PPD source, `carps-decode.c` diagnostic tool, CARPS protocol documentation.

## canon-mf3110-macos

- Upstream: https://github.com/BrunoO/canon-mf3110-macos
- License: GPL-3.0
- Used for: macOS filter build fixes (`carps_fls()`), static-link build
  pattern, IOKit USB backend and LaunchDaemon pattern adapted for the MF3228.

## redjoe/carps-cups

- Upstream: https://github.com/redjoe/carps-cups
- License: GPL-3.0
- Used for: MF3200 G4/CARPS analysis, the tested MF3200 document/username
  layout, and the MF3200 protocol notes in `docs/MF3200.md`.

## SANE — pixma backend

Scanning support builds on SANE (Scanner Access Now Easy) and its `pixma`
backend, which is **not vendored** in this repository: `scan/build-sane.sh`
clones SANE master at build time and applies the patches in `scan/patches/`.

- Upstream: https://gitlab.com/sane-project/backends
- Authors: Rolf Bensch and the SANE contributors; imageCLASS support derives
  from the `pixma_imageclass.c` backend.
- License: **GPL-2.0-or-later with the SANE linking exception**. The full text
  is in the cloned SANE tree (`COPYING`, `LICENSE`) and at
  https://www.sane-project.org/license.html
- Used for: the imageCLASS scanner protocol (`f320`/`db20`/`dd20`/`de20`/
  `d420`/`ef20`), USB transport and the `scanimage` CLI.
- The patches in `scan/patches/` (thread-local USB timeout and clear-halt at
  open) are distributed under the same SANE terms. `scan/mf3200scan` is
  GPL-3.0, like the rest of this repository; it invokes SANE as a separate
  program.

## Build-time libraries

The macOS filter is statically linked against libraries supplied by Homebrew.
They are not vendored in this repository; their licenses apply to the resulting
binary distribution:

| Library | License (summary) |
|---|---|
| libtiff | libtiff license (BSD-style) |
| zstd | BSD-3-Clause / GPL-2.0 dual |
| xz/liblzma | public domain / LGPL-2.1+ components |
| jpeg-turbo | BSD-style / IJG |
| webp | BSD-3-Clause |

If you publish a compiled `.pkg` or binary, include the license texts of these
libraries as required by their terms. Homebrew's package directories contain
the authoritative license files.

## Trademarks

Canon, imageCLASS, i-SENSYS, LASERCLASS, MF3200 and MF3228 are trademarks or
registered trademarks of Canon Inc. This project is an independent,
community-developed driver. It is not affiliated with, endorsed by, or
supported by Canon Inc.

No Canon proprietary binaries, Windows drivers, firmware, or original Canon
installer packages are included in this repository. The protocol notes are the
result of interoperability research.
