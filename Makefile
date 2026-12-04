# Clawdbar — build, bundle, install, release.
#   make            build the .app into build/
#   make install    build + install to ~/Applications + register hooks
#   make uninstall  remove the app, hooks and Cursor shortcut
#   make release    signed (or ad-hoc) zip + SHA-256 in dist/
#   make lint       shellcheck the scripts (if installed)
#   make privacy    build, then prove no network/transcript/credential access
#   make icon       regenerate Resources/AppIcon.icns

APP      := Clawdbar
VERSION  := $(shell cat VERSION)
BUILD    := build
BUNDLE   := $(BUILD)/$(APP).app
BINARY   := $(BUILD)/$(APP)
DIST     := dist
SOURCES  := $(shell find Sources -name '*.swift')
TARGET   := macos12.0

# Code-signing identity. If this Mac has a Developer ID or Apple Development
# certificate (Xcode gives one free with any Apple ID), use it: the signature
# then stays the same across rebuilds, so the Accessibility approval sticks.
# Otherwise sign ad-hoc ("-"), and the installer clears the stale approval so
# macOS asks once, fresh, after each update.
SIGN_IDENTITY ?= $(or $(shell security find-identity -v -p codesigning 2>/dev/null | grep -m1 -oE '"(Developer ID Application|Apple Development): [^"]+"' | tr -d '"'),-)

.PHONY: all build bundle install uninstall release lint privacy icon mascots site clean

all: bundle

# Architectures. Local default = this Mac's. Releases are universal, because
# Touch Bar Macs are both Intel (2016–2020) and Apple silicon (M1/M2):
#   make release ARCHS="arm64 x86_64"     (needs full Xcode, as in CI)
ARCHS ?= $(shell uname -m)

build: $(SOURCES) Package.swift
	mkdir -p $(BUILD)
	for a in $(ARCHS); do \
	  swift build -c release --arch $$a --build-path $(BUILD)/swiftpm-$$a --product $(APP) || exit 1; \
	  cp "$$(swift build -c release --arch $$a --build-path $(BUILD)/swiftpm-$$a --show-bin-path)/$(APP)" $(BINARY)-$$a || exit 1; \
	done
	lipo -create $(foreach a,$(ARCHS),$(BINARY)-$(a)) -output $(BINARY)

bundle: build
	rm -rf $(BUNDLE)
	mkdir -p $(BUNDLE)/Contents/MacOS
	mkdir -p $(BUNDLE)/Contents/Resources
	cp Resources/Info.plist $(BUNDLE)/Contents/
	cp Resources/AppIcon.icns $(BUNDLE)/Contents/Resources/
	cp -R Resources/Sounds $(BUNDLE)/Contents/Resources/
	rsync -a --include='*/' --include='sprite.json' --exclude='*' mascots/ $(BUNDLE)/Contents/Resources/Mascots/
	cp $(BINARY) $(BUNDLE)/Contents/MacOS/
	codesign --force --options runtime --timestamp=none --sign "$(SIGN_IDENTITY)" $(BUNDLE)
	@echo "Built $(BUNDLE) ($(VERSION), signed: $(SIGN_IDENTITY))"

install: bundle
	./scripts/install.sh

uninstall:
	./scripts/uninstall.sh

# Release package: app + installer + hooks + example config, zipped with a checksum.
PKG := $(DIST)/$(APP)-$(VERSION)
release: bundle
	rm -rf $(PKG) $(PKG).zip $(PKG).zip.sha256
	mkdir -p $(PKG)/scripts $(PKG)/hooks $(PKG)/config
	cp -R $(BUNDLE) $(PKG)/
	cp scripts/install.sh scripts/uninstall.sh $(PKG)/scripts/
	cp hooks/clawdbar-relay.sh $(PKG)/hooks/
	mkdir -p $(PKG)/skills && cp -R skills/clawdbar-mascot $(PKG)/skills/
	cp config/config.example.json $(PKG)/config/
	cp VERSION LICENSE NOTICE README.md CHANGELOG.md $(PKG)/
	cd $(DIST) && ditto -c -k --norsrc --noextattr --keepParent $(APP)-$(VERSION) $(APP)-$(VERSION).zip
	cd $(DIST) && shasum -a 256 $(APP)-$(VERSION).zip > $(APP)-$(VERSION).zip.sha256
	@echo "Release package: $(PKG).zip — sign + notarize before publishing (CONTRIBUTING.md)."

lint:
	@command -v shellcheck >/dev/null && shellcheck scripts/*.sh hooks/*.sh || echo "shellcheck not installed — skipping"

# Regenerates Resources/AppIcon.icns from scripts/make-icon.swift.
icon:
	mkdir -p $(BUILD)
	swiftc -parse-as-library -swift-version 5 scripts/make-icon.swift $(filter-out Sources/Clawdbar/App/main.swift,$(SOURCES)) -o $(BUILD)/make-icon
	$(BUILD)/make-icon $(BUILD)/AppIcon.iconset
	iconutil -c icns $(BUILD)/AppIcon.iconset -o Resources/AppIcon.icns

# The website. Source: docs/page.html. Generated (git-ignored, built by the
# Pages workflow): docs/index.html, docs/sprites.js (frames exported from the
# app's own drawing code), docs/sounds/, docs/icon.png.
site:
	mkdir -p $(BUILD) docs/sounds
	swiftc -parse-as-library -swift-version 5 scripts/export-sprites.swift $(filter-out Sources/Clawdbar/App/main.swift,$(SOURCES)) -o $(BUILD)/export-sprites
	$(BUILD)/export-sprites docs/sprites.js mascots/*/sprite.json
	cp Resources/Sounds/*.wav docs/sounds/
	iconutil -c iconset Resources/AppIcon.icns -o $(BUILD)/site-icon.iconset
	cp $(BUILD)/site-icon.iconset/icon_128x128@2x.png docs/icon.png
	{ printf '<!doctype html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">\n<link rel="icon" href="icon.png">\n</head>\n<body>\n'; cat docs/page.html; printf '\n</body>\n</html>\n'; } > docs/index.html
	{ printf '<!doctype html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">\n<link rel="icon" href="icon.png">\n</head>\n<body>\n'; cat docs/mascots-page.html; printf '\n</body>\n</html>\n'; } > docs/mascots.html
	python3 scripts/make-changelog.py CHANGELOG.md docs/changelog-page.html > $(BUILD)/changelog-body.html
	{ printf '<!doctype html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">\n<link rel="icon" href="icon.png">\n</head>\n<body>\n'; cat $(BUILD)/changelog-body.html; printf '\n</body>\n</html>\n'; } > docs/changelog.html
	@echo "Site ready: open docs/index.html"

# Validates every community mascot in mascots/.
mascots:
	python3 scripts/check-mascot.py mascots/*/sprite.json

privacy: bundle
	./scripts/privacy-check.sh

clean:
	rm -rf .build $(BUILD) $(DIST)
