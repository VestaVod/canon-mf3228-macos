# Hardware notes — Canon MF3228

Tested with a Canon imageCLASS / i-SENSYS **MF3228** over USB on macOS 27.2.1
(build 26B131), Apple Silicon.

## USB identity

| Field | Value |
|---|---|
| VID:PID | `04a9:2684` |
| Product string | `MF3200` |
| Vendor string | `Canon Inc.` |
| Serial (test unit) | `SBF770133716A` |
| bcdDevice | `0x0100` |
| Device ID | `MFG:Canon;MDL:MF3200 Series;CMD:CARPS;CLS:PRINTER;DES:Canon MF3200 Series;` |

The Device ID is the key diagnostic: `CMD:CARPS` means the printer is **not**
a UFR II device. UFR II/PCL jobs are accepted over USB and silently ignored.

## USB interfaces

| Interface | Class / Sub / Proto | Endpoints | Role |
|---|---|---|---|
| 0 | `255 / 0 / 255` (vendor) | bulk OUT `0x01`, bulk IN `0x82`, interrupt IN `0x83` (64 B) | **scanner** — used by SANE `pixma` |
| 1 | `7 / 1 / 2` (printer) | bulk OUT `0x04`, bulk IN `0x85` | **print channel used by CARPS** |

The printer is a single-configuration device (`bConfigurationValue=1`,
`bNumInterfaces=2`).

### GET_DEVICE_ID notes

The standard printer-class `GET_DEVICE_ID` request works on interface 1 when
`wIndex` is `interface << 8` (e.g. `0x0100`), which is what the IOKit backend
uses. A naïve libusb probe with `wIndex=1` can STALL on this device; this is a
request-encoding quirk, not a missing printer-class interface.

### GET_PORT_STATUS

`GET_PORT_STATUS` on interface 1 returns `0x18` on an idle, ready printer.
In this device's interpretation that means selected / no error; the printer
also reports busy while idle, so do not use the busy bit as a stuck-job
indicator.

## Print language

- CARPS (Canon Advanced Raster Printing System), G4 compression.
- New-style `0x6b` document header, not the older `0x11`/`0x12` pair.
- A4 render area: 4720×6768 dots at 600 dpi.
- The Windows driver disc's `MF3200AU.XPD` contains the printable-area table
  used to derive the PPD margins.

## Scanner

- Accessed through interface 0 with SANE's `pixma` imageCLASS backend; SANE
  identifies the unit as **Canon imageCLASS MF3240** (shared PID `04a9:2684`).
- SANE device name on the test unit:
  `pixma:04A92684_SBF770133716A`.
- Commands: `f320` status, `db20` start, `dd20` source, `de20` parameters,
  `d420` read image, `ef20` abort.
- The scanner must be put into Scan mode with the panel **Scan** button; there
  is no reliable software wake command.
- No eSCL/AirScan or ICA scanner interface is exposed.
- The first image block can take up to 30 s while the scanner wakes; SANE
  needs a thread-local USB timeout for this (see
  [scan/README.md](../scan/README.md)).

## Observed failure modes

| Action | Result |
|---|---|
| Send UFR II LT reference job to interface 1 | USB write succeeds, no print, no panel error |
| Send UFR II/CAPT to interface 0 | no print |
| Send CARPS with the generic username field | USB write succeeds, no print |
| Send CARPS with fixed username `0x0007` and 4720×6768 | **prints** |
| Power-cycle after a failed job | reliably clears the printer state |
| Printer panel paper size != A4 | job may not print; set panel to A4 |
| Probe scanner endpoint `0x01` while idle | `LIBUSB_ERROR_TIMEOUT` — scanner is not in Scan mode |
| Scan without pressing panel **Scan** | `EIO` after ~2.5 s or no image |
| Scan started but never finished | power-cycle the printer and press **Scan** again |

## Tested configuration

```text
macOS 27.2.1 (26B131), arm64
CUPS 2.3.4
Canon MF3228, USB 04a9:2684
A4 plain paper, printer panel set to A4
Stock macOS CUPS usb backend
SANE master (patched, pixma backend) for scanning
```

Other MF3200 Series models are expected to share the CARPS protocol, but only
the MF3228 has been verified.
