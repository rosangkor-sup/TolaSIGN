#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen is required. Install it with: brew install xcodegen" >&2
  exit 1
fi

xcodegen generate

xcodebuild \
  -project TolaSIGN.xcodeproj \
  -scheme TolaSIGN \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

rm -rf Payload TolaSIGN-unsigned.ipa
mkdir -p Payload
cp -R build/Build/Products/Release-iphoneos/TolaSIGN.app Payload/
zip -qry TolaSIGN-unsigned.ipa Payload

shasum -a 256 TolaSIGN-unsigned.ipa
echo "Wrote $(pwd)/TolaSIGN-unsigned.ipa"
