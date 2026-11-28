---
name: Bug report
about: Report a printing problem or a hardware compatibility issue
title: "[BUG] "
labels: bug
assignees: ""
---

## Environment

- macOS version and build:
- Mac architecture (arm64 / x86_64):
- Printer model (MF3228 / MF3220 / MF3240 / other):
- USB VID:PID (`lpinfo -v`, `ioreg`, or System Information):
- Driver version (`cat VERSION` or release tag):

## Problem

What happens? Include whether the job reports success, whether the printer
panel shows an error, and whether a power cycle changes the result.

## Diagnostics

Please paste the relevant output:

```text
lpstat -p Canon_MF3200
lpinfo -v | grep -i Canon
make status
sudo tail -n 100 /var/log/cups/error_log
```

If possible, attach the generated CARPS file and the decoder output:

```sh
make test
```

## Checklist

- [ ] The printer panel paper size is A4.
- [ ] I tried a power cycle (off, 5 seconds, on).
- [ ] I tried a second job; if it wedged, I tried `make install-iokit`.
- [ ] I did not include a serial number, password, or other personal data.
