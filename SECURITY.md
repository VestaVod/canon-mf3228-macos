# Security policy

## Supported versions

Only the latest release of `canon-mf3200-macos` is supported with security
fixes.

## Reporting a vulnerability

Please use GitHub's **private vulnerability reporting** (Security → Report a
vulnerability) rather than a public issue.

Include:

- affected version/commit;
- macOS version and architecture;
- a minimal reproduction;
- impact and any suggested fix.

Do not include printer serial numbers, administrator passwords, or other
personal data in public reports.

## Scope

Relevant components:

- the CUPS filter `rastertocarps`;
- the installer and `.pkg` scripts;
- the optional IOKit USB backend and LaunchDaemon.

The driver installs a root-owned filter under `/Library/Printers` and a CUPS
queue. Review the scripts before running them with `sudo`.
