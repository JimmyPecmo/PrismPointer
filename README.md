# PrismPointer

Give your Mac pointer a moving gradient. Trace the outline of the arrow, hand or text cursor, or fill the whole shape with color. PrismPointer lives in the menu bar and leaves clicks to macOS.

**macOS 14 Sonoma or later** · **Five editable presets** · **No Accessibility, Screen Recording or Input Monitoring access required**

## Install

1. Open **Releases** on this repository and select the latest release.
2. Under **Assets**, download the PrismPointer app ZIP for your Mac. Choose `arm64` for Apple silicon or `x86_64` for Intel. You can check your chip in **Apple menu → About This Mac**. GitHub’s automatic source archives do not contain the app.
3. Unzip the download, drag **PrismPointer.app** to **Applications**, then open it. If you’re updating, quit the previous copy first.
4. Click the rainbow arrow in the menu bar. The switch turns the effect on or off. Enable **Launch at login** if you want it to start with your Mac.

## Pick a motion

| Mode | What you’ll see |
| --- | --- |
| **Move** | A gradient travels across the cursor in one of eight directions. |
| **Spin** | Colors rotate clockwise or counterclockwise around the center of the visible shape. |
| **Fade** | The entire outline or fill changes color together. |

**Fill cursor** is saved separately for each mode. Try a filled Spin and an outlined Move, then switch between them. Speed, saturation, brightness and the selected gradient carry across all three modes.

## Make a gradient

Click the gear beside the switch or click the gradient strip. Choose one of five slots, starting with **Spectrum**, **Aurora**, **Sunset**, **Orchid** and **Glacier**. Rename any of them and edit its colors in place.

- Select a color circle. Drag on the color pad and hue strip or paste a six-digit hex value such as `#FC468C`.
- Use **+** and **−** to keep between two and eight colors. The arrows move the selected color left or right.
- Increase **Span** for a longer transition from the selected color to the next. The last color blends back into the first.
- Edits appear live. **Done** returns to the main controls. **Cancel** undoes changes made since opening the editor. **Restore preset** resets just the selected slot.

## Privacy and compatibility

PrismPointer draws a transparent, click-through overlay. It uses the pointer’s current position and cursor image locally. It never captures your screen, logs your movement or sends data over the network. macOS manages login item approval separately.

Some system surfaces, including the Dock and the Command-Tab switcher, can keep the native pointer visible. PrismPointer temporarily draws color underneath and retries automatically. During that time, the native outline can show through, the fill may be obscured and alignment can vary slightly. Cursor replacement relies on undocumented macOS behavior that may change with system updates.

To return to the standard pointer, turn off the effect or choose **Quit**. If the menu is inaccessible, quit PrismPointer from Activity Monitor.
