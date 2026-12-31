#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]]; then
    echo "Build this app on macOS 14 or later." >&2
    exit 1
fi
swift build -c release
bin="$(swift build -c release --show-bin-path)"
mkdir -p dist
work="$(mktemp -d "$PWD/dist/.stage.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
app="$work/PrismPointer.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "$bin/PrismPointer" "$app/Contents/MacOS/PrismPointer"
install -m 644 Packaging/Info.plist "$app/Contents/Info.plist"
"$bin/PrismPointer" --write-iconset "$work/AppIcon.iconset"
iconutil -c icns "$work/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"
test -s "$app/Contents/Resources/AppIcon.icns"
plutil -lint "$app/Contents/Info.plist"
# Only touch the staged copy. SwiftPM may cache its own signed output.
exe="$app/Contents/MacOS/PrismPointer"
strip -S -x "$exe"
./audit.sh "$exe" "$bin" "$work"
if [[ -n "${SIGNING_IDENTITY:-}" ]]; then
    codesign --force --options runtime --timestamp --sign "$SIGNING_IDENTITY" "$app"
else
    codesign --force --sign - --timestamp=none "$app"
fi
codesign --verify --strict --verbose "$app"
./audit.sh "$exe" "$bin" "$work"
out="$PWD/dist/PrismPointer.app"
if [[ -e "$out" || -L "$out" ]]; then
    if [[ -L "$out" || ! -f "$out/Contents/Info.plist" ]] ||
       [[ "$(plutil -extract CFBundleIdentifier raw "$out/Contents/Info.plist")" != local.prismpointer.app ]]; then
        echo "Refusing to replace an unrecognized bundle in dist." >&2
        exit 1
    fi
    mv "$out" "$work/old.app"
fi
if ! mv "$app" "$out"; then
    if [[ -d "$work/old.app" ]]; then mv "$work/old.app" "$out"; fi
    exit 1
fi
cp "$work/AppIcon.iconset/icon_512x512@2x.png" "$PWD/dist/AppIcon.png"
printf 'Built %s\n' "$out"
