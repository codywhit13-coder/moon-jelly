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

# Any uploaded build can be sent to the App Store, where stand-in ads and free shop skins must never appear.
if grep -hE '^(ADS|PAID_SKINS) = test' Support/*.xcconfig; then
  echo "Turn off the test settings above before uploading" >&2
  exit 1
fi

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
  CODE_SIGNING_ALLOWED=NO

# An unsigned app carries no entitlements, so add them here. The export step keeps them.
codesign --force --sign - --entitlements Support/MoonJelly.entitlements \
  "$work/MoonJelly.xcarchive/Products/Applications/MoonJelly.app"

export_archive() {
  xcodebuild -exportArchive \
    -archivePath "$work/MoonJelly.xcarchive" \
    -exportOptionsPlist "$1" \
    -exportPath "$2" \
    -allowProvisioningUpdates \
    -authenticationKeyPath "$key" \
    -authenticationKeyID "$ASC_KEY_ID" \
    -authenticationKeyIssuerID "$ASC_ISSUER_ID"
}

# Make a local copy first, to check that Game Center and the age check will work before anything is uploaded.
plutil -replace destination -string export -o "$work/LocalExport.plist" Support/ExportOptions.plist
export_archive "$work/LocalExport.plist" "$work/local"
unzip -q "$work/local/MoonJelly.ipa" -d "$work/ipa"
codesign -d --entitlements - --xml "$work/ipa/Payload/MoonJelly.app" 2>/dev/null > "$work/signed.plist"
for entitlement in game-center declared-age-range; do
  if [ "$(plutil -extract "com\.apple\.developer\.$entitlement" raw "$work/signed.plist")" != "true" ]; then
    echo "The signed app is missing the $entitlement entitlement" >&2
    exit 1
  fi
done
# iOS 17 does not have this framework, and would not open an app that insists on it.
if ! otool -L "$work/ipa/Payload/MoonJelly.app/MoonJelly" | grep "DeclaredAgeRange" | grep -q "weak"; then
  echo "DeclaredAgeRange has to be linked weakly" >&2
  exit 1
fi

export_archive Support/ExportOptions.plist "$work/export"
