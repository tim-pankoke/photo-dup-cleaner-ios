#!/usr/bin/env bash
# Tests slot-simulators.sh against a fake xcrun that lists the simulators the
# test installed and logs each one it is asked to create. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"

cat >"$tmp/bin/xcrun" <<'FAKE'
#!/usr/bin/env bash
case "$1 $2" in
  "simctl list") [ "$*" = "simctl list --json" ] || { echo "fake xcrun: unsupported: $*" >&2; exit 1; }
    cat "$FAKE_SIMULATORS" ;;
  "simctl create")
    printf 'xcrun simctl create %s %s %s\n' "'$3'" "$4" "$5" >>"$FAKE_LOG"
    echo NEW-UDID ;;
  *) echo "fake xcrun: unsupported: $*" >&2; exit 1 ;;
esac
FAKE
chmod +x "$tmp/bin/xcrun"
export FAKE_SIMULATORS=$tmp/simulators.json FAKE_LOG=$tmp/log

ios() { echo "com.apple.CoreSimulator.SimRuntime.iOS-${1//./-}"; }
# none: simctl lists no runtime and no device.
none() { echo '{"runtimes": [], "devices": {}}' >"$FAKE_SIMULATORS"; }
# runtime <version> [unavailable]: simctl also lists the iOS runtime of that
# version, available unless said otherwise.
runtime() {
  jq --arg id "$(ios "$1")" --arg version "$1" \
    --argjson available "$([ "${2:-}" = unavailable ] && echo false || echo true)" \
    '.runtimes += [{identifier: $id, platform: "iOS", version: $version, isAvailable: $available}]' \
    "$FAKE_SIMULATORS" >"$tmp/next.json"
  mv "$tmp/next.json" "$FAKE_SIMULATORS"
}
# device <runtime version> <name> [unavailable]: simctl also lists the device
# under that runtime, of the iPhone 17 type, available unless said otherwise.
device() {
  jq --arg id "$(ios "$1")" --arg name "$2" \
    --argjson available "$([ "${3:-}" = unavailable ] && echo false || echo true)" \
    '.devices[$id] += [{name: $name, udid: "UDID", state: "Shutdown", isAvailable: $available,
      deviceTypeIdentifier: "com.apple.CoreSimulator.SimDeviceType.iPhone-17"}]' \
    "$FAKE_SIMULATORS" >"$tmp/next.json"
  mv "$tmp/next.json" "$FAKE_SIMULATORS"
}
# slots <count>: the script for iPhone 17 and that many slots, with its stdout
# in $tmp/stdout, its stderr in $tmp/stderr, and a fresh $tmp/log.
slots() {
  : >"$FAKE_LOG"
  bash "$here/slot-simulators.sh" 'iPhone 17' "$1" >"$tmp/stdout" 2>"$tmp/stderr"
}
# named <name...>: stdout is exactly those device names, one per line.
named() { [ "$(cat "$tmp/stdout")" = "$(printf '%s\n' "$@")" ]; }
# created <line...>: the script asked xcrun to create exactly those devices.
created() { [ "$(cat "$FAKE_LOG")" = "$(printf '%s\n' "$@")" ]; }
created_nothing() { [ ! -s "$FAKE_LOG" ]; }

none
runtime 27.2
device 27.2 'iPhone 17'
check "with one slot it prints the device itself" eval "slots 1 && named 'iPhone 17'"
check "and creates nothing" created_nothing

check "with two slots it prints the device and its slot 2" \
  eval "slots 2 && named 'iPhone 17' 'iPhone 17 (slot 2)'"
check "and creates slot 2 where it is missing, of the device's type, on its iOS" created \
  "xcrun simctl create 'iPhone 17 (slot 2)' com.apple.CoreSimulator.SimDeviceType.iPhone-17 $(ios 27.2)"
check "and says so" said "Created the simulator 'iPhone 17 (slot 2)' (NEW-UDID)."

device 27.2 'iPhone 17 (slot 2)'
check "once slot 2 exists, it still prints both" eval "slots 2 && named 'iPhone 17' 'iPhone 17 (slot 2)'"
check "and creates nothing" created_nothing

check "with three slots it creates only the one missing" eval "slots 3 && created \
  \"xcrun simctl create 'iPhone 17 (slot 3)' com.apple.CoreSimulator.SimDeviceType.iPhone-17 $(ios 27.2)\""

none
runtime 26.3
device 26.3 'iPhone 17'
device 26.3 'iPhone 17 (slot 2)'
runtime 27.2
device 27.2 'iPhone 17'
check "a slot 2 only on an older iOS than the device's newest is created again on the newest" \
  eval "slots 2 && created \
  \"xcrun simctl create 'iPhone 17 (slot 2)' com.apple.CoreSimulator.SimDeviceType.iPhone-17 $(ios 27.2)\""

none
runtime 26.9
device 26.9 'iPhone 17'
runtime 26.10
device 26.10 'iPhone 17'
check "26.10 is newer than 26.9: versions compare by number" eval "slots 2 && created \
  \"xcrun simctl create 'iPhone 17 (slot 2)' com.apple.CoreSimulator.SimDeviceType.iPhone-17 $(ios 26.10)\""

none
runtime 27.2
device 27.2 'iPhone 17'
device 27.2 'iPhone 17 (slot 2)' unavailable
check "an unavailable slot 2 counts as missing" eval "slots 2 && created \
  \"xcrun simctl create 'iPhone 17 (slot 2)' com.apple.CoreSimulator.SimDeviceType.iPhone-17 $(ios 27.2)\""

none
runtime 26.3
device 26.3 'iPhone 17'
runtime 27.2 unavailable
device 27.2 'iPhone 17'
check "an unavailable newer iOS is passed over" eval "slots 2 && created \
  \"xcrun simctl create 'iPhone 17 (slot 2)' com.apple.CoreSimulator.SimDeviceType.iPhone-17 $(ios 26.3)\""

none
runtime 27.2
device 27.2 'iPhone 17 Pro'
check "with no simulator of the device's name it fails" fails slots 2
check "and names the device it looked for" said "No available simulator is named 'iPhone 17'."
check "and creates nothing" created_nothing
check "and prints no slot" eval '[ ! -s "$tmp/stdout" ]'

none
runtime 27.2
device 27.2 'iPhone 17'
check "a slot count of 0 is refused" fails slots 0
check "and so is one that is no number" fails slots two
check "and neither creates anything" created_nothing

finish
