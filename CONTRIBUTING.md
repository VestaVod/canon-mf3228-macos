# Contributing

Thanks for helping make old Canon printers usable on modern macOS.

## Most useful contributions

1. **Hardware reports.** Confirm whether the driver works on MF3220, MF3240,
   or other MF3200 Series variants. Include the USB Device ID string, macOS
   version, and whether A4 printing and consecutive jobs work.
2. **Bug reports with diagnostics.** Use the issue template and include
   `lpstat -p`, `lpinfo -v`, `make status`, and CUPS error-log excerpts.
3. **Protocol findings.** If you capture CARPS traffic from a Windows driver
   for another MF3200 variant, document the differences in `docs/`.

## Build and test

```sh
brew install libtiff zstd xz jpeg-turbo webp
make build
make test
```

`make test` must pass before submitting a pull request. It performs a full
CUPS-raster → CARPS → decode round-trip and checks the MF3200 username record.

## Code style

- Keep changes minimal and focused; do not reformat unrelated upstream code.
- Match the existing C style (tabs, C99, `snake_case` functions).
- Do not remove the MF3200-specific `0x0007` username field or the
  4720×6768 A4 geometry without hardware evidence.
- Document protocol changes in `docs/`.

## Pull requests

- Describe what you changed and which printer/macOS version you tested.
- Keep the GPL-3.0 license and upstream copyright notices intact.
- By submitting a PR you agree to license your contribution under GPL-3.0.

## What not to include

Do not add Canon proprietary drivers, firmware, DLLs, Windows installer
packages, or ISO images to this repository. Only original source code and
documentation that can be distributed under GPL-3.0 belong here.

## Security

Please use GitHub's private vulnerability reporting for security issues. Do
not post printer serial numbers, full USB captures with personal data, or
administrator passwords in public issues.
