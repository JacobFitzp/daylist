#!/bin/bash
# Builds build/Daylist.app and build/Daylist.zip.
#   --universal   build for Apple silicon and Intel (needs full Xcode)
#   VERSION=1.2.3 set the app's version
set -euo pipefail
cd "$(dirname "$0")/.."

options=(-c release --product Daylist)
if [[ "${1:-}" == "--universal" ]]; then
    options+=(--arch arm64 --arch x86_64)
fi
swift build "${options[@]}"

app=build/Daylist.app
rm -rf "$app" build/Daylist.zip
mkdir -p "$app/Contents/MacOS"
cp "$(swift build "${options[@]}" --show-bin-path)/Daylist" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
if [[ -n "${VERSION:-}" ]]; then
    plutil -replace CFBundleShortVersionString -string "$VERSION" "$app/Contents/Info.plist"
fi
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto -c -k --keepParent "$app" build/Daylist.zip
echo "Built $app"
