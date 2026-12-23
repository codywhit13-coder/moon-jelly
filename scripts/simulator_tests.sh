#!/bin/bash
# Runs the app on a small iPhone, a large iPhone and an iPad, and saves screenshots.
set -euo pipefail

output="${1:-build}"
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

# Exports screenshots and gives them their readable names.
save_screenshots() {
  local folder="$output/screenshots/$1"
  xcrun xcresulttool export attachments --path "$output/$1.xcresult" --output-path "$folder"
  jq -r '.[].attachments[] | [.exportedFileName, .suggestedHumanReadableName] | @tsv' "$folder/manifest.json" |
    while IFS=$'\t' read -r file name; do
      mv "$folder/$file" "$folder/$name"
    done
}

failed=0
test_on() {
  xcodebuild test-without-building \
    -project MoonJelly.xcodeproj -scheme MoonJelly \
    -destination "id=$2" \
    -derivedDataPath "$output/derived" \
    -parallel-testing-enabled NO \
    -resultBundlePath "$output/$1.xcresult" || failed=1
  save_screenshots "$1" || echo "Could not export screenshots for $1" >&2
  xcrun simctl shutdown "$2" || true
}

small=$(create_simulator "Small iPhone" "iPhone SE (3rd generation)" "iPhone 13 mini" "iPhone 17e")
large=$(create_simulator "Large iPhone" "iPhone 18 Pro Max" "iPhone 17 Pro Max")
ipad=$(create_simulator "iPad" "iPad Pro 13-inch (M5)" "iPad (A16)")

# Starting a simulator takes over a minute, so each one starts while earlier work runs.
xcrun simctl boot "$small"

xcodebuild build-for-testing \
  -project MoonJelly.xcodeproj -scheme MoonJelly \
  -destination "generic/platform=iOS Simulator" \
  -derivedDataPath "$output/derived" \
  SWIFT_TREAT_WARNINGS_AS_ERRORS=YES

xcrun simctl boot "$large"
test_on small-iphone "$small"
xcrun simctl boot "$ipad"
test_on large-iphone "$large"
test_on ipad "$ipad"
exit "$failed"
