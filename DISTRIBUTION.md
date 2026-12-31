# Distribution review for 1.0.1 (7)

This is an inventory and change record, not a license grant. The source archive contains no license file. The review covers the supplied build 6 tree and the changes below. It cannot establish ownership from file contents alone.

## Source and rights inventory

| Files | Finding |
| --- | --- |
| Package.swift, Packaging/Info.plist, .gitignore | A local Swift executable and C target. No package URLs, binary targets, plugins, bundled frameworks or submodules. The plist references Apple’s standard DTD. No DTD is bundled. |
| App.swift, Controls.swift, Editor.swift, Palette.swift | AppKit, SwiftUI, Combine, ServiceManagement and system APIs. The menu controls use SF Symbols by name at runtime. No symbol files, fonts or screenshots are shipped. The five gradients are numeric color values. |
| AppIcon.swift | A new path defined in code, stroked with the Spectrum gradient. No copied bitmap, symbol, system cursor call or traced path. PNG and ICNS sizes are rendered at build time. The old icon and old release binary are excluded. |
| Cover.swift, Overlay.swift, Pointer.swift, Checks.swift | The app and tests still ask macOS for cursor images at runtime. No cursor images are stored as source assets. The compositor uses QuartzCore and AppKit. Undocumented cursor APIs remain a compatibility and distribution consideration. |
| Sources/Contour, including Contour.h, Contour.c, Ink.c, Motion.c, Recovery.c and Rim.c | Local C implementations of contour distances, ink and edge masks, tracking and retry timing. Only standard headers and math functions. No imported implementation, third-party notice or attribution requirement was identified in the supplied files. |
| Tests/ContourTests.c, InkTests.c, ModeTests.c, AuditTests.sh, Tools/audit.c | Local generated test cases and privacy checks. No downloaded fixtures. The audit helper uses C and POSIX APIs and runs only during packaging or testing. |
| audit.sh, bundle.sh, check.sh, release.sh and Markdown files | Shell scripts call host tools. No tools, toolchain runtimes, private keys, developer certificates or third-party executables included. Documentation links to external sites without bundling their content. |

**Scope of a future dedication.** No bundled third-party component requiring a separate license was identified. Confirm contributor rights and the provenance of any externally supplied code before applying CC0. A dedication can cover only rights held by the person making it. It cannot dedicate Apple’s frameworks, SDK, tools, typefaces, SF Symbols, system pointer artwork or other apps’ cursor images. Those remain subject to their own terms. CC0 does not release patent or trademark rights. Treat older binaries and screenshots separately, particularly the previous system-derived icon.

The background cursor implementation resolves private connection functions, uses SetsCursorInBackground and checks CGCursorIsVisible. These are runtime calls, not redistributed Apple implementations. Review the applicable Apple terms for the intended channel. This project does not claim Mac App Store eligibility. This review is not legal clearance.

- [CC0 scope and limitations](https://creativecommons.org/publicdomain/zero/1.0/)
- [Apple’s SF Symbols guidance](https://developer.apple.com/design/human-interface-guidelines/sf-symbols/)
- [Apple’s developer agreements](https://developer.apple.com/support/terms/)
- [OpenMacApps submission checklist](https://openmacapps.com/submit/)

## Changes since 1.0 build 6

- Updated the bundle version to 1.0.1 build 7, the panel label and the archive name. The bundle identifier, preference keys, settings, login behavior and macOS 14 minimum are unchanged.
- Replaced only the icon generator. A seven-vertex arrow with rounded joins and heavier small-size strokes sits on the black tile. The panel and menu bar use the same drawing code. The live cursor pipeline and original tests are unchanged.
- Added release-only debug suppression. The revised build 7 omits path remapping to preserve Clang module cache references. The audit distinguishes standard Apple tool paths from local paths and reports all matching categories without printing their values. Added audit.sh, Tools/audit.c and Tests/AuditTests.sh. The existing check script runs the new fixtures too. The helper runs outside the app and adds no work to pointer tracking.
- The bundle script strips the staged executable and checks it before signing and again after signature verification. The release script checks even a repacked app, rejects stale versions, skips resource forks, creates a fresh archive and compares the archived executable with the checked copy. Default ad hoc signing is unchanged.
- BUILD.md now starts with a repository checkout and describes local testing and packaging. README.md clarifies architecture availability and links to the build guide. The historical v1.0 notes identify the previous icon in past tense.

Before submitting, publish the reviewed source and your chosen license file yourself. Provide a built app download for each advertised architecture and test a fresh download on a separate Mac.
