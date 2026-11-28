## Summary

Describe the change and why it is needed.

## Hardware / OS tested

- Printer model:
- macOS version:
- Architecture:
- Connection (USB):

## Checks

- [ ] `make build` succeeds.
- [ ] `make test` passes.
- [ ] The filter still has no Homebrew dylibs (`otool -L`).
- [ ] I did not remove the MF3200 username `0x0007` field or the 4720×6768
      A4 geometry.
- [ ] I did not add Canon proprietary binaries or installer files.
- [ ] My contribution is licensed under GPL-3.0.
