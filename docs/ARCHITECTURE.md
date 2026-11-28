# Architecture

## Print pipeline

```text
macOS application / lp
  │
  ▼  PDF / text/plain
CUPS 2.3.4 (cupsd)
  │  cgtexttopdf → cgpdftoraster
  ▼  application/vnd.cups-raster (600 dpi, A4, 4720×6768, 1-bit)
/Library/Printers/CARPS/rastertocarps
  │  CARPS blocks (CD CA 10), new-style 0x6b document header
  │  CCITT G4 strips (libtiff), 0x1a print blocks
  ▼
stock macOS CUPS usb backend
  │  USB printer class, interface 1, bulk OUT 0x04
  ▼
Canon MF3228
```

## Components

| File | Role |
|---|---|
| `rastertocarps.c` | CUPS filter: reads raster from stdin/argv, emits CARPS. |
| `carps.h` | Packed CARPS block structures and constants. |
| `carps.drv` | PPD source; `ppdc` generates `ppd/mf3200.ppd`. |
| `macos/mf3200usb.c` | Optional IOKit USB backend/daemon for no-reattach lockups. |
| `macos/com.carps.mf3200usb.plist` | LaunchDaemon for the optional backend. |
| `tools/carps-decode.c` | Decodes CARPS jobs to PBM/G4 and diagnostics. |
| `tests/roundtrip.sh` | Build-time encode/decode verification. |

## Filter behaviour

1. Opens the PPD from `$PPD` and reads `Compression`, `NewDocInfo`,
   `ImageRefinement`, `TonerSave`, `PageSize`.
2. Writes the MF3200 new-style `0x6b` block:
   - document title record;
   - **username record with the fixed `0x0007` field** (MF3228 requirement);
   - UTC time record.
3. Writes `0x14`, `0x17`, `0x18` parameter blocks (image refinement, toner
   save, unknown parameter `00 2e 82 00 00`).
4. Writes the page header:
   `ESC%@ ESC P42;600;1J;ImgColor ESC\ ESC[11h ESC[?7;600 I ESC[20't ESC[14;;;;;;p ESC[?2h ESC[1v ESC[600;1;0;256;;0;0'c`.
5. Encodes the page as one G4 strip:
   `0x01 ESC[;4720;6768;16.P` + 13-byte print header + G4 data.
6. Writes the page end (`01 0c`), print-data end (`01 ESC P0J ESC\`), and the
   `0x19`, `0x16`, `0x13` end blocks.

### Why 4720×6768

The Windows MF3200 driver's `MF3200AU.XPD` describes the A4 printable area as
4720×6768 dots with 120/120/120/126-dot margins at 600 dpi. The PPD therefore
uses:

```text
*HWMargins: 14.3 15.44 14.3 14.4
*ImageableArea A4/A4: "14.3 15.44 580.7 827.6"
```

This yields exactly `cupsWidth=4720`, `cupsHeight=6768`.

### Why the username fixed field

The `0x6b` username record is:

```text
00 06 00 07 00 11 <name-length> <name bytes>
```

`00 07` is fixed. Upstream's generic encoder wrote `name-length + 3` there.
For a short username such as `ci`, that produced `00 05` instead of `00 07`;
the printer accepted the whole USB transfer and never printed. This is the
single most important MF3228-specific fix in this project.

### Title/user limits

The Windows driver limits the document title to 32 bytes and the username to
55 bytes. The filter truncates to these limits; longer GUI document names
otherwise break printing on the MF3228.

## USB transport

The default installation uses the stock macOS CUPS `usb` backend:

```text
usb://Canon/MF3200%20Series?serial=…
```

It talks to the printer-class interface 1 (`7/1/2`, bulk OUT `0x04`, bulk IN
`0x85`) and needs no custom daemon. This is the path used for the verified
MF3228 print.

The optional `mf3200usb` backend is an IOKit implementation that:

- opens/seizes the device and interface 1;
- sends `GET_DEVICE_ID`, `GET_PORT_STATUS`, and clears pipe stalls;
- writes the CARPS stream in 4096-byte chunks;
- can keep the interface open in a LaunchDaemon between jobs.

It is intended for cases where closing/reopening the USB interface between
jobs wedges the printer. It is not required for a first print.

## CUPS filter sandbox

macOS runs CUPS filters under a restricted sandbox that blocks loading dylibs
from `/opt/homebrew`. The filter is therefore statically linked against
Homebrew's libtiff/zstd/xz/jpeg-turbo/webp; `make build` checks with
`otool -L` that no Homebrew dylib remains. The filter and PPD live in
`/Library/Printers/CARPS` and the PPD uses an absolute `*cupsFilter` path.

## File locations

| Path | Contents |
|---|---|
| `/Library/Printers/CARPS/rastertocarps` | statically linked filter |
| `/Library/Printers/CARPS/mf3200.ppd` | installed PPD |
| `/etc/cups/ppd/Canon_MF3200.ppd` | CUPS copy of the queue PPD |
| `/usr/libexec/cups/backend/mf3200usb` | optional IOKit backend |
| `/Library/LaunchDaemons/com.carps.mf3200usb.plist` | optional LaunchDaemon |
| `/var/run/mf3200usb.sock` | optional daemon socket |
| `/var/log/mf3200usb-daemon.log` | optional daemon log |
