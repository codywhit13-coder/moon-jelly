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

# Exports screenshots as small JPEG files with readable names. Pictures for the App Store keep their size and quality.
save_screenshots() {
  local folder="$output/screenshots/$1"
  xcrun xcresulttool export attachments --path "$output/$1.xcresult" --output-path "$folder"
  jq -r '.[].attachments[] | [.exportedFileName, .suggestedHumanReadableName] | @tsv' "$folder/manifest.json" |
    while IFS=$'\t' read -r file name; do
      # A failed test also saves text files.
      case "$file" in
        *.png) ;;
        *.txt) continue ;;
        *)
          rm "$folder/$file"
          continue
          ;;
      esac
      if [[ "$name" == store-* ]]; then
        mv "$folder/$file" "$folder/${name%%_*}.png"
        continue
      fi
      sips -Z 1400 -s format jpeg -s formatOptions 80 "$folder/$file" --out "$folder/${name%%_*}.jpg" >/dev/null
      rm "$folder/$file"
    done
}

# If the app stopped by itself, the Mac or the simulator's own log knows why.
save_crash_reports() {
  local folder="$output/screenshots/$1/crash"
  mkdir -p "$folder"
  find ~/Library/Logs/DiagnosticReports -name "MoonJelly*" -exec cp {} "$folder/" \; 2>/dev/null || true
  # Its log can only be read while it is on.
  xcrun simctl boot "$2" 2>/dev/null || true
  xcrun simctl spawn "$2" log show --last 6m --style compact \
    --predicate 'eventMessage CONTAINS[c] "moonjelly" AND NOT eventMessage CONTAINS "xctrunner" AND process != "testmanagerd" AND (eventMessage CONTAINS[c] "exit" OR eventMessage CONTAINS[c] "terminat" OR eventMessage CONTAINS[c] "watchdog" OR eventMessage CONTAINS[c] "crash" OR eventMessage CONTAINS[c] "kill")' \
    > "$folder/system.log" 2>/dev/null || true
  # Readable on the run's page without signing in.
  { grep -hiE "watchdog|exited|crash|jetsam|killed" "$folder/system.log" || true; } | tail -4 | cut -c1-500 |
    sed "s/^/::warning title=$1 stopped::/"
  for report in "$folder"/*.ips; do
    [ -f "$report" ] || continue
    { grep -E '"(type|signal|indicator|details|reason)"' "$report" || true; } | tr -d '\n' | cut -c1-900 |
      sed "s/^/::warning title=$1 crash report::/"
    echo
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
  [ "$failed" = 0 ] || save_crash_reports "$1" "$2"
}

simulator=$(create_simulator "$device" "${models[@]}")

xcodebuild build-for-testing \
  -project MoonJelly.xcodeproj -scheme MoonJelly \
  -destination "generic/platform=iOS Simulator" \
  -derivedDataPath "$output/derived"

# The scheme turns off Xcode's own recording of the screen, which slows the test Macs down.
grep -hA1 -E "AttachmentLifetime|ScreenCapture" "$output"/derived/Build/Products/*.xctestrun || true

# The first start on a new simulator can take longer than a test may wait, so it happens before the tests.
xcrun simctl bootstatus "$simulator" -b
xcrun simctl install "$simulator" "$output/derived/Build/Products/Debug-iphonesimulator/MoonJelly.app"
xcrun simctl launch "$simulator" com.codywhit13.moonjelly || echo "The first start of the app failed" >&2
sleep 15
xcrun simctl terminate "$simulator" com.codywhit13.moonjelly || true

test_on "$device" "$simulator"
exit "$failed"
