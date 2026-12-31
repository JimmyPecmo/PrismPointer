#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "${1:-}" != --repack ]]; then
    ./check.sh
    ./bundle.sh
fi
app="dist/PrismPointer.app"
codesign --verify --strict --verbose "$app"
./audit.sh "$app/Contents/MacOS/PrismPointer"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
build="$(plutil -extract CFBundleVersion raw "$app/Contents/Info.plist")"
if [[ $version != 1.0.1 || $build != 7 ]]; then
    echo 'Expected PrismPointer 1.0.1 build 7.' >&2
    exit 1
fi
arch="$(lipo -archs "$app/Contents/MacOS/PrismPointer")"
out="dist/PrismPointer-${version}-${arch// /-}.zip"
work="$(mktemp -d "$PWD/dist/.archive.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
ditto -c -k --norsrc --keepParent "$app" "$work/app.zip"
unzip -tq "$work/app.zip"
unzip -p "$work/app.zip" PrismPointer.app/Contents/MacOS/PrismPointer | cmp - "$app/Contents/MacOS/PrismPointer"
mv -f "$work/app.zip" "$out"
printf 'App archive %s\n' "$out"
if ! spctl --assess --type execute "$app"; then
    echo "This Mac did not confirm Gatekeeper acceptance. See BUILD.md before publishing." >&2
fi
