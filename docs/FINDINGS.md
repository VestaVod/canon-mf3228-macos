# Reverse-engineering findings

This is a short record of how the MF3228 driver was made to work, including the
dead ends, so future contributors do not repeat them.

## 1. The printer is not UFR II

Initial attempts assumed the MF3200 Series used Canon UFR II LT. Reference
UFR II jobs (including known-good output from Canon's Linux UFR II filter) were
sent to both USB interfaces. Every byte was accepted; nothing printed and the
panel stayed idle.

The USB printer-class `GET_DEVICE_ID` was initially probed with the wrong
`wIndex`, which STALLed. Using `wIndex = interface << 8` (as the IOKit backend
does) returned:

```text
MFG:Canon;MDL:MF3200 Series;CMD:CARPS;CLS:PRINTER;DES:Canon MF3200 Series;
```

`CMD:CARPS` is definitive: the device consumes **CARPS**, not UFR II.

## 2. The Windows driver confirms CARPS

The original MF3200 Windows driver disc (`MF3200AU.INF`, `print.cab`) contains:

- `DataFile=MF3200AU.XPD`
- `CARPS_FILES`, `CFG`, `CNAR0M.dll` with the string `P42;%d;1J;ImgColor`
- `MF3200AU.XPD` paper table: A4 = 4720×6768 dots, margins 120/120/120/126

This established the target raster geometry and the page-header template.

## 3. Existing open-source CARPS work

[ondrej-zary/carps-cups](https://github.com/ondrej-zary/carps-cups) already
implements CARPS for many Canon printers, including an MF3200 entry marked
"should work, new-style header". Its macOS port
([BrunoO/canon-mf3110-macos](https://github.com/BrunoO/canon-mf3110-macos))
provided the static CUPS filter pattern and the IOKit USB backend.

A first macOS build using the upstream `0x6b` header still did not print.
The USB write succeeded (stock CUPS backend and the IOKit backend both wrote
all bytes), but the printer stayed idle.

## 4. The actual MF3228 bug: username field `0x0007`

[redjoe/carps-cups](https://github.com/redjoe/carps-cups) contains a dedicated
MF3200 filter marked **tested**. Comparing its `0x6b` document header with the
upstream encoder exposed one functional difference:

| Record | Upstream (generic) | redjoe MF3200 |
|---|---|---|
| username | `00 06 00 (len+3) 00 11 <len> <name>` | `00 06 00 07 00 11 <len> <name>` |

For a 2-byte username (`ci`), upstream emitted `00 05`; the working MF3200
filter emits `00 07`. Everything else in the document header was byte-for-byte
identical.

The printer accepted both streams over USB. Only the fixed `0x0007` form
actually printed:

1. Patch `rastertocarps.c` to write `info->data_len = 0x0007` for the username.
2. Generate the CARPS stream with A4 4720×6768 geometry.
3. Send it through the stock macOS CUPS USB backend.
4. **The page printed.**

This is the single MF3228-specific quirk that made the difference between
"successful USB transfer" and a physical page.

## 5. Secondary fixes

- **Title/user limits:** the Windows driver caps the document title at 32 bytes
  and the username at 55 bytes. Longer titles (common in macOS GUI apps) cause
  the same silent no-print. The filter now truncates.
- **MacOS `fls()` collision:** the upstream encoder used a 0-indexed `fls()`;
  macOS `<strings.h>` declares a 1-indexed `fls(int)`. Renaming the local
  helper to `carps_fls()` prevents corrupted Canon-compression run lengths.
- **Static linking:** macOS CUPS filters run in a sandbox that blocks
  `/opt/homebrew` dylibs. The filter is statically linked against
  libtiff/zstd/xz/jpeg-turbo/webp.

## 6. Verified result

```text
macOS 27.2.1 (26B131), arm64
Canon MF3228, USB 04a9:2684
A4, 600 dpi, CARPS G4, 4720×6768
Stock macOS CUPS usb backend
→ page printed
```

## 7. The scanner side: SANE `pixma` imageCLASS

The vendor interface 0 (`255/0/255`, bulk OUT `0x01`, bulk IN `0x82`,
interrupt IN `0x83`) is the scanner. The MF3228 has no eSCL/AirScan service;
it speaks Canon's imageCLASS scanner command set, which SANE implements in
`backend/pixma/pixma_imageclass.c`.

SANE matches the unit by PID. Because `04a9:2684` is shared across the MF3200
Series, SANE reports it as **Canon imageCLASS MF3240** and exposes it as:

```text
pixma:04A92684_SBF770133716A
```

The session uses these commands on interface 0:

| Command | Purpose |
|---|---|
| `f320` | status / wake |
| `db20` | start session |
| `dd20` | select source (flatbed) |
| `de20` | set parameters (mode, resolution, geometry) |
| `d420` | read image blocks |
| `ef20` | abort / end session |

A raw libusb probe of `f320` on an idle scanner simply times out; the device
only answers once it has been put into Scan mode from the panel. That is
expected behavior, not a protocol error.

## 8. The macOS scanner timeout

On macOS the first image block after pressing Scan can take several seconds
while the scanner wakes. SANE master has a model-specific
`PIXMA_BULKIN_IMAGE_TIMEOUT` of 30 s for the MF3200 series; the 1.4.0 release
does not, and aborts the first block after ~1 s. That is why
`scan/build-sane.sh` tracks master rather than tag 1.4.0.

The timeout is also stored in a **global** variable in `sanei_usb.c`:

```c
static int libusb_timeout = 30 * 1000;
```

The pixma backend runs a reader/interrupt thread that sets a short (~1 s)
timeout on the same variable, so the image-read thread can inherit it and the
first `d420` transfer fails with `EIO`. Making the timeout thread-local fixes
that race:

```c
static __thread int libusb_timeout = 30 * 1000;
```

This is an upstream SANE bug; the patch is in
[`scan/patches/sane-thread-local-timeout.patch`](../scan/patches/sane-thread-local-timeout.patch).
The stock Homebrew `sane-backends` build reproduces both failures, so
`scan/build-sane.sh` builds a private copy instead.

A related quirk: after an aborted session the vendor bulk endpoint can stay
stalled, and because the printer keeps its USB address across a power cycle
(`libusb:001:001` on the test unit) the host may still see the stalled
endpoint. A `CLEAR_HALT` (as `libusb_clear_halt`, or a USB re-plug) revives
the endpoint; `f320` then succeeds again.

## 9. Scanner operating precondition

The scanner only accepts a session after the user presses **Scan** on the
printer panel; there is no software command that reliably switches it into
Scan mode. A `SOFT_RESET` on interface 0 can briefly revive the endpoint but is
not dependable. After a cancelled or failed scan the unit can stay wedged, and
a power-cycle is required before the next attempt.

## 10. Verified scan result

```text
macOS 27.2.1 (26B131), arm64
SANE master + thread-local timeout patch + clear-halt patch
Gray 150 dpi PNG  -> 1280×1754, exit 0
Color 300 dpi PDF -> 1.4 MB, exit 0
```

A cold start (printer powered off and on, then **Scan** on the panel) scanned
on the first attempt with the patched backend. Consecutive scans also worked
without pressing Scan again while the scanner stayed awake.

A page printed by this driver was scanned back and is fully legible,
including Cyrillic text and footnotes.

## 11. Open questions

- Whether MF3220/MF3240 use exactly the same `0x0007` layout (expected).
- Whether the stock usb backend can print many consecutive jobs without the
  optional IOKit daemon on every macOS build.
- Whether the remaining `0x18` parameter block or toner-save defaults need
  adjustment for specific firmware revisions.
- Which other MF3200 Series variants share the scanner command set; SANE only
  knows the PID, not the model name.
- Whether a small Image Capture (ICA) plugin or Swift app can wrap the SANE
  backend so the scanner appears in macOS GUI apps.

If you can test another MF3200 Series variant, please open an issue with the
USB Device ID and the result.
