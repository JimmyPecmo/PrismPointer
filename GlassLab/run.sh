#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]] || (( $(sw_vers -productVersion | cut -d. -f1) < 26 )); then
    echo "Glass Lab requires macOS 26 or later." >&2
    exit 1
fi
sdk="$(xcrun --sdk macosx --show-sdk-version)"
if (( ${sdk%%.*} < 26 )); then
    echo "Select Command Line Tools or Xcode with the macOS 26 SDK or later." >&2
    exit 1
fi
mkdir -p ../.build
out="$(mktemp -d ../.build/glass.XXXXXXXX)"
trap 'rm -rf "$out"' EXIT
src=../Sources
cp "$src/Contour/include/Contour.h" "$out/Contour.h"
echo 'module Contour { header "Contour.h" export * }' > "$out/module.modulemap"
for source in "$src"/Contour/*.c; do
    xcrun --sdk macosx clang -target "$(uname -m)-apple-macosx26.0" -O2 -I "$out" -c "$source" -o "$out/$(basename "$source" .c).o"
done
xcrun --sdk macosx clang -target "$(uname -m)-apple-macosx26.0" -fobjc-arc -fobjc-exceptions -c Probe.m -o "$out/Probe.o"
xcrun --sdk macosx swiftc -swift-version 5 -target "$(uname -m)-apple-macosx26.0" \
    -parse-as-library -import-objc-header Probe.h -I "$out" GlassLab.swift "$src/PrismPointer/Pointer.swift" "$src/PrismPointer/Cover.swift" "$out"/*.o -o "$out/GlassLab"
echo "Close the Glass Lab controls or press Command-Q in Glass Lab to stop."
"$out/GlassLab"
