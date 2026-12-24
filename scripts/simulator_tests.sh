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
    -resultBundlePath "$output/$1.xcresult" || failed=1
  save_screenshots "$1" || echo "Could not export screenshots for $1" >&2
}

small=$(create_simulator "Small iPhone" "iPhone SE (3rd generation)" "iPhone 13 mini" "iPhone 17e")
large=$(create_simulator "Large iPhone" "iPhone 18 Pro Max" "iPhone 17 Pro Max")
ipad=$(create_simulator "iPad" "iPad Pro 13-inch (M5)" "iPad (A16)")

xcodebuild build-for-testing \
  -project MoonJelly.xcodeproj -scheme MoonJelly \
  -destination "generic/platform=iOS Simulator" \
  -derivedDataPath "$output/derived" \
  SWIFT_TREAT_WARNINGS_AS_ERRORS=YES

test_on small-iphone "$small"
test_on large-iphone "$large"
test_on ipad "$ipad"
exit "$failed"
