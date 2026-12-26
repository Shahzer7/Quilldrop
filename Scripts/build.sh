#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
xcodebuild -project Quilldrop.xcodeproj -scheme Quilldrop -configuration Release -derivedDataPath build build
ditto -c -k --sequesterRsrc --keepParent build/Build/Products/Release/Quilldrop.app build/Quilldrop.zip
