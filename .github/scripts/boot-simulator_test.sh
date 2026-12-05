#!/usr/bin/env bash
# Tests boot-simulator.sh against a fake xcrun that lists the simulators the
# test installed, and make e2e and make run against it and a fake xcodebuild.
# make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"
root=$(cd "$here/../.." && pwd)

# Each call of the fake xcrun and xcodebuild that boots, installs, launches or
# builds goes to $tmp/log, one line each, in the order of the calls.
cat >"$tmp/bin/xcrun" <<'FAKE'
#!/usr/bin/env bash
case "$1 $2" in
  "simctl list") [ "$*" = "simctl list --json" ] || { echo "fake xcrun: unsupported: $*" >&2; exit 1; }
    cat "$FAKE_SIMULATORS" ;;
  "simctl bootstatus")
    echo "xcrun $*" >>"$FAKE_LOG"
    echo "Monitoring boot status for $3."
    exit "${FAKE_BOOT_STATUS:-0}" ;;
  "simctl install" | "simctl launch") echo "xcrun $*" >>"$FAKE_LOG" ;;
  *) echo "fake xcrun: unsupported: $*" >&2; exit 1 ;;
esac
FAKE
cat >"$tmp/bin/xcodebuild" <<'FAKE'
#!/usr/bin/env bash
if [ "$*" = -version ]; then printf 'Xcode %s\nBuild version 1A1\n' "$FAKE_XCODE"; exit 0; fi
echo "xcodebuild $*" >>"$FAKE_LOG"
case " $* " in *" build-for-testing "*) exit "${FAKE_BUILD_STATUS:-0}" ;; esac
FAKE
chmod +x "$tmp/bin/xcrun" "$tmp/bin/xcodebuild"
export FAKE_SIMULATORS=$tmp/simulators.json FAKE_LOG=$tmp/log
FAKE_XCODE=$(tr -d '[:space:]' <"$root/.xcode-version")
export FAKE_XCODE

# none: simctl lists no runtime and no device.
none() { echo '{"runtimes": [], "devices": {}}' >"$FAKE_SIMULATORS"; }
# runtime <version> [unavailable]: simctl also lists the iOS runtime of that
# version, available unless said otherwise.
runtime() {
  jq --arg version "$1" --argjson available "$([ "${2:-}" = unavailable ] && echo false || echo true)" \
    '.runtimes += [{identifier: "com.apple.CoreSimulator.SimRuntime.iOS-\($version | gsub("[.]"; "-"))",
      platform: "iOS", version: $version, isAvailable: $available}]' \
    "$FAKE_SIMULATORS" >"$tmp/next.json"
  mv "$tmp/next.json" "$FAKE_SIMULATORS"
}
# device <runtime version> <name> <udid> [unavailable]: simctl also lists the
# device under that runtime, shut down, and available unless said otherwise.
device() {
  jq --arg version "$1" --arg name "$2" --arg udid "$3" \
    --argjson available "$([ "${4:-}" = unavailable ] && echo false || echo true)" \
    '.devices["com.apple.CoreSimulator.SimRuntime.iOS-\($version | gsub("[.]"; "-"))"] +=
      [{name: $name, udid: $udid, state: "Shutdown", isAvailable: $available}]' \
    "$FAKE_SIMULATORS" >"$tmp/next.json"
  mv "$tmp/next.json" "$FAKE_SIMULATORS"
}
# booted <name>: the script for that device name, with its stdout in
# $tmp/stdout, its stderr in $tmp/stderr, and a fresh $tmp/log.
booted() {
  : >"$FAKE_LOG"
  bash "$here/boot-simulator.sh" "$1" >"$tmp/stdout" 2>"$tmp/stderr"
}
# chose <udid>: stdout is that UDID and nothing else, and the script booted
# that device and waited for its boot to finish, and did nothing else.
chose() {
  [ "$(cat "$tmp/stdout")" = "$1" ] && [ "$(cat "$FAKE_LOG")" = "xcrun simctl bootstatus $1 -b" ]
}
# booted_nothing: the script neither booted a device nor printed one.
booted_nothing() { [ ! -s "$FAKE_LOG" ] && [ ! -s "$tmp/stdout" ]; }

none
runtime 26.3.1
device 26.3.1 'iPhone 17' OLDER
runtime 27.2
device 27.2 'iPhone 17' NEWER
check "it boots the device on the newest iOS it is installed with, and prints its UDID alone" \
  booted 'iPhone 17'
check "and that is the device on iOS 27.2, not 26.3.1" chose NEWER

none
runtime 26.9
device 26.9 'iPhone 17' A
runtime 26.10
device 26.10 'iPhone 17' B
check "26.10 is newer than 26.9: versions compare by number" eval "booted 'iPhone 17' && chose B"

none
runtime 26.3
device 26.3 'iPhone 17' A
runtime 26.3.1
device 26.3.1 'iPhone 17' B
check "26.3.1 is newer than 26.3" eval "booted 'iPhone 17' && chose B"

none
runtime 27.0
device 27.0 'iPhone 17' A
runtime 26.4.1
device 26.4.1 'iPhone 17' B
check "27.0 is newer than 26.4.1" eval "booted 'iPhone 17' && chose A"

none
runtime 26.3
device 26.3 'iPhone 17' A
runtime 27.2
device 27.2 'iPhone 17 Pro' B
check "a device whose name only starts like the one asked for is not it" eval "booted 'iPhone 17' && chose A"

none
runtime 26.3
device 26.3 'iPhone 17' A
runtime 27.2
check "a newer iOS that holds no such device is passed over" eval "booted 'iPhone 17' && chose A"

none
runtime 26.3
device 26.3 'iPhone 17' A
runtime 27.2 unavailable
device 27.2 'iPhone 17' B
check "so is a newer iOS that is unavailable" eval "booted 'iPhone 17' && chose A"

none
runtime 26.3
device 26.3 'iPhone 17' A
runtime 27.2
device 27.2 'iPhone 17' B unavailable
check "and an unavailable device on it" eval "booted 'iPhone 17' && chose A"

none
check "with no simulator at all it fails" fails booted 'iPhone 17'
check "and names the device it looked for" said "No available simulator is named 'iPhone 17'."
check "and boots nothing" booted_nothing

none
runtime 27.2
device 27.2 'iPhone 17 Pro' A
check "with no simulator of that name it fails" fails booted 'iPhone 17'
check "and boots nothing either" booted_nothing

none
runtime 27.2
device 27.2 'iPhone 17' A
# boot_fails <name>: the script for that device name, whose boot fails.
boot_fails() { FAKE_BOOT_STATUS=1 booted "$1"; }
check "when the boot fails, so does the script" fails boot_fails 'iPhone 17'
check "and it prints no device" eval '[ ! -s "$tmp/stdout" ]'

none
runtime 26.3.1
device 26.3.1 'iPhone 17' OLDER
runtime 27.2
device 27.2 'iPhone 17' NEWER
# found <name>: the script for that device name with --find, its stdout in
# $tmp/stdout and a fresh $tmp/log.
found() {
  : >"$FAKE_LOG"
  bash "$here/boot-simulator.sh" --find "$1" >"$tmp/stdout" 2>"$tmp/stderr"
}
check "with --find it prints the UDID of the same device" eval 'found "iPhone 17" && [ "$(cat "$tmp/stdout")" = NEWER ]'
check "and boots nothing" eval '[ ! -s "$FAKE_LOG" ]'
check "with --find and no such device it fails" fails found 'iPhone 17 Pro'
check "and names the device it looked for" said "No available simulator is named 'iPhone 17 Pro'."

# made <target> [<variable>=<value>...]: that make target of this repo, on the
# device iPhone 17, with its builds and screenshots in $tmp, and a fresh
# $tmp/log.
made() {
  : >"$FAKE_LOG"
  make --no-print-directory -C "$root" "$@" DEVICE='iPhone 17' BUILD_DIR="$tmp/build" SCREENSHOTS="$tmp/shots" \
    >"$tmp/stdout" 2>"$tmp/stderr"
}
# line <n>: the nth call in $tmp/log.
line() { sed -n "${1}p" "$FAKE_LOG"; }

none
runtime 26.3.1
device 26.3.1 'iPhone 17' OLDER
runtime 27.2
device 27.2 'iPhone 17' NEWER
check "make e2e runs" made e2e
check "it first builds the app and its UI tests for the device" \
  eval 'line 1 | grep -qE "^xcodebuild .*-destination platform=iOS Simulator,id=NEWER build-for-testing$"'
check "then runs them on 4 clones of it, which xcodebuild makes and boots" \
  eval 'line 2 | grep -qE "^xcodebuild .*-destination platform=iOS Simulator,id=NEWER .*-parallel-testing-enabled YES -parallel-testing-worker-count 4 +test-without-building$"'
check "and boots nothing itself" eval '[ "$(wc -l <"$FAKE_LOG")" -eq 2 ]'

check "make e2e on the device itself runs" made e2e WORKERS=1
check "it first builds the app and its UI tests for the device, before it boots it" \
  eval 'line 1 | grep -qE "^xcodebuild .*-destination platform=iOS Simulator,id=NEWER build-for-testing$"'
check "then boots the device and waits for its boot to finish" \
  eval '[ "$(line 2)" = "xcrun simctl bootstatus NEWER -b" ]'
check "then runs the UI tests of that build on that device" \
  eval 'line 3 | grep -qE "^xcodebuild .*-destination platform=iOS Simulator,id=NEWER .*-parallel-testing-enabled NO +test-without-building$"'
check "and does nothing else on a device" eval '[ "$(wc -l <"$FAKE_LOG")" -eq 3 ]'

# made_failing <variable>: make e2e with that fake's failure switched on.
made_failing() {
  local status=0
  export "$1=1"
  made e2e WORKERS=1 || status=$?
  unset "$1"
  return "$status"
}
check "when the build fails, make e2e fails" fails made_failing FAKE_BUILD_STATUS
check "and boots nothing and runs no test" eval '[ "$(wc -l <"$FAKE_LOG")" -eq 1 ]'
check "when the boot fails, make e2e fails" fails made_failing FAKE_BOOT_STATUS
check "and runs no test" eval '! grep -q test-without-building "$FAKE_LOG"'

check "make run runs" made run
check "it builds the app" eval 'line 1 | grep -qE "^xcodebuild .* build$"'
check "then boots the same device as make e2e" eval '[ "$(line 2)" = "xcrun simctl bootstatus NEWER -b" ]'
check "installs the app on it" eval 'line 3 | grep -qE "^xcrun simctl install NEWER .*/PhotoDupCleaner\.app$"'
check "and launches it there" eval '[ "$(line 4)" = "xcrun simctl launch NEWER de.tim-pankoke.PhotoDupCleaner" ]'

none
check "with no such simulator make e2e fails" fails made e2e
check "before it builds anything" eval '[ ! -s "$FAKE_LOG" ]'

finish
