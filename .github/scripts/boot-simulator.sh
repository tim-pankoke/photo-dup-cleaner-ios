#!/usr/bin/env bash
# Boots the simulator of the given name at the newest iOS it is installed with,
# waits until its boot has finished, and prints its UDID. make e2e runs the UI
# tests on that device, and make run the app. A device that xcodebuild boots
# itself can still be starting up when the first UI test launches the app,
# which then fails with "Timed out while launching application via Xcode".
#
# Usage: boot-simulator.sh <device name>
# Needs: xcrun (Xcode) and jq.
set -euo pipefail

name=$1
# simctl lists each runtime with its version, and the devices of a runtime
# under its identifier. A version such as 26.10 compares by its numbers.
udid=$(xcrun simctl list --json | jq -r --arg name "$name" '
  . as $simulators
  | [$simulators.runtimes[] | select(.isAvailable) as $runtime
    | ($simulators.devices[$runtime.identifier] // [])[]
    | select(.name == $name and .isAvailable)
    | {udid, version: ($runtime.version | split(".") | map(tonumber))}]
  | max_by(.version) | .udid // empty')
if [ -z "$udid" ]; then
  echo "No available simulator is named '$name'. xcrun simctl list devices available lists those there are." >&2
  exit 1
fi

# bootstatus -b boots the device unless it runs already, and returns once its
# boot has finished. Its report goes to stderr, so that stdout is the UDID.
xcrun simctl bootstatus "$udid" -b >&2
echo "$udid"
