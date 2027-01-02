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
xcrun --sdk macosx swiftc -swift-version 5 -target "$(uname -m)-apple-macosx26.0" \
    -parse-as-library GlassLab.swift -o "$out/GlassLab"
echo "Close the Glass Lab controls or press Command-Q in Glass Lab to stop."
"$out/GlassLab"
