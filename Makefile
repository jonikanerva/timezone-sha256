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
APP := $(DERIVED_DATA)/Build/Products/Debug/Timezone.app
APP_ENTITLEMENTS := build/entitlements
ALLOWED_ENTITLEMENT := com.apple.security.app-sandbox
IGNORED_ENTITLEMENT := com.apple.security.get-task-allow
TEST_RESULTS := build/TestResults.xcresult
TEST_SUMMARY := build/test-summary.json
SWIFT_SOURCES := timezone Packages scripts
# Release inputs. Give them on the command line or in the environment, never
# in a committed file: make release TEAM_ID=<team identifier>
TEAM_ID ?=
NOTARY_PROFILE ?= timezone-notary
RELEASE_ENV := XCODE_VERSION='$(XCODE_VERSION)' XCODE_BUILD='$(XCODE_BUILD)'
# make install copies the app here: make install INSTALL_DIR=<folder>
INSTALL_DIR ?= /Applications
APP_NAME := $(notdir $(APP))

NICE := nice -n 19
SWIFT_FORMAT := xcrun swift-format
GITLEAKS := mise x gitleaks@$(GITLEAKS_VERSION) -- gitleaks
XCODEBUILD := $(NICE) xcodebuild -project $(PROJECT) -scheme $(SCHEME) \
	-destination '$(DESTINATION)' -derivedDataPath $(DERIVED_DATA)
STRICT_SETTINGS := SWIFT_TREAT_WARNINGS_AS_ERRORS=YES GCC_TREAT_WARNINGS_AS_ERRORS=YES

.PHONY: setup format lint build test light test-all gitleaks entitlements release release-dry-run install

# GNU Make 3.81 (the macOS default) ignores .SHELLFLAGS. For this reason, the
# test and entitlements recipes start with "set -euo pipefail". Targets run
# one at a time, in the order of their prerequisites.
.NOTPARALLEL:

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

# Fails when the test run has zero tests or no passed test.
test:
	rm -rf $(TEST_RESULTS)
	$(XCODEBUILD) $(STRICT_SETTINGS) -resultBundlePath $(TEST_RESULTS) test
	@set -euo pipefail; \
	xcrun xcresulttool get test-results summary --path $(TEST_RESULTS) --compact > $(TEST_SUMMARY); \
	total="$$(plutil -extract totalTestCount raw -o - $(TEST_SUMMARY))"; \
	passed="$$(plutil -extract passedTests raw -o - $(TEST_SUMMARY))"; \
	result="$$(plutil -extract result raw -o - $(TEST_SUMMARY))"; \
	if [[ "$$result" != Passed || "$$total" -lt 1 || "$$passed" -lt 1 ]]; then \
		echo "error: the test run must pass at least one test, found: $$result, $$total tests, $$passed passed" >&2; \
		exit 1; \
	fi; \
	echo "test: $$result, $$total tests, $$passed passed"

light: lint
	cd $(PACKAGE) && $(NICE) swift test --scratch-path $(PACKAGE_SCRATCH)

gitleaks:
	$(GITLEAKS) git --redact --no-banner .

# Checks the source entitlements file and the signed app from make build.
# The signed app must hold exactly one entitlement with a true value: the app
# sandbox. Xcode adds get-task-allow to Debug builds, so the check ignores it.
# Run this check after make build and before make test, because the test
# build adds temporary keys to the Debug app.
entitlements:
	@set -euo pipefail; \
	expected='{"$(ALLOWED_ENTITLEMENT)":true}'; \
	actual="$$(plutil -convert json -o - $(ENTITLEMENTS))"; \
	if [[ "$$actual" != "$$expected" ]]; then \
		echo "error: $(ENTITLEMENTS) must hold only the app sandbox key, found: $$actual" >&2; \
		exit 1; \
	fi
	@set -euo pipefail; \
	if [[ ! -d "$(APP)" ]]; then \
		echo "error: $(APP) is missing; fix: run make build" >&2; \
		exit 1; \
	fi; \
	mkdir -p $(APP_ENTITLEMENTS); \
	if ! codesign -d --entitlements - --xml "$(APP)" > $(APP_ENTITLEMENTS)/signed.plist 2> $(APP_ENTITLEMENTS)/codesign.log; then \
		cat $(APP_ENTITLEMENTS)/codesign.log >&2; \
		echo "error: cannot read the entitlements of $(APP)" >&2; \
		exit 1; \
	fi; \
	json="$$(plutil -convert json -o - $(APP_ENTITLEMENTS)/signed.plist)"; \
	plutil -create xml1 $(APP_ENTITLEMENTS)/wrapped.plist; \
	plutil -insert e -json "$$json" $(APP_ENTITLEMENTS)/wrapped.plist; \
	keys="$$(plutil -extract e raw -o - $(APP_ENTITLEMENTS)/wrapped.plist)"; \
	found=""; \
	while IFS= read -r key; do \
		if [[ -z "$$key" || "$$key" == "$(IGNORED_ENTITLEMENT)" ]]; then continue; fi; \
		path="e.$${key//./\\.}"; \
		type="$$(plutil -type "$$path" $(APP_ENTITLEMENTS)/wrapped.plist)"; \
		if [[ "$$type" != bool ]]; then continue; fi; \
		value="$$(plutil -extract "$$path" raw -o - $(APP_ENTITLEMENTS)/wrapped.plist)"; \
		if [[ "$$value" == true ]]; then found="$$found$$key "; fi; \
	done <<< "$$keys"; \
	if [[ "$$found" != "$(ALLOWED_ENTITLEMENT) " ]]; then \
		echo "error: $(APP) must hold only $(ALLOWED_ENTITLEMENT) as a true entitlement, found: $$found" >&2; \
		exit 1; \
	fi
	@echo "entitlements: $(ENTITLEMENTS) and the signed app hold only $(ALLOWED_ENTITLEMENT)"

test-all: lint build entitlements test gitleaks

# Signed, notarized, stapled package in build/release/. STACK.md §15.
# Does not tag, push, or publish.
release:
	@$(RELEASE_ENV) TEAM_ID='$(TEAM_ID)' NOTARY_PROFILE='$(NOTARY_PROFILE)' scripts/release.sh release

# The same build path with ad hoc signing and no notarization. The package is
# not distributable.
release-dry-run:
	@$(RELEASE_ENV) scripts/release.sh dry-run

# Builds the app with the dry-run release path and copies it to INSTALL_DIR.
# The app has an ad hoc signature and runs only on this Mac. STACK.md §15.
# The inputs reach the script through the environment, never in the recipe
# text, so that quotes, spaces, and "$" in a path stay unchanged. $(value)
# stops make from expanding the path. INSTALL_DIR itself is not exported,
# because make would expand it.
unexport INSTALL_DIR
install: export TIMEZONE_INSTALL_DIR := $(value INSTALL_DIR)
install: export TIMEZONE_APP_NAME := $(value APP_NAME)
install: export TIMEZONE_XCODE_VERSION := $(value XCODE_VERSION)
install: export TIMEZONE_XCODE_BUILD := $(value XCODE_BUILD)
install:
	@scripts/install.sh
