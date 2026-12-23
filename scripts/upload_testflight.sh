#!/bin/bash
# Builds the release app, signs it with Apple's cloud-managed certificate and uploads it to TestFlight.
# Needs ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY and BUILD_NUMBER.
set -euo pipefail

for name in ASC_KEY_ID ASC_ISSUER_ID ASC_PRIVATE_KEY BUILD_NUMBER; do
  if [ -z "${!name:-}" ]; then
    echo "$name is missing" >&2
    exit 1
  fi
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
key="$work/AuthKey.p8"
(umask 077 && printf '%s\n' "$ASC_PRIVATE_KEY" | tr -d '\r' > "$key")
if ! openssl pkey -in "$key" -noout 2>/dev/null; then
  echo "ASC_PRIVATE_KEY is not a complete key. Paste the whole file, including the BEGIN and END lines." >&2
  exit 1
fi

# Signing happens in the export step, so this step needs no certificate or registered device.
xcodebuild archive \
  -project MoonJelly.xcodeproj -scheme MoonJelly -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "$work/MoonJelly.xcarchive" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  SWIFT_TREAT_WARNINGS_AS_ERRORS=YES CODE_SIGNING_ALLOWED=NO

xcodebuild -exportArchive \
  -archivePath "$work/MoonJelly.xcarchive" \
  -exportOptionsPlist Support/ExportOptions.plist \
  -exportPath "$work/export" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$key" \
  -authenticationKeyID "$ASC_KEY_ID" \
  -authenticationKeyIssuerID "$ASC_ISSUER_ID"
