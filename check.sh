#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
work="$(mktemp -d "${TMPDIR:-/tmp}/prism-check.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
cc -std=c11 -O2 -Wall -Wextra -Werror -I Sources/Contour/include \
    Sources/Contour/*.c Tests/*.c -lm -o "$work/test"
"$work/test"
./Tests/AuditTests.sh
if [[ "$(uname -s)" != Darwin ]]; then
    echo "Portable rendering and privacy checks ran. Swift/AppKit checks require macOS."
    exit 0
fi
plutil -lint Packaging/Info.plist
swift build
swift run --skip-build PrismPointer --self-test
