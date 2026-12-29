#!/bin/bash
# Runs the app on one device and saves screenshots.
# Usage: simulator_tests.sh small-iphone|large-iphone|ipad [output folder]
set -euo pipefail

device="$1"
output="${2:-build}"
case "$device" in
  small-iphone) models=("iPhone SE (3rd generation)" "iPhone 13 mini" "iPhone 17e") ;;
  large-iphone) models=("iPhone 18 Pro Max" "iPhone 17 Pro Max") ;;
  ipad) models=("iPad Pro 13-inch (M5)" "iPad (A16)") ;;
  *)
    echo "Unknown device: $device" >&2
    exit 1
    ;;
esac
mkdir -p "$output/screenshots"

# Creates the first model in the list that this Xcode can run, and prints its ID.
create_simulator() {
  local name="$1"
  shift
  local model id
  for model in "$@"; do
    if id=$(xcrun simctl create "$name" "$model" 2>/dev/null); then
      echo "$name: $model" >&2
      echo "$id"
      return 0
    fi
  done
  echo "No simulator available for $name" >&2
  return 1
}

# Exports screenshots as small JPEG files with readable names.
save_screenshots() {
  local folder="$output/screenshots/$1"
  xcrun xcresulttool export attachments --path "$output/$1.xcresult" --output-path "$folder"
  jq -r '.[].attachments[] | [.exportedFileName, .suggestedHumanReadableName] | @tsv' "$folder/manifest.json" |
    while IFS=$'\t' read -r file name; do
      # A failed test also saves text files.
      [[ "$file" == *.txt ]] && continue
      sips -Z 1400 -s format jpeg -s formatOptions 80 "$folder/$file" --out "$folder/${name%%_*}.jpg" >/dev/null
      rm "$folder/$file"
    done
}

failed=0
test_on() {
  xcodebuild test-without-building \
    -project MoonJelly.xcodeproj -scheme MoonJelly \
    -destination "id=$2" \
    -derivedDataPath "$output/derived" \
    -parallel-testing-enabled NO \
    -resultBundlePath "$output/$1.xcresult" | tee "$output/$1.log" || {
    failed=1
    # Shows the reason on the run's page, which is readable without signing in.
    { grep -E "error: " "$output/$1.log" || true; } | cut -c1-600 | head -5 | sed "s/^/::error title=$1::/"
  }
  save_screenshots "$1" || echo "Could not export screenshots for $1" >&2
}

simulator=$(create_simulator "$device" "${models[@]}")

xcodebuild build-for-testing \
  -project MoonJelly.xcodeproj -scheme MoonJelly \
  -destination "generic/platform=iOS Simulator" \
  -derivedDataPath "$output/derived"

test_on "$device" "$simulator"
exit "$failed"
