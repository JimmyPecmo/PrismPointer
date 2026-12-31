#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d "${TMPDIR:-/tmp}/prism-privacy.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
cc -O2 -std=c11 -Wall -Wextra -Werror Tools/audit.c -o "$work/audit"
sample="$work/sample"
printf '\000/usr/lib/libSystem.B.dylib\000/System/Library/Frameworks/AppKit.framework/AppKit\000' > "$sample"
"$work/audit" "$sample" >/dev/null
blocked() {
    local status=0
    printf '%b' "$1" > "$sample"
    USER=prism_test_person "$work/audit" "$sample" "Hidden Project" >/dev/null 2>&1 || status=$?
    [[ $status == 1 ]] || { echo "Audit failed to reject fixture" >&2; exit 1; }
}
blocked '\000/Users/example/Downloads/file.o\000'
blocked '\000/custom/mount/Project/Sources/Foo.swift\000'
blocked '\000/Volumes/Drive/project'
blocked '\000/other/Hidden Project/module'
blocked '\000prism_test_person\000'
blocked 'x/\000U\000s\000e\000r\000s\000/\000'
blocked '\000/\000h\000o\000m\000e\000/'
blocked '/\000\000\000t\000\000\000m\000\000\000p\000\000\000/\000\000\000'
clt=/Library/Developer/CommandLineTools
sdk="$clt/SDKs/MacOSX27.3.sdk"
xcode=/Applications/Xcode.app/Contents/Developer
printf '%s\000' "$clt" "$sdk" "$sdk/usr/include/math.h" \
    "$clt/usr/lib/swift/macosx" "$clt/Developer/Library/Frameworks" \
    "file://$sdk/usr/include/stdio.h" "$xcode/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift" \
    "$xcode/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/lib/swift/Foo.swiftinterface" > "$sample"
SDKROOT="$sdk" DEVELOPER_DIR="$clt" "$work/audit" "$sample" >/dev/null
blocked "/custom$clt/SDKs/other"
blocked "$clt-copy/SDKs/other"
blocked "$clt/usr/../../private-build"
blocked "$sdk/.build/release/App"
blocked "$sdk/usr/lib/Personal/Sources/main.swift"
blocked "$sdk /custom/other/Sources/main.swift"
blocked "$sdk/Users/example"
blocked "$sdk/prism_test_person"
blocked "$sdk/Hidden Project"
blocked "$sdk\\000/Library/Developer/Custom/private"
blocked "/Applications/Xcode-copy.app/Contents/Developer"
blocked "/Users/example/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk"
SDKROOT=/custom/sdk blocked '/custom/sdk/usr/lib'
# One diagnostic per category, without exposing any matching string.
printf '%s\000' "$sdk" '/Users/prism_test_person/Hidden Project/.build/release/app' \
    '/Users/prism_test_person/PrivateTwo' '/Library/Developer/Custom' > "$sample"
status=0
HOME=/Users/prism_test_person USER=prism_test_person "$work/audit" "$sample" 'Hidden Project' >"$work/log" 2>&1 || status=$?
[[ $status == 1 ]]
for category in 'account name' 'home directory' 'user-specific path' \
    'absolute project or build reference' 'nonstandard developer or SDK path' \
    'checkout path or supplied private marker'; do
    [[ $(grep -Fxc "  - $category" "$work/log") == 1 ]]
done
if grep -Eq '/|prism_test_person|Hidden Project|PrivateTwo|Custom' "$work/log"; then
    echo 'Diagnostic exposed fixture data' >&2
    exit 1
fi
echo 'Executable privacy fixtures passed.'
