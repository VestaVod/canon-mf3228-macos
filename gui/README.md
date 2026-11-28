# MF3228 Scan.app — GUI front-end

A small native macOS window for the flatbed scanner. It is a thin wrapper
around [`../scan/mf3200scan`](../scan/mf3200scan): the same patched SANE build,
the same timeout handling, no separate scanning code.

The app is written in AppKit and built with `swiftc`, so **no Xcode project is
required** — only the Command Line Tools.

## Requirements

1. A working printed setup is not required, but scanning needs:
   ```sh
   ./scan/build-sane.sh     # once, from the repository root
   ```
2. The printer is connected by USB and put into **Scan** mode from its panel.

## Build and run

From the repository root:

```sh
./gui/build.sh
open "dist/MF3228 Scan.app"
```

`gui/build.sh` compiles the binary, assembles the `.app` bundle, copies the
version from `VERSION` and ad-hoc signs it. The app appears in `dist/`
(gitignored). `make gui` does the same.

The app looks for the project folder by walking up from its own location
(`dist/` is inside the repository), so it works out of the box in a checkout.
If you move the app elsewhere, use **MF3228 Scan → Choose Project Folder…** and
select the repository folder once; the path is remembered.

## Usage

1. Put the page on the scanner glass.
2. Press **Scan** on the printer panel.
3. Choose mode, resolution and format.
4. Click **Scan**.

The result is saved to the selected folder (Desktop by default) and opened in
Preview unless you uncheck **Open after scanning**. **Cancel** stops a scan in
progress and removes the partial file. **Show in Finder** reveals the last
result.

Warnings are shown as alerts with a short hint (press Scan again, power-cycle
the printer, build SANE, check USB).

## Headless modes

The app binary can also be used without the UI:

```sh
"dist/MF3228 Scan.app/Contents/MacOS/MF3228Scan" --check
"dist/MF3228 Scan.app/Contents/MacOS/MF3228Scan" --scan \
    --mode Gray --dpi 300 --format pdf --output /tmp/page.pdf
```

`--check` prints the detected project folder and whether the patched SANE
build is present. `--scan` runs exactly the same code path as the Scan button.

## Limitations

- This is **not** an Image Capture (ICA) driver: the scanner does not appear in
  Image Capture, Preview's “Import from Scanner” or TWAIN applications.
- The app is unsigned (ad-hoc). If you copy it to another Mac, Gatekeeper may
  require right-click → **Open** the first time.
- The repository folder must remain available; the app does not bundle SANE.
