# KeyCounter — a macOS app built with xcodebuild.
#
# `make help` lists the targets.

APP           := KeyCounter
PROJECT       := $(APP).xcodeproj
SCHEME        := $(APP)
BUILD_DIR     := build
DMG           := $(APP).dmg
SIGN_IDENTITY := KeyCounter Self-Signed

DEBUG_APP   := $(BUILD_DIR)/Debug/$(APP).app
RELEASE_APP := $(BUILD_DIR)/Release/$(APP).app

XCODEBUILD := xcodebuild -project $(PROJECT) -scheme $(SCHEME) SYMROOT=$(BUILD_DIR)

# Builds one configuration, signing with the persistent self-signed identity
# when it exists. Ad-hoc signatures change every build, which makes macOS
# forget the Accessibility grant.
#
# Note the absence of -v: a self-signed certificate is by definition untrusted
# (CSSMERR_TP_NOT_TRUSTED), so `find-identity -v` would never list it even
# though codesign signs with it perfectly well.
define xcbuild
	identity="-"; \
	if security find-identity -p codesigning 2>/dev/null | grep -qF "$(SIGN_IDENTITY)"; then \
		identity="$(SIGN_IDENTITY)"; \
	else \
		echo "note: '$(SIGN_IDENTITY)' not in the keychain — signing ad-hoc."; \
		echo "      run 'make signing-identity' once to keep Accessibility permission across rebuilds."; \
	fi; \
	$(XCODEBUILD) -configuration $(1) CODE_SIGN_IDENTITY="$$identity" build
endef

.DEFAULT_GOAL := debug
.PHONY: debug release run install dmg clean icon signing-identity xcode help

## debug: build the Debug configuration (default)
debug:
	@$(call xcbuild,Debug)
	@echo "→ $(DEBUG_APP)"

## release: build the optimised, signed Release configuration
release:
	@$(call xcbuild,Release)
	@echo "→ $(RELEASE_APP)"

## run: build Debug and launch it, replacing any running instance
run: debug
	@if pgrep -x $(APP) >/dev/null; then \
		echo "quitting the running instance so it flushes its counters..."; \
		osascript -e 'quit app "$(APP)"' 2>/dev/null || pkill -x $(APP); \
		sleep 1; \
	fi
	open $(DEBUG_APP)

## install: build Release and copy it to /Applications
install: release
	rm -rf "/Applications/$(APP).app"
	ditto "$(RELEASE_APP)" "/Applications/$(APP).app"
	@echo "installed /Applications/$(APP).app"
	@echo "note: macOS may ask for Accessibility permission again for the new copy."

## dmg: build Release and wrap it into KeyCounter.dmg
dmg: release
	Scripts/make_dmg.sh "$(RELEASE_APP)" "$(DMG)"

## clean: remove build products and the DMG
clean:
	@$(XCODEBUILD) clean >/dev/null 2>&1 || true
	rm -rf $(BUILD_DIR) $(DMG)

## icon: regenerate the app icon into Resources/Assets.xcassets (needs ImageMagick)
icon:
	Scripts/generate_icon.sh

## signing-identity: create the persistent self-signed code-signing identity (once)
signing-identity:
	Scripts/setup_signing.sh

## xcode: open the project in Xcode
xcode:
	open $(PROJECT)

## help: list these targets
help:
	@grep -E '^## ' $(MAKEFILE_LIST) | sed 's/^## /  /'
