# Building PrismPointer 1.0.1 (build 7)

Use a logged-in macOS 14 or later desktop, Apple Command Line Tools with Swift 5.9 or newer and the macOS 14 SDK or newer. Install the tools with `xcode-select --install` if needed. Local builds, tests and packaging need no paid developer account, Xcode IDE or external packages.

## Check out the source

Once the source is public, clone the repository. For a reproducible release, check out the desired published tag or commit before building. If you already have the source, start in the directory containing Package.swift.

```sh
git clone https://github.com/JimmyPecmo/PrismPointer.git
cd PrismPointer
swift build
./check.sh
swift run -c release
```

Quit any previous copy first. Use Quit or Control-C before launching another copy. Launch at login appears only in the bundled app.

## Build the standalone app

```sh
./bundle.sh && open dist/PrismPointer.app
```

The script builds for your current architecture and exports the independent vector icon as a ten-size ICNS and `dist/AppIcon.png`. It stages a copy, strips debug and local symbols, audits that executable, signs it locally, checks the signature and audits again before replacing the previous bundle. Move the app to Applications before enabling login.

## Test and package

```sh
./release.sh
./audit.sh dist/PrismPointer.app/Contents/MacOS/PrismPointer
codesign --verify --strict --verbose dist/PrismPointer.app
```

The release script runs checks and bundling, verifies the version and executable, then creates `dist/PrismPointer-1.0.1-arm64.zip` or its Intel equivalent. It checks ZIP integrity and compares the archived executable byte for byte with the audited file. Use `./release.sh --repack` only for an existing signed 1.0.1 build 7. No script publishes or submits the app.

**Distribute only the staged app or its verified archive.** SwiftPM caches, debug builds, object files and dSYMs may contain source paths. Release compiler flags request reduced debug data. Prefix remapping is omitted so dsymutil can find cached Clang modules (.pcm) at their real locations. The staged executable is stripped before inspection. The audit scans raw bytes and wide ASCII text for local roots, account names, current paths and build locations. Supply additional literal private markers as extra arguments to audit.sh. A match or scanner error stops packaging. Check for a custom toolchain path or a name collision, then rebuild in a clean checkout. The scanner cannot prove the absence of arbitrary encoded data or identify every possible personal name.

Standard Apple Command Line Tools and Xcode SDK paths are allowed. User paths, account names, build markers and explicit private markers are checked independently, even in files with valid system references. A rejection lists all matching categories once without showing the values. Exit status 1 indicates a privacy match and 2 indicates a scanner input or processing error.

If upgrading from the earlier build 7 source, start in a fresh checkout or run `swift package clean` once before rebuilding. If missing module warnings persist, check `xcode-select -p` and `xcrun --sdk macosx --show-sdk-path` for a consistent tools installation. The scripts do not suppress warnings or delete shared caches.

The default ad hoc signature needs no account. Gatekeeper may reject a downloaded copy, so test a fresh download separately. The final Gatekeeper assessment is informational. A Developer ID signature is optional via `SIGNING_IDENTITY` and may identify its owner in certificate metadata. See [Apple’s distribution guidance](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) for notarization. Only advertise builds you tested.

## Checks and recovery

`./check.sh` runs C tests for masks, fill, tracking and recovery, plus privacy fixtures. On macOS it also validates the plist, builds Swift and runs AppKit checks for palettes, saved settings, icon output, cursor shapes, hotspots, animation and simulated hide failures. The tests never hide the system cursor.

For a manual check, edit a preset, toggle Fill in two modes, and relaunch. Verify settings persist. Try Cancel after editing several slots. Check the arrow, I-beam and hands at normal and enlarged sizes. Move over Dock icons and through the Command-Tab switcher, then return to the desktop. Check Command-Shift-4 crosshairs and press Escape. Confirm the system cursor returns when you quit.

Run `swift run -c release PrismPointer --diagnostics` to log changes between actual and fallback drawing without logging coordinates or images. The overlay requests the display’s maximum refresh rate and uses bounded motion prediction. Actual timing and alignment depend on the display and compositor.

The app reads the system pointer size preference, samples `NSCursor.currentSystem`, checks the legacy `CGCursorIsVisible` export and uses the private `SetsCursorInBackground` property on its own connection. These mechanisms may change. If replacement fails, a filled backing appears below the native cursor. The arrow backing gets a small upward and leftward correction. This cannot recolor a native white edge. The app leaves macOS pointer settings untouched.

A watchdog tries to restore the native pointer after a half-second stall. To quit all running copies from Terminal, use `killall -TERM PrismPointer`. To start with the effect off, run `swift run -c release PrismPointer --safe-mode`.
