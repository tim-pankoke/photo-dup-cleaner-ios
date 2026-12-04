# Targets are documented in CLAUDE.md (Commands).

PROJECT := App/PhotoDupCleaner.xcodeproj
SCHEME := PhotoDupCleaner
# The one simulator the UI tests and make run run on, at the newest iOS it is
# installed with. It exists on this machine and on CI's runner image.
DEVICE ?= iPhone 17
# xcodebuild's builds and result bundles. Two runs must not share them: one in
# another worktree has its own, and a second run at the same time in the same
# worktree sets its own.
BUILD_DIR ?= .build
DERIVED_DATA := $(BUILD_DIR)/DerivedData
RESULT := $(BUILD_DIR)/e2e.xcresult
# Where make e2e puts the screenshots the UI tests take.
SCREENSHOTS ?= artifacts/e2e
# ONLY=<target>/<class>[/<method>] runs only those UI tests.
ONLY ?=

XCODEBUILD := xcodebuild -quiet -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED_DATA)

.PHONY: build check check-app check-core check-format check-no-network check-read-only check-scripts check-xcode deps e2e fmt run

## check: the format lint, the no-network check, the check on changes, the package's unit tests, the app's build with warnings as errors, and the *_test.sh in .github/scripts/
check: check-format check-no-network check-read-only check-core check-app check-scripts

# deps switches on the git hooks in .githooks/. Every target that an agent
# runs before it commits depends on it.
deps:
	bash .github/scripts/install-hooks.sh

# The Xcode that builds is the one .xcode-version pins, here and in CI.
check-xcode:
	@bash .github/scripts/check-xcode.sh

check-format: deps
	swift format lint --strict --recursive --parallel App Core

# The Swift code of App/ and Core/ opens no network connection of its own
# (CLAUDE.md, Conventions).
check-no-network: deps
	bash .github/scripts/check-no-network.sh

# The check on changes: the Swift code of App/ and Core/ changes nothing in
# the photo library, outside builds for the simulator, but for the one
# deletion request in the PhotoKit adapter (CLAUDE.md, Conventions).
check-read-only: deps
	bash .github/scripts/check-read-only.sh

# The package's tests in debug, then in release, which has no Stand-ins and
# ignores the launch arguments (ReleaseBuildTests.swift).
check-core: deps check-xcode
	swift test --package-path Core
	swift test -c release --package-path Core

# Builds the app and its UI tests for the simulator, without running them, so
# it needs no simulator device.
check-app: deps check-xcode
	$(XCODEBUILD) -destination 'generic/platform=iOS Simulator' build-for-testing

check-scripts: deps
	@for test in .github/scripts/*_test.sh; do echo "bash $$test"; bash "$$test" || exit 1; done

## build: build the app for the simulator
build: deps check-xcode
	$(XCODEBUILD) -destination 'generic/platform=iOS Simulator' build

## run: build the app, and install and launch it on the simulator $(DEVICE)
# It runs the app on the device make e2e tests on (boot-simulator.sh).
run: build
	device=$$(bash .github/scripts/boot-simulator.sh '$(DEVICE)') && \
	xcrun simctl install "$$device" $(DERIVED_DATA)/Build/Products/Debug-iphonesimulator/PhotoDupCleaner.app && \
	xcrun simctl launch "$$device" de.tim-pankoke.PhotoDupCleaner

## e2e: the UI tests on the simulator $(DEVICE); their screenshots in artifacts/e2e/
# It builds the app and its UI tests for the device first, then boots the
# device, and runs the tests on that build once the boot has finished. A
# simulator just booted keeps the machine busy for minutes, which slowed a
# build after the boot on CI's runner. A device that xcodebuild boots itself can
# still be starting up when the first test launches the app (boot-simulator.sh).
# The screenshots are exported after a failed run too, as far as it took them.
e2e: deps check-xcode
	rm -rf '$(SCREENSHOTS)' $(RESULT)
	@device=$$(bash .github/scripts/boot-simulator.sh --find '$(DEVICE)') || exit 1; \
	destination="platform=iOS Simulator,id=$$device"; \
	status=0; \
	$(XCODEBUILD) -destination "$$destination" build-for-testing || status=$$?; \
	if [ $$status -eq 0 ]; then \
	  bash .github/scripts/boot-simulator.sh '$(DEVICE)' >/dev/null || exit 1; \
	  $(XCODEBUILD) -destination "$$destination" -resultBundlePath $(RESULT) \
	    -retry-tests-on-failure -test-iterations 2 \
	    $(if $(ONLY),-only-testing:$(ONLY)) test-without-building || status=$$?; \
	fi; \
	bash .github/scripts/export-screenshots.sh $(RESULT) '$(SCREENSHOTS)' || exit 1; \
	bash .github/scripts/retried-tests.sh $(RESULT); \
	exit $$status

## fmt: format every Swift file
fmt: deps
	swift format format --in-place --recursive --parallel App Core
