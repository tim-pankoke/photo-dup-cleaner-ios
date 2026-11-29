#!/usr/bin/env bash
# Gives each slot of a ship-tickets run its own simulator, so that two tickets
# can run their UI tests at the same time (docs/agents/pipeline.md). Slot 1
# runs on <device> itself; slot n from 2 on runs on "<device> (slot n)", which
# this script creates where it is missing, of <device>'s device type, at the
# newest iOS that <device> is installed with: the iOS make e2e then picks for
# both (boot-simulator.sh). It prints each slot's device name, one per line,
# in slot order; what it creates it reports on stderr.
#
# Usage: slot-simulators.sh <device> <slots>
# Needs: xcrun (Xcode) and jq.
set -euo pipefail

device=$1
slots=$2
[[ $slots =~ ^[1-9][0-9]*$ ]] || { echo "usage: slot-simulators.sh <device> <slots>" >&2; exit 1; }

# The newest available runtime that holds an available <device>, with that
# device's type. A version such as 26.10 compares by its numbers.
simulators=$(xcrun simctl list --json)
newest() {
  jq -r --arg name "$1" '
    . as $simulators
    | [$simulators.runtimes[] | select(.isAvailable) as $runtime
      | ($simulators.devices[$runtime.identifier] // [])[]
      | select(.name == $name and .isAvailable)
      | {runtime: $runtime.identifier, type: .deviceTypeIdentifier,
         version: ($runtime.version | split(".") | map(tonumber))}]
    | max_by(.version) // empty | "\(.runtime) \(.type)"' <<<"$simulators"
}
read -r runtime type <<<"$(newest "$device")" || true
if [ -z "${runtime:-}" ]; then
  echo "No available simulator is named '$device'. xcrun simctl list devices available lists those there are." >&2
  exit 1
fi

echo "$device"
for ((slot = 2; slot <= slots; slot++)); do
  name="$device (slot $slot)"
  has=$(jq -r --arg runtime "$runtime" --arg name "$name" \
    '[(.devices[$runtime] // [])[] | select(.name == $name and .isAvailable)] | length' <<<"$simulators")
  if [ "$has" -eq 0 ]; then
    udid=$(xcrun simctl create "$name" "$type" "$runtime")
    echo "Created the simulator '$name' ($udid)." >&2
  fi
  echo "$name"
done
