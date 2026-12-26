#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -project Quilldrop.xcodeproj -scheme Quilldrop -configuration Release \
  -derivedDataPath build ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build

app=build/Build/Products/Release/Quilldrop.app
binary="$app/Contents/MacOS/Quilldrop"
archs=$(lipo -archs "$binary")
[[ " $archs " == *" arm64 "* && " $archs " == *" x86_64 "* ]] || { echo "Unexpected architectures: $archs"; exit 1; }
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
ditto "$app" "$stage/Quilldrop.app"
app="$stage/Quilldrop.app"
if [[ -n "${DEVELOPER_ID_APPLICATION:-}" ]]; then
  : "${NOTARY_PROFILE:?Set NOTARY_PROFILE to an existing notarytool keychain profile}"
  codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID_APPLICATION" "$app"
  ditto -c -k --keepParent "$app" build/submit.zip
  xcrun notarytool submit build/submit.zip --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$app"
  xcrun stapler validate "$app"
fi
codesign --verify --deep --strict --all-architectures "$app"
ditto -c -k --sequesterRsrc --keepParent "$app" build/Quilldrop.zip
ln -s /Applications "$stage/Applications"
printf '%s\n' 'Drag Quilldrop into Applications, then eject this disk image.' \
  'Open Quilldrop from Applications. Requires macOS 14 or later.' \
  'Installation help: https://github.com/Shahzer7/Quilldrop#install' > "$stage/Install.txt"
hdiutil create -ov -format UDZO -fs HFS+ -volname Quilldrop -srcfolder "$stage" build/Quilldrop.dmg
if [[ -n "${DEVELOPER_ID_APPLICATION:-}" ]]; then
  codesign --timestamp --sign "$DEVELOPER_ID_APPLICATION" build/Quilldrop.dmg
  xcrun notarytool submit build/Quilldrop.dmg --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple build/Quilldrop.dmg
  xcrun stapler validate build/Quilldrop.dmg
fi
hdiutil verify build/Quilldrop.dmg
(cd build && shasum -a 256 Quilldrop.dmg Quilldrop.zip > SHA256SUMS.txt)
