# Scanning — Canon MF3200 Series (MF3228)

The MF3228 flatbed scanner works through the **SANE `pixma` imageCLASS
backend**. SANE identifies the unit as a **Canon imageCLASS MF3240** because
the MF3200 Series shares the USB PID `04a9:2684` and the same scanner command
set.

The printing part of this repository is independent; scanning is a separate
CLI/PDF workflow.

## Why a patched SANE is needed

There are two separate problems:

1. **The 1.4.0 release is too old.** The MF3200-specific 30-second timeout for
   image reads (`PIXMA_BULKIN_IMAGE_TIMEOUT`) exists only in SANE master. With
   1.4.0 the first image block is aborted after ~1 s and the session loses
   sync with the scanner. `build-sane.sh` therefore tracks **master**.
2. **The USB timeout is a global variable.** In `sanei_usb.c`,
   `libusb_timeout` is shared by the pixma reader thread and the image-read
   thread. The reader's short interrupt timeout overwrites the 30 s value, so
   even master can fail on the first block. The fix is to make it
   thread-local.

```c
-static int libusb_timeout = 30 * 1000;
+static __thread int libusb_timeout = 30 * 1000;
```

The patch is in [`patches/sane-thread-local-timeout.patch`](patches/sane-thread-local-timeout.patch).
It is a SANE bug fix and should be reported upstream.

## Build the patched SANE (once)

Requirements:

```sh
brew install autoconf automake libtool autoconf-archive \
             jpeg-turbo libtiff libpng libusb gettext
```

Build a private SANE tree with only the `pixma` backend:

```sh
./scan/build-sane.sh
```

It installs into `scan/.sane/` (gitignored) and does not touch Homebrew's SANE
installation. The build takes a few minutes. It clones SANE **master** (tested
with commit `a749ae7`) from the SANE GitLab repository and applies the two
patches in `patches/`.

SANE's build system embeds the install prefix into compiler flags without
quoting, so the build fails if the repository path contains spaces. In that
case `build-sane.sh` automatically builds in
`~/Library/Caches/canon-mf3200-sane/` instead and makes `scan/.sane` a symlink
to it.

Check the result without a scanner attached:

```sh
./scan/test-scan.sh     # or: make scan-test
```

To rebuild or remove it:

```sh
rm -rf scan/.sane scan/.build
./scan/build-sane.sh
```

If the build used the cache fallback, also remove
`~/Library/Caches/canon-mf3200-sane`.

## Scan

1. Put the page on the flatbed glass.
2. Press **Scan** on the printer panel. The scanner must be in **Scan** mode.
3. Run:

```sh
./scan/mf3200scan
```

The default output is a color 300 dpi PDF on the Desktop, opened in Preview.
The first block can take up to 30 seconds while the scanner wakes.

Consecutive scans work while the scanner stays awake. After a long idle period
or an aborted session, press **Scan** on the panel again; a stale bulk endpoint
halt is cleared automatically by the patched backend, so re-plugging the USB
cable is normally not needed.

Useful options:

```sh
./scan/mf3200scan --gray --dpi 300
./scan/mf3200scan --format png --output ~/Desktop/page.png
./scan/mf3200scan --device 'pixma:04A92684_SBF770133716A'
./scan/mf3200scan --timeout 600     # 600 dpi color can take longer
./scan/mf3200scan --list
./scan/mf3200scan --no-prompt --no-open
```

The panel Scan button may start the printer's own scan-to-computer prompt.
The SANE session takes over; if the panel asks for a computer, choose this Mac.
If a previous scan hung, power-cycle the printer before trying again.

## GUI

A native wrapper for this script is included:

```sh
./gui/build.sh             # from the repository root
open "dist/MF3228 Scan.app"
```

It offers mode/resolution/format pickers, an output folder, cancel and
"open after scanning", and calls `mf3200scan` with the same options. See
[../gui/README.md](../gui/README.md).

## Troubleshooting

| Symptom | Check |
|---|---|
| `Scanner not found` | USB connected; press Scan on the panel; `./scan/mf3200scan --list`. |
| First command fails with `EIO` / nothing happens | The scanner is not in Scan mode. Power-cycle, press Scan, retry. |
| Scan starts, then hangs | The patched SANE is required; rebuild with `./scan/build-sane.sh`. The CLI aborts after 300 s by default (`--timeout`). |
| Stuck after a cancelled scan | Power-cycle the printer. |
| `scanimage -L` says `MF3240` | Expected: same PID/command set as the MF3200 Series. |
| Build fails on `-DPATH_SANE_*` or paths with spaces | `build-sane.sh` handles this by building in `~/Library/Caches/canon-mf3200-sane`; if `$HOME` also contains spaces, move the repository. |
| Color scans are huge | Use `--gray` or lower `--dpi`. |
| ADF | The MF3228 has no ADF; this driver scans the flatbed only. |

Debug log:

```sh
SANE_DEBUG_PIXMA=255 ./scan/mf3200scan --gray --dpi 75 --no-open
```

## How it works

```text
MF3228 panel Scan
  → SANE pixma imageCLASS backend (libusb)
  → vendor interface 0, bulk OUT 0x01 / bulk IN 0x82
  → commands f320/db20/dd20/de20/d420/ef20
  → raw grayscale/RGB image
  → scanimage → PDF/PNG/TIFF/JPEG
```

The MF3228 has no standard eSCL/AirScan scanner interface. This is the same
imageCLASS protocol used by SANE for the MF3240 and other monochrome
imageCLASS units.

## Integration status

This is a command-line scanner that writes PDF/PNG/TIFF/JPEG. It does not
register a macOS Image Capture (ICA) scanner plugin; Image Capture and
Preview's "Import from Scanner" will not list it. A native ICA/TWAIN bridge or
a small Swift app is future work.

## License and credits

- SANE `pixma` backend: Copyright © 2011–2020 Rolf Bensch and contributors,
  GPL-2.0-or-later with the SANE linking exception.
- The timeout patch is distributed under the same SANE terms.
- The `mf3200scan` wrapper is GPL-3.0, like the rest of this repository.

See [NOTICE.md](../NOTICE.md) and [docs/FINDINGS.md](../docs/FINDINGS.md).
