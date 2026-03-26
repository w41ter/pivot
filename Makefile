SHELL := /bin/zsh

PROJECT := WindowSwitcher.xcodeproj
SCHEME := WindowSwitcher
CONFIGURATION ?= Debug
DERIVED_DATA := build/DerivedData
APP_NAME := WindowSwitcher.app
APP_PATH := $(DERIVED_DATA)/Build/Products/$(CONFIGURATION)/$(APP_NAME)
INFO_PLIST := WindowSwitcher/Resources/Info.plist
PBXPROJ := $(PROJECT)/project.pbxproj
SWIFT_SOURCES := $(shell find WindowSwitcher -name '*.swift' | sort)
MODULE_CACHE := /tmp/window-switcher-module-cache

.PHONY: help env open build run clean lint plist-lint project-lint typecheck format format-check require-full-xcode

help:
	@printf "Available targets:\n"
	@printf "  make help          Show this help text\n"
	@printf "  make env           Print toolchain and project paths\n"
	@printf "  make open          Open the Xcode project\n"
	@printf "  make build         Build the macOS app with xcodebuild\n"
	@printf "  make run           Build and open the built app bundle\n"
	@printf "  make clean         Remove local build artifacts\n"
	@printf "  make lint          Run plist and project lint checks\n"
	@printf "  make plist-lint    Validate Info.plist\n"
	@printf "  make project-lint  Validate project.pbxproj\n"
	@printf "  make typecheck     Typecheck Swift sources with swiftc\n"
	@printf "  make format        Format Swift files if swift-format or swiftformat is installed\n"
	@printf "  make format-check  Verify a formatter is installed\n"

env:
	@printf "project: %s\n" "$(PROJECT)"
	@printf "scheme: %s\n" "$(SCHEME)"
	@printf "configuration: %s\n" "$(CONFIGURATION)"
	@printf "developer dir: %s\n" "$$(xcode-select -p 2>/dev/null || printf 'not set')"
	@printf "swift: %s\n" "$$(swift --version 2>/dev/null | head -n 1 || printf 'not available')"
	@printf "xcodebuild: %s\n" "$$(xcodebuild -version 2>/dev/null | tr '\n' ' ' || printf 'full Xcode not selected')"

open:
	open $(PROJECT)

build: require-full-xcode
	xcodebuild \
		-project $(PROJECT) \
		-scheme $(SCHEME) \
		-configuration $(CONFIGURATION) \
		-derivedDataPath $(DERIVED_DATA) \
		build

run: build
	open $(APP_PATH)

clean:
	rm -rf build

lint: plist-lint project-lint

plist-lint:
	plutil -lint $(INFO_PLIST)

project-lint:
	plutil -lint $(PBXPROJ)

typecheck:
	@mkdir -p $(MODULE_CACHE)
	swiftc -module-cache-path $(MODULE_CACHE) -typecheck $(SWIFT_SOURCES)

format:
	@if command -v swift-format >/dev/null 2>&1; then \
		swift-format format --in-place $(SWIFT_SOURCES); \
	elif command -v swiftformat >/dev/null 2>&1; then \
		swiftformat $(SWIFT_SOURCES); \
	else \
		printf "No Swift formatter found. Install 'swift-format' or 'swiftformat'.\n" >&2; \
		exit 1; \
	fi

format-check:
	@if command -v swift-format >/dev/null 2>&1; then \
		printf "swift-format: %s\n" "$$(command -v swift-format)"; \
	elif command -v swiftformat >/dev/null 2>&1; then \
		printf "swiftformat: %s\n" "$$(command -v swiftformat)"; \
	else \
		printf "No Swift formatter found. Install 'swift-format' or 'swiftformat'.\n" >&2; \
		exit 1; \
	fi

require-full-xcode:
	@if xcodebuild -version >/dev/null 2>&1; then \
		true; \
	else \
		printf "xcodebuild is present but full Xcode is not selected.\n" >&2; \
		printf "Install Xcode and run: sudo xcode-select -s /Applications/Xcode.app\n" >&2; \
		exit 1; \
	fi
