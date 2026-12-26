#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
cp Quilldrop/QuilldropInk.ttf "$temp/"
sed '/^app.run()/d' "${SOURCE:-Quilldrop/main.swift}" > "$temp/main.swift"
cat "Tests/${1:-Smoke}.swift" >> "$temp/main.swift"
swiftc -O "$temp/main.swift" -o "$temp/test"
"$temp/test" "$temp"
