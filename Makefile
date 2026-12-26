# Canon MF3200 Series (CARPS) native macOS driver
# SPDX-License-Identifier: GPL-3.0-only

SHELL := /bin/bash

VERSION        := $(shell cat VERSION 2>/dev/null || echo 0.0.0)
BREW_PREFIX    := $(shell brew --prefix 2>/dev/null || echo /opt/homebrew)
SDK            := $(shell xcrun --show-sdk-path)

INSTALL_DIR    ?= /Library/Printers/CARPS
BACKEND_DIR    ?= /usr/libexec/cups/backend
PLIST_DIR      ?= /Library/LaunchDaemons
PRINTER_NAME   ?= Canon_MF3200
PPD_NAME       ?= mf3200.ppd
BACKEND_NAME   ?= mf3200usb
PLIST_NAME     ?= com.carps.mf3200usb.plist
STOCK_URI      ?= usb://Canon/MF3200%20Series

BUILD_DIR      := build
MACOS_DIR      := macos
TOOLS_DIR      := tools

# Homebrew static libraries (no dylibs inside the CUPS filter sandbox).
TIFF_LIB  = $(BREW_PREFIX)/opt/libtiff/lib/libtiff.a
ZSTD_LIB  = $(BREW_PREFIX)/opt/zstd/lib/libzstd.a
LZMA_LIB  = $(BREW_PREFIX)/opt/xz/lib/liblzma.a
JPEG_LIB  = $(BREW_PREFIX)/opt/jpeg-turbo/lib/libjpeg.a
WEBP_LIBS = $(wildcard $(BREW_PREFIX)/opt/webp/lib/libwebp.a $(BREW_PREFIX)/opt/webp/lib/libsharpyuv.a)

CFLAGS  = -Wall -Wextra -O2 -isysroot $(SDK) \
          -I$(BREW_PREFIX)/opt/libtiff/include \
          -I$(BREW_PREFIX)/opt/zstd/include \
          -I$(BREW_PREFIX)/opt/xz/include \
          -I$(BREW_PREFIX)/opt/jpeg-turbo/include
LDFLAGS = $(TIFF_LIB) $(ZSTD_LIB) $(LZMA_LIB) $(JPEG_LIB) $(WEBP_LIBS) \
          -lpthread -lz -lcupsimage -lcups

.PHONY: all build dirs filter backend tools ppd test print-test install install-iokit \
        uninstall probe status package clean help gui \
        scan-build scan scan-test

all: build

build: dirs filter backend tools ppd

dirs:
	mkdir -p $(BUILD_DIR) ppd

help:
	@echo "Canon MF3200 Series macOS driver $(VERSION)"
	@echo "Targets:"
	@echo "  make build         Build filter, optional USB backend, tools and PPD"
	@echo "  make install       Install filter+PPD and create the Canon_MF3200 queue"
	@echo "  make install-iokit Install optional persistent IOKit USB backend"
	@echo "  make test          CARPS encode/decode round-trip test"
	@echo "  make print-test    Print a small A4 test page"
	@echo "  make probe         Probe USB interfaces/endpoints and printer status"
	@echo "  make status        Show installed files and CUPS queue"
	@echo "  make uninstall     Remove queue, filter, PPD and optional daemon"
	@echo "  make package       Build an unsigned .pkg release artifact"
	@echo "  make scan-build    Build a private patched SANE (scanning, once)"
	@echo "  make scan          Scan to a PDF on the Desktop"
	@echo "  make scan-test     Check the patched SANE build (no hardware needed)"
	@echo "  make gui           Build \"MF3228 Scan.app\" (GUI)"
	@echo "  make clean         Remove build artifacts"

# ---- Filter ---------------------------------------------------------------

filter: $(BUILD_DIR)/rastertocarps

$(BUILD_DIR)/rastertocarps: rastertocarps.c carps.h | dirs
	clang $(CFLAGS) -D__APPLE__ -o $@ rastertocarps.c $(LDFLAGS)
	@if otool -L $@ | grep -qi homebrew; then \
		echo "ERROR: filter links against a Homebrew dylib"; \
		otool -L $@; exit 1; \
	else \
		echo "OK: no Homebrew dylibs"; \
	fi

# ---- Optional IOKit USB backend ------------------------------------------

backend: $(BUILD_DIR)/$(BACKEND_NAME)

$(BUILD_DIR)/$(BACKEND_NAME): $(MACOS_DIR)/$(BACKEND_NAME).c | dirs
	clang -O2 -Wall -Wextra -o $@ $< -framework IOKit -framework CoreFoundation

# ---- Debug/verification tools --------------------------------------------

tools: $(BUILD_DIR)/carps-decode

$(BUILD_DIR)/carps-decode: $(TOOLS_DIR)/carps-decode.c carps.h | dirs
	clang -O2 -Wall -Wextra -I. -o $@ $<

# ---- PPD ------------------------------------------------------------------

ppd: ppd/$(PPD_NAME)

ppd/$(PPD_NAME): carps.drv Makefile | dirs
	ppdc carps.drv
	sed -i '' 's|^\*cupsFilter: "application/vnd.cups-raster 100 rastertocarps"|*cupsFilter: "application/vnd.cups-raster 100 /Library/Printers/CARPS/rastertocarps"|' $@
	sed -i '' -E 's|^\*HWMargins:.*|*HWMargins: 14.3 15.44 14.3 14.4|' $@
	sed -i '' -E 's|^\*ImageableArea A4/A4:.*|*ImageableArea A4/A4: "14.3 15.44 580.7 827.6"|' $@
	sed -i '' 's|^\*DefaultPageSize: Letter|*DefaultPageSize: A4|' $@
	sed -i '' 's|^\*DefaultPageRegion: Letter|*DefaultPageRegion: A4|' $@
	sed -i '' 's|^\*DefaultImageableArea: Letter|*DefaultImageableArea: A4|' $@
	sed -i '' 's|^\*DefaultPaperDimension: Letter|*DefaultPaperDimension: A4|' $@
	@grep -q '^\*Compression: "G4"' $@
	@grep -q '^\*NewDocInfo: "1"' $@
	sed -i '' '/^\*cupsFilter: "application\/vnd.cups-raster/a\
*cupsFilter: "image/urf 100 /Library/Printers/CARPS/urftocarps"' $@
	@grep -q '^\*cupsFilter: "application/vnd.cups-raster 100 /Library/Printers/CARPS/rastertocarps"' $@
	@grep -q '^\*cupsFilter: "image/urf 100 /Library/Printers/CARPS/urftocarps"' $@
	@grep -q '^\*DefaultPageSize: A4' $@
	@echo "Generated $@ (4720x6768 A4 geometry, G4, new-style 0x6b header)"

# ---- Tests ----------------------------------------------------------------

test: build
	./tests/roundtrip.sh

print-test:
	echo "Canon MF3200 test $$(date)" | lp -d $(PRINTER_NAME) -o PageSize=A4 -o media=A4

# ---- Scanning -------------------------------------------------------------

scan-build:
	./scan/build-sane.sh

scan:
	./scan/mf3200scan

scan-test:
	./scan/test-scan.sh

# ---- GUI ------------------------------------------------------------------

gui:
	./gui/build.sh

# ---- Install --------------------------------------------------------------

install: build
	@echo "Installing filter and PPD to $(INSTALL_DIR) (sudo password may be required)..."
	sudo launchctl bootout system/com.carps.mf3200usb 2>/dev/null || true
	sudo mkdir -p $(INSTALL_DIR)
	sudo install -m 755 $(BUILD_DIR)/rastertocarps $(INSTALL_DIR)/rastertocarps
	sudo install -m 644 ppd/$(PPD_NAME) $(INSTALL_DIR)/$(PPD_NAME)
	sudo xattr -dr com.apple.quarantine $(INSTALL_DIR) 2>/dev/null || true
	@URI=$$(lpinfo -v 2>/dev/null | awk '/usb:\/\/Canon\/MF3200/{print $$2; exit}'); \
	if [ -z "$$URI" ]; then URI="$(STOCK_URI)"; fi; \
	echo "Setting up CUPS queue $(PRINTER_NAME) -> $$URI"; \
	sudo lpadmin -p $(PRINTER_NAME) -E -v "$$URI" -P $(INSTALL_DIR)/$(PPD_NAME) \
		-D "Canon MF3200 Series (CARPS)" -L "USB" 2>/dev/null || \
	sudo lpadmin -p $(PRINTER_NAME) -E -v "$$URI" -P $(INSTALL_DIR)/$(PPD_NAME); \
	sudo lpadmin -p $(PRINTER_NAME) -o PageSize=A4 -o media=A4; \
	echo "Installed. Print a test page with: make print-test"

install-iokit: build
	@echo "Installing filter, PPD and optional IOKit backend..."
	sudo mkdir -p $(INSTALL_DIR)
	sudo install -m 755 $(BUILD_DIR)/rastertocarps $(INSTALL_DIR)/rastertocarps
	sudo install -m 644 ppd/$(PPD_NAME) $(INSTALL_DIR)/$(PPD_NAME)
	sudo xattr -dr com.apple.quarantine $(INSTALL_DIR) 2>/dev/null || true
	sudo install -o root -g wheel -m 700 $(BUILD_DIR)/$(BACKEND_NAME) $(BACKEND_DIR)/$(BACKEND_NAME)
	sudo launchctl bootout system/com.carps.mf3200usb 2>/dev/null || true
	sudo install -o root -g wheel -m 644 $(MACOS_DIR)/$(PLIST_NAME) $(PLIST_DIR)/$(PLIST_NAME)
	sudo launchctl bootstrap system $(PLIST_DIR)/$(PLIST_NAME)
	sudo lpadmin -p $(PRINTER_NAME) -E -v "mf3200usb:/Canon/MF3200" \
		-P $(INSTALL_DIR)/$(PPD_NAME) -D "Canon MF3200 Series (CARPS)" -L "USB" 2>/dev/null || \
	sudo lpadmin -p $(PRINTER_NAME) -E -v "mf3200usb:/Canon/MF3200" -P $(INSTALL_DIR)/$(PPD_NAME)
	sudo lpadmin -p $(PRINTER_NAME) -o PageSize=A4 -o media=A4
	@echo "Installed (IOKit daemon). Queue: $(PRINTER_NAME) -> mf3200usb:/Canon/MF3200"

uninstall:
	@echo "Removing queue, files and optional daemon..."
	sudo launchctl bootout system/com.carps.mf3200usb 2>/dev/null || true
	sudo rm -f $(PLIST_DIR)/$(PLIST_NAME) /var/run/mf3200usb.sock
	sudo rm -f $(INSTALL_DIR)/rastertocarps $(INSTALL_DIR)/$(PPD_NAME)
	sudo rm -f $(BACKEND_DIR)/$(BACKEND_NAME)
	sudo lpadmin -x $(PRINTER_NAME) 2>/dev/null || true
	@echo "Uninstalled."

# ---- Diagnostics ----------------------------------------------------------

probe: build
	./$(BUILD_DIR)/$(BACKEND_NAME) probe

status:
	@echo "=== Build artifacts ==="
	@ls -la $(BUILD_DIR)/rastertocarps $(BUILD_DIR)/$(BACKEND_NAME) ppd/$(PPD_NAME) 2>/dev/null || echo "(not built)"
	@echo "=== Installed files ==="
	@ls -la $(INSTALL_DIR)/ 2>/dev/null || echo "(not installed)"
	@echo "=== CUPS queue ==="
	@lpstat -p $(PRINTER_NAME) 2>/dev/null || echo "(queue not found)"
	@lpoptions -p $(PRINTER_NAME) 2>/dev/null | tr ' ' '\n' | grep -iE 'device-uri|PageSize|media' || true
	@echo "=== USB device ==="
	@lpinfo -v 2>/dev/null | grep -i 'Canon/MF3200' || echo "(printer not found)"
	@echo "=== Filter dylibs ==="
	@otool -L $(INSTALL_DIR)/rastertocarps 2>/dev/null || otool -L $(BUILD_DIR)/rastertocarps 2>/dev/null

# ---- Packaging ------------------------------------------------------------

package:
	./scripts/build-pkg.sh

clean:
	rm -rf $(BUILD_DIR) dist tmp
	rm -f ppd/*.ppd decoded-*.g4 decoded-*.pbm
	@echo "Cleaned."
