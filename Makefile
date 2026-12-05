# Clawdbar — build, bundle, install, release.
#   make            build the .app into build/
#   make install    build + install to ~/Applications + register hooks
#   make uninstall  remove the app, hooks and Cursor shortcut
#   make release    signed (or ad-hoc) zip + SHA-256 in dist/
#   make lint       shellcheck the scripts (if installed)
#   make privacy    build, then prove no network/transcript/credential access
#   make icon       regenerate Resources/AppIcon.icns
#   make scene-preview SCENE=duel [SEED=3] [ENDING="Clawd Max"] [WIDTH=450] [TICKS=90,380]   render a scene to PNG + GIF, no Touch Bar needed
#   make scene-videos [SCENE=duel] [ENDING="Clawd Max"] [SCALE=4]   every scene and ending (or one) as MP4 with sound in scene-videos/
#   make scene-post ISSUE=42 SCENE=duel [SEED=3] [DRY_RUN=1]   post that preview into the pitch issue
#   make mascot-preview SPRITE=mascots/sunny/sprite.json   render a mascot's moods to PNG + GIF
#   make mascot-request ISSUE=42   fetch a picture request (brief + images) for the mascot-request skill
#   make mascot-post ISSUE=42 [DRY_RUN=1]   check, render and post the drafts on the issue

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

.PHONY: all build bundle install uninstall release lint privacy icon mascots mascot-preview mascot-request mascot-post site scene-preview scene-videos scene-post clean

all: bundle

# Architectures. Local default = this Mac's. Releases are universal, because
# Touch Bar Macs are both Intel (2016–2020) and Apple silicon (M1/M2):
#   make release ARCHS="arm64 x86_64"     (needs full Xcode, as in CI)
ARCHS ?= $(shell uname -m)

build: $(SOURCES)
	mkdir -p $(BUILD)
	for a in $(ARCHS); do \
	  swiftc -O -swift-version 5 -target $$a-apple-$(TARGET) $(SOURCES) -o $(BINARY)-$$a || exit 1; \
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
# Pages workflow): docs/index.html, docs/mascots.html, docs/cutscenes.html (and docs/scenes.html,
# a redirect to it), docs/contribute.html, docs/changelog.html, docs/sprites.js (frames exported from the
# app's own drawing code), docs/sounds/, docs/icon.png.
site:
	mkdir -p $(BUILD) docs/sounds
	swiftc -parse-as-library -swift-version 5 scripts/export-sprites.swift $(filter-out Sources/Clawdbar/App/main.swift,$(SOURCES)) -o $(BUILD)/export-sprites
	$(BUILD)/export-sprites docs/sprites.js mascots/*/sprite.json
	cp Resources/Sounds/*.wav docs/sounds/
	cp Resources/Sounds/*.mp3 docs/sounds/ 2>/dev/null || true   # the music, and any recorded cue
	# Scene data as a script too, for the site opened from disk (file://).
	python3 -c 'import glob,json,os; d={os.path.basename(p)[:-5]: json.load(open(p)) for p in sorted(glob.glob("docs/scenes/*.json"))}; open("docs/scenes/meta.js","w").write("window.CLAWDBAR_SCENE_META = " + json.dumps(d, separators=(",", ":")) + ";\n")'
	iconutil -c iconset Resources/AppIcon.icns -o $(BUILD)/site-icon.iconset
	cp $(BUILD)/site-icon.iconset/icon_128x128@2x.png docs/icon.png
	python3 scripts/wrap-page.py docs/page.html > docs/index.html
	python3 scripts/wrap-page.py docs/mascots-page.html > docs/mascots.html
	python3 scripts/wrap-page.py docs/cutscenes-page.html > docs/cutscenes.html
	python3 scripts/wrap-page.py docs/contribute-page.html > docs/contribute.html
	python3 scripts/wrap-page.py docs/special-mentions-page.html > docs/special-mentions.html
	python3 scripts/wrap-page.py docs/contact-page.html > docs/contact.html
	python3 scripts/wrap-page.py docs/dmca-page.html > docs/dmca.html
	python3 scripts/wrap-page.py docs/blog-page.html > docs/blog.html
	python3 scripts/wrap-page.py docs/blog-claude-code-on-the-touch-bar-page.html > docs/blog-claude-code-on-the-touch-bar.html
	python3 scripts/wrap-page.py docs/404-page.html > docs/404.html   # GitHub Pages serves it for any missing page
	python3 scripts/make-changelog.py CHANGELOG.md docs/changelog-page.html > $(BUILD)/changelog-body.html
	python3 scripts/wrap-page.py $(BUILD)/changelog-body.html > docs/changelog.html
	# The page's old address (before scenes were called cutscenes) forwards to the new one.
	printf '%s\n' '<!doctype html>' '<html lang="en"><head><meta charset="utf-8"><title>Clawdbar Cutscenes</title>' '<meta name="robots" content="noindex">' '<link rel="canonical" href="https://thedeviser.github.io/clawdbar/cutscenes.html">' '<meta http-equiv="refresh" content="0; url=cutscenes.html">' '<script>location.replace("cutscenes.html" + location.hash)</script></head>' '<body><p>Scenes are now <a href="cutscenes.html">Cutscenes</a>.</p></body></html>' > docs/scenes.html
	@echo "Site ready: open docs/index.html"

# A scene without a Touch Bar: key frames (PNG) and the whole 30 s (GIF) in
# build/scene-preview/, drawn by the app's own code. SEED picks the ending.
scene-preview:
	@test -n "$(SCENE)" || { echo "usage: make scene-preview SCENE=<id> [SEED=n]"; exit 2; }
	mkdir -p $(BUILD)/scene-preview
	swiftc -parse-as-library -swift-version 5 scripts/preview-scene.swift $(filter-out Sources/Clawdbar/App/main.swift,$(SOURCES)) -o $(BUILD)/preview-scene
	ENDING="$(ENDING)" WIDTH="$(WIDTH)" TICKS="$(TICKS)" $(BUILD)/preview-scene $(SCENE) $(BUILD)/scene-preview $(SEED)
	@[ -n "$$CI" ] || open $(BUILD)/scene-preview/$(SCENE).gif

# Every scene in every ending (or just SCENE=<id>, and ENDING="<name>") as an MP4 with its sound
# effects, stage only (440 x 30 pt at SCALE x, default 4): scene-videos/<id>-<ending>.mp4.
SCALE ?= 4
scene-videos:
	mkdir -p $(BUILD) scene-videos
	swiftc -parse-as-library -swift-version 5 scripts/record-scenes.swift $(filter-out Sources/Clawdbar/App/main.swift,$(SOURCES)) -o $(BUILD)/record-scenes
	$(BUILD)/record-scenes scene-videos Resources/Sounds "$(SCENE)" $(SCALE) "$(ENDING)"

# Renders a scene and posts the GIF into its pitch issue (via the
# scene-previews branch; see the script). DRY_RUN=1 prints instead of posting.
scene-post:
	@test -n "$(ISSUE)" -a -n "$(SCENE)" || { echo "usage: make scene-post ISSUE=<n> SCENE=<id> [SEED=n] [DRY_RUN=1]"; exit 2; }
	SEED="$(SEED)" ./scripts/post-scene-preview.sh "$(ISSUE)" "$(SCENE)"

# Validates every community mascot in mascots/.
mascots:
	python3 scripts/check-mascot.py mascots/*/sprite.json

# Every mood of one or more sprite files (SPRITE="a.json b.json") as PNG + GIF
# in build/mascot-preview/, drawn by the app's own code. OUT=dir to change it.
OUT ?= $(BUILD)/mascot-preview
mascot-preview:
	@test -n "$(SPRITE)" || { echo "usage: make mascot-preview SPRITE=mascots/<id>/sprite.json"; exit 2; }
	mkdir -p $(BUILD)
	swiftc -parse-as-library -swift-version 5 scripts/preview-mascot.swift $(filter-out Sources/Clawdbar/App/main.swift,$(SOURCES)) -o $(BUILD)/preview-mascot
	$(BUILD)/preview-mascot "$(OUT)" $(SPRITE)

# Picture requests (New mascot issues), drawn locally by the maintainer:
# fetch the brief and reference images into build/mascot-request/<n>/, draw
# with the mascot-request skill, then post the drafts on the issue.
mascot-request:
	@test -n "$(ISSUE)" || { echo "usage: make mascot-request ISSUE=<n>"; exit 2; }
	python3 scripts/mascot-request.py fetch "$(ISSUE)" $(BUILD)/mascot-request/$(ISSUE)
	mkdir -p $(BUILD)/mascot-request/$(ISSUE)/variants

mascot-post:
	@test -n "$(ISSUE)" || { echo "usage: make mascot-post ISSUE=<n> [DRY_RUN=1]"; exit 2; }
	DRY_RUN="$(DRY_RUN)" ./scripts/post-mascot-preview.sh "$(ISSUE)"

privacy: bundle
	./scripts/privacy-check.sh

clean:
	rm -rf .build $(BUILD) $(DIST)
