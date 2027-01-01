#!/bin/sh
# Archives Fir in Release and uploads it to App Store Connect for TestFlight: ./scripts/testflight.sh
# Needs a paid Developer Program team signed in under Xcode > Settings > Accounts, set in project.yml.
set -eu
cd "$(dirname "$0")/.."

# Every upload needs a build number above the last one; the date and time always are.
# An App Store Connect key, for when Xcode's account sign-in has lapsed.
if [ -f .claude/local.env ]; then . ./.claude/local.env; fi
set --
if [ -n "${ASC_KEY_ID:-}" ]; then
    set -- -authenticationKeyPath "$ASC_KEY_PATH" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID"
fi

# The UI smoke tests go first: a build that breaks them never reaches testers. SKIP_UI_TESTS=1 skips them.
if [ "${SKIP_UI_TESTS:-}" != 1 ]; then ./scripts/ui-tests.sh; fi
# Reads the UI tests' build: with them skipped, it checks an older one.
./scripts/check-strings.sh

build="$(date +%Y%m%d).$(date +%H%M)"
xcodegen generate
rm -rf build/Fir.xcarchive build/export
xcodebuild archive -project Fir.xcodeproj -scheme Fir -configuration Release \
    -destination generic/platform=iOS -archivePath build/Fir.xcarchive \
    -allowProvisioningUpdates "$@" CURRENT_PROJECT_VERSION="$build"
# xcodebuild can exit 0 after an upload App Store Connect refused: only this line says it arrived.
xcodebuild -exportArchive -archivePath build/Fir.xcarchive -exportPath build/export \
    -exportOptionsPlist scripts/ExportOptions.plist -allowProvisioningUpdates "$@" 2>&1 | tee build/export.log
if ! grep -q "Upload succeeded" build/export.log; then
    echo "Build $build was not uploaded: see build/export.log." >&2
    exit 1
fi
echo "Uploaded build $build. It shows in App Store Connect > TestFlight after processing."
