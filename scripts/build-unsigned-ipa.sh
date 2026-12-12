#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen is required. Install it with: brew install xcodegen" >&2
  exit 1
fi

bash scripts/prepare-zsign.sh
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

staging="$(mktemp -d "$PWD/build/ipa.XXXXXX")"
trap 'rm -rf -- "$staging"' EXIT
mkdir "$staging/Payload"
ditto build/Build/Products/Release-iphoneos/TolaSIGN.app "$staging/Payload/TolaSIGN.app"
(cd "$staging" && zip -qry TolaSIGN-unsigned.ipa Payload)
mv -f "$staging/TolaSIGN-unsigned.ipa" TolaSIGN-unsigned.ipa

shasum -a 256 TolaSIGN-unsigned.ipa
echo "Wrote $(pwd)/TolaSIGN-unsigned.ipa"
