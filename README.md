# PrismPointer

[![Listed on OpenMacApps](https://openmacapps.com/badge-large.svg)](https://openmacapps.com/apps/prismpointer/)

Give your Mac pointer a moving gradient. Trace the outline of the arrow, hand or text cursor, or fill the whole shape with color. PrismPointer lives in the menu bar and leaves clicks to macOS.

**macOS 14 Sonoma or later** · **Apple silicon (M-series)** · **Five editable presets** · **CC0-1.0**

No Accessibility, Screen Recording or Input Monitoring permissions required.

## Features

- Three animation modes — Move, Spin and Fade.
- Five customizable gradient presets.
- Outline and full cursor fill options.
- Adjustable speed, saturation and brightness.
- Live gradient editor with hexadecimal color support.
- Automatic cursor shape detection.
- Optional launch at login.
- No external package dependencies.
- Completely local operation.

## Install

1. Open the [latest release](https://github.com/JimmyPecmo/PrismPointer/releases/latest).
2. Under **Assets**, download the PrismPointer application ZIP for Apple silicon.
3. Unzip the download, drag **PrismPointer.app** to **Applications**, then open it. If you're updating, quit the previous copy first.
4. Click the rainbow arrow in the menu bar. The switch turns the effect on or off. Enable **Launch at login** if you want it to start with your Mac.

### Compatibility

| Requirement | Details |
|---|---|
| Operating system | macOS 14 Sonoma or later |
| Published architecture | Apple silicon (ARM64) |
| Accessibility permission | Not required |
| Screen Recording permission | Not required |
| Input Monitoring permission | Not required |
| Internet connection | Not required |

The distributed application is ad hoc signed and has not been notarized by Apple. macOS Gatekeeper may prevent it from opening. You can also build the application directly from source.

## Pick a motion

| Mode | What you'll see |
|---|---|
| **Move** | A gradient travels across the cursor in one of eight directions. |
| **Spin** | Colors rotate clockwise or counterclockwise around the center of the visible shape. |
| **Fade** | The entire outline or fill changes color together. |

**Fill cursor** is saved separately for each mode. Try a filled Spin and an outlined Move, then switch between them. Speed, saturation, brightness and the selected gradient carry across all three modes.

## Make a gradient

Click the gear beside the switch or click the gradient strip. Choose one of five preset slots:

- **Spectrum**
- **Aurora**
- **Sunset**
- **Orchid**
- **Glacier**

Rename any of them and edit its colors in place.

### Editing colors

- Select a color circle. Drag on the color pad and hue strip or paste a six-digit hex value such as `#FC468C`.
- Use **+** and **−** to keep between two and eight colors.
- Use the arrows to move the selected color left or right.
- Increase **Span** for a longer transition from the selected color to the next. The last color blends back into the first.

Edits appear live as you make them.

| Control | Action |
|---|---|
| **Done** | Return to the main controls. |
| **Cancel** | Undo changes made since opening the editor. |
| **Restore preset** | Reset only the selected preset slot. |

## Privacy

PrismPointer draws a transparent, click-through overlay and processes the pointer's current position and cursor image locally.

- No screen recording.
- No cursor movement logging.
- No analytics or telemetry.
- No network communication.
- No account required.

macOS manages login item approval separately.

## Known limitations

Some system surfaces, including the Dock and the Command-Tab switcher, can keep the native pointer visible. PrismPointer temporarily draws color underneath and retries automatically.

During that time, the native outline may show through, the fill may be obscured and alignment may vary slightly.

Cursor replacement relies on undocumented macOS behavior that may change with future system updates.

To return to the standard pointer, turn off the effect or choose **Quit**. If the menu is inaccessible, quit PrismPointer from Activity Monitor.

## Build from source

PrismPointer is written in Swift and C using Swift Package Manager and native macOS frameworks. No external package dependencies are required.

### Requirements

- macOS 14 or later
- Swift 5.9 or newer
- Apple Command Line Tools
- macOS 14 SDK or newer

### Clone and build

```bash
git clone https://github.com/JimmyPecmo/PrismPointer.git
cd PrismPointer
./check.sh
./bundle.sh
```

### Launch

```bash
open dist/PrismPointer.app
```

The build script compiles the application for your current architecture, generates the application icon, performs executable privacy checks and signs the application locally.

See [BUILD.md](BUILD.md) for complete build instructions, testing, packaging and distribution information.

## Feedback

Bug reports, compatibility information and feature suggestions are welcome through [GitHub Issues](https://github.com/JimmyPecmo/PrismPointer/issues).

When reporting a problem, please include your macOS version, Mac architecture, PrismPointer version and steps to reproduce the issue. Remove any personal information from logs before sharing them.

## License

PrismPointer's original source code, documentation and original artwork are released under [CC0 1.0 Universal](LICENSE).

You are free to use, modify, redistribute and commercially use this software without attribution.

Apple-provided system resources and other third-party materials remain subject to their respective terms and rights.

---

PrismPointer is an independent project and is not affiliated with or endorsed by Apple Inc.
