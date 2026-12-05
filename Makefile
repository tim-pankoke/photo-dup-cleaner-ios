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
# How many simulators make e2e runs the UI tests on at once: xcodebuild clones
# $(DEVICE) that many times and gives each clone a share of the test classes.
# WORKERS=1, and every run with ONLY, tests on $(DEVICE) itself.
WORKERS ?= 4
# REUSE=1 hands over the screenshots of the last full run in $(BUILD_DIR) that
# passed, in place of running the UI tests, where it tested HEAD and the
# worktree has no change since (last-full-run.sh). It never applies with ONLY.
REUSE ?=
LAST_RUN := $(BUILD_DIR)/last-full-run

# How many clones of $(DEVICE) make e2e tests on: none with ONLY or WORKERS=1.
CLONES := $(if $(or $(ONLY),$(filter 1,$(WORKERS))),,$(WORKERS))
PARALLEL := $(if $(CLONES),-parallel-testing-enabled YES -parallel-testing-worker-count $(CLONES),-parallel-testing-enabled NO)

XCODEBUILD := xcodebuild -quiet -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED_DATA)

.PHONY: build check check-app check-changes check-core check-format check-no-network check-scripts check-xcode deps e2e fmt run

## check: the format lint, the no-network check, the check on changes, the package's unit tests, the app's build with warnings as errors, and the *_test.sh in .github/scripts/
check: check-format check-no-network check-changes check-core check-app check-scripts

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
check-changes: deps
	bash .github/scripts/check-changes.sh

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

## e2e: the UI tests on clones of the simulator $(DEVICE); their screenshots in artifacts/e2e/
# It builds the app and its UI tests for the device first, then runs the tests
# on that build. A full run tests on $(WORKERS) clones of the device at once,
# which xcodebuild makes, boots, waits for and removes: 93 tests took 18 minutes
# so, against 56 on the device alone. A run on the device itself, with ONLY or
# WORKERS=1, boots it after the build and waits until the boot has finished: a
# simulator just booted keeps the machine busy for minutes, which slowed a build
# after the boot on CI's runner, and a device that xcodebuild boots itself can
# still be starting up when the first test launches the app (boot-simulator.sh).
# The screenshots are exported after a failed run too, as far as it took them.
# A full run that passed is kept for REUSE (last-full-run.sh).
e2e: deps check-xcode
	@if [ -n '$(REUSE)' ] && [ -z '$(ONLY)' ] && \
	  bash .github/scripts/last-full-run.sh reuse $(LAST_RUN) '$(SCREENSHOTS)'; then exit 0; fi; \
	rm -rf '$(SCREENSHOTS)' $(RESULT) $(if $(ONLY),,$(LAST_RUN)); \
	commit=$$(bash .github/scripts/last-full-run.sh commit); \
	device=$$(bash .github/scripts/boot-simulator.sh --find '$(DEVICE)') || exit 1; \
	destination="platform=iOS Simulator,id=$$device"; \
	status=0; \
	$(XCODEBUILD) -destination "$$destination" build-for-testing || status=$$?; \
	if [ $$status -eq 0 ]; then \
	  $(if $(CLONES),,bash .github/scripts/boot-simulator.sh '$(DEVICE)' >/dev/null || exit 1;) \
	  $(XCODEBUILD) -destination "$$destination" -resultBundlePath $(RESULT) \
	    -retry-tests-on-failure -test-iterations 2 $(PARALLEL) \
	    $(if $(ONLY),-only-testing:$(ONLY)) test-without-building || status=$$?; \
	fi; \
	bash .github/scripts/export-screenshots.sh $(RESULT) '$(SCREENSHOTS)' || exit 1; \
	bash .github/scripts/retried-tests.sh $(RESULT); \
	if [ $$status -eq 0 ] && [ -z '$(ONLY)' ] && [ -n "$$commit" ]; then \
	  bash .github/scripts/last-full-run.sh keep $(LAST_RUN) "$$commit" '$(SCREENSHOTS)' $(RESULT); \
	fi; \
	exit $$status

## fmt: format every Swift file
fmt: deps
	swift format format --in-place --recursive --parallel App Core
