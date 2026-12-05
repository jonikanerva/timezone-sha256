# Command-line entry points. STACK.md §3 describes each target.

SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := light

XCODE_VERSION := Xcode 27.2
XCODE_BUILD := Build version 27B52
GITLEAKS_VERSION := 8.30.1

PROJECT := timezone.xcodeproj
SCHEME := timezone
DESTINATION := platform=macOS
DERIVED_DATA := build/DerivedData
PACKAGE := Packages/TimezoneCore
PACKAGE_SCRATCH := $(CURDIR)/build/spm
ENTITLEMENTS := timezone/timezone.entitlements
SWIFT_SOURCES := timezone Packages

NICE := nice -n 19
SWIFT_FORMAT := xcrun swift-format
GITLEAKS := mise x gitleaks@$(GITLEAKS_VERSION) -- gitleaks
XCODEBUILD := $(NICE) xcodebuild -project $(PROJECT) -scheme $(SCHEME) \
	-destination '$(DESTINATION)' -derivedDataPath $(DERIVED_DATA)
STRICT_SETTINGS := SWIFT_TREAT_WARNINGS_AS_ERRORS=YES GCC_TREAT_WARNINGS_AS_ERRORS=YES

.PHONY: setup format lint build test light test-all gitleaks entitlements

setup:
	@actual="$$(xcodebuild -version)"; \
	if [[ "$$actual" != "$(XCODE_VERSION)"$$'\n'"$(XCODE_BUILD)" ]]; then \
		echo "error: need $(XCODE_VERSION) ($(XCODE_BUILD)), found: $$actual" >&2; \
		echo "fix: install that Xcode and run: sudo xcode-select -s /Applications/Xcode.app" >&2; \
		exit 1; \
	fi
	@$(SWIFT_FORMAT) --version >/dev/null
	@command -v mise >/dev/null || { echo "error: mise is missing; fix: brew install mise" >&2; exit 1; }
	@$(GITLEAKS) version >/dev/null
	@echo "setup: $(XCODE_VERSION) ($(XCODE_BUILD)), swift-format $$($(SWIFT_FORMAT) --version), gitleaks $(GITLEAKS_VERSION)"

format:
	$(SWIFT_FORMAT) format --in-place --recursive --parallel $(SWIFT_SOURCES)

lint:
	$(SWIFT_FORMAT) lint --strict --recursive --parallel $(SWIFT_SOURCES)

build:
	$(XCODEBUILD) $(STRICT_SETTINGS) build

test:
	$(XCODEBUILD) $(STRICT_SETTINGS) test

light: lint
	cd $(PACKAGE) && $(NICE) swift test --scratch-path $(PACKAGE_SCRATCH)

gitleaks:
	$(GITLEAKS) git --redact --no-banner .

entitlements:
	@expected='{"com.apple.security.app-sandbox":true}'; \
	actual="$$(plutil -convert json -o - $(ENTITLEMENTS))"; \
	if [[ "$$actual" != "$$expected" ]]; then \
		echo "error: $(ENTITLEMENTS) must hold only the app sandbox key, found: $$actual" >&2; \
		exit 1; \
	fi
	@echo "entitlements: only com.apple.security.app-sandbox"

test-all: lint build test gitleaks entitlements
