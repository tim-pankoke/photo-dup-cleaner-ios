#!/usr/bin/env bash
# Tests the app's colors (spec 0006, Colors): the asset catalog in the app
# target's folder holds each color of the spec with its light and its dark
# value, and no variant for Increase Contrast; its accent is the app's accent
# color by build setting, in Debug and Release; it compiles without a
# warning; and each color holds 4.5:1 contrast on iOS's backgrounds it sits
# on, as each label does on its fill, where white on the dark fills would
# not; the yellow of the Celebrations and the checkmark on it are the same in
# light and dark; and every button the app fills with a prominent style takes
# the label on its fill with it. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"
root=$(cd "$here/../.." && pwd)
catalog=$root/App/PhotoDupCleaner/Colors.xcassets

# The colors of the spec, each with its light and its dark value: the four of
# the app, the labels on the fills of three of them, and the yellow of the
# Celebrations, the sun of the icon, with the checkmark on it, each the same
# in light and dark (spec 0006, The Celebrations).
colors='accent #2B5FD0 #6AA6FF
keep #157339 #3DDC84
danger #C9281C #FF6B5E
notice #9A5200 #FFB340
labelOnAccent #FFFFFF #0B1530
labelOnKeep #FFFFFF #062A14
labelOnDanger #FFFFFF #2A0805
celebration #FFD34D #FFD34D
labelOnCelebration #14132B #14132B'

for configuration in Debug Release; do
  settings=$(app_settings "$root" "$configuration")
  check "$configuration takes accent as the app's accent color" \
    test "$(setting "$settings" ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME)" = accent
done

# value <color> <appearance> prints the color's value in the catalog, as
# #RRGGBB, in the appearance given, light or dark, where the catalog gives it
# in sRGB, opaque, with each component as a hexadecimal byte, as Xcode writes
# one entered as hex; nothing otherwise.
value() {
  local file=$catalog/$1.colorset/Contents.json
  if [ -f "$file" ]; then
    jq -r --arg appearance "$2" '
      .colors[]
      | select([.appearances[]? | select(.appearance == "luminosity") | .value]
          == (if $appearance == "dark" then ["dark"] else [] end))
      | .color | select(.["color-space"] == "srgb") | .components
      | select(.alpha == "1.000")
      | [.red, .green, .blue] | select(all(test("^0x[0-9A-Fa-f]{2}$")))
      | "#" + (map(ltrimstr("0x") | ascii_upcase) | join(""))
    ' "$file"
  fi
}

while read -r name light dark; do
  check "the catalog holds $name, $light in light" test "$(value "$name" light)" = "$light"
  check "and $dark in dark" test "$(value "$name" dark)" = "$dark"
done <<<"$colors"
check "and no other color" test "$(cd "$catalog" && ls -d -- *.colorset | sed 's/\.colorset$//' | sort)" \
  = "$(cut -d' ' -f1 <<<"$colors" | sort)"
check "no color has a variant for Increase Contrast" \
  fails grep -rqF '"contrast"' --include=Contents.json "$catalog"

check "the catalog compiles for the project's minimum iOS" \
  compiles_assets "$catalog" "$(setting "$settings" IPHONEOS_DEPLOYMENT_TARGET)" --accent-color accent
check "without an error, a warning or a notice" test -z "$(remarks | tee /dev/stderr)"
check "into the app's accent color" \
  test "$(plist_value "$tmp/assets.plist" NSAccentColorName)" = accent

# luminance <#RRGGBB> prints the relative luminance of the sRGB color, from 0
# for black to 1 for white, as WCAG 2 defines it.
luminance() {
  printf '%d %d %d\n' "0x${1:1:2}" "0x${1:3:2}" "0x${1:5:2}" | awk '
    function linear(c) { c /= 255; return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ^ 2.4 }
    { printf "%.6f\n", 0.2126 * linear($1) + 0.7152 * linear($2) + 0.0722 * linear($3) }'
}

# holds <#RRGGBB> <#RRGGBB> tells whether the two colors' contrast ratio, as
# WCAG 2 defines it, is 4.5:1 or more, which it asks of text: it succeeds where
# it is, fails with 1 where it is less, and with 2 where either is no color.
holds() {
  [[ $1 =~ ^#[0-9A-F]{6}$ && $2 =~ ^#[0-9A-F]{6}$ ]] || return 2
  awk -v a="$(luminance "$1")" -v b="$(luminance "$2")" 'BEGIN {
    high = a > b ? a : b; low = a > b ? b : a
    exit !((high + 0.05) / (low + 0.05) >= 4.5)
  }'
}

# falls_short <#RRGGBB> <#RRGGBB> tells whether the two colors' contrast
# ratio is less than 4.5:1.
falls_short() {
  local status=0
  holds "$1" "$2" || status=$?
  [ "$status" -eq 1 ]
}

# iOS's backgrounds that the colors sit on: in light, the system's and the
# grouped list's, white and #F2F2F7; in dark, the system's, black, and those
# of a grouped list's rows and of what lies above them, #1C1C1E and #2C2C2E.
for name in accent keep danger notice; do
  for background in '#FFFFFF' '#F2F2F7'; do
    check "$name holds 4.5:1 on $background in light" holds "$(value "$name" light)" "$background"
  done
  for background in '#000000' '#1C1C1E' '#2C2C2E'; do
    check "and on $background in dark" holds "$(value "$name" dark)" "$background"
  done
done
for fill in accent keep danger; do
  label=labelOn$(tr '[:lower:]' '[:upper:]' <<<"${fill:0:1}")${fill:1}
  for appearance in light dark; do
    check "$label holds 4.5:1 on $fill in $appearance" \
      holds "$(value "$label" "$appearance")" "$(value "$fill" "$appearance")"
  done
  check "where white would not on $fill in dark" falls_short '#FFFFFF' "$(value "$fill" dark)"
done
# The yellow is no text, and sits on iOS's backgrounds without their
# contrast; its checkmark holds it on the yellow, where white would not.
check "labelOnCelebration holds 4.5:1 on celebration" \
  holds "$(value labelOnCelebration light)" "$(value celebration light)"
check "where white would not on celebration" falls_short '#FFFFFF' "$(value celebration light)"

# A button the app fills with a prominent style takes the label on its fill
# with it, through buttonStyle(_:filledWith:) in TheAppsLook.swift: the
# prominent style alone draws its label white, which falls short on the dark
# fills, as above. grep names each file and line that sets one alone.
check "every button filled with a prominent style takes the label on its fill" \
  fails grep -rnE --include='*.swift' '\.buttonStyle\(\.(bordered|glass)Prominent\)' \
  "$root/App/PhotoDupCleaner"

finish
