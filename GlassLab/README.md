# PrismPointer Glass Lab

This macOS 26+ experiment tests cursor placement and materials separately from PrismPointer. Quit PrismPointer first. From the repository root with a macOS 26 or newer SDK, run

```sh
bash GlassLab/run.sh
```

Crystal uses transparency and highlights. It leaves the desktop sharp but **does not refract other windows**. Clear and Regular are native glass comparisons. In the initial Clear test on a Mac, the test stripes disappeared under the material. A color change alone does not demonstrate refraction.

System size uses PrismPointer's visible arrow bounds and macOS cursor size preference. The stemless body is wider than a standard arrow of equal height. Turn off System size to choose a height. The arrow tip tracks the click point. Circle tracks by its center. Offset moves the lens aside for comparison.

In aligned Crystal mode, the lab uses PrismPointer's existing cursor cover and watchdog to temporarily hide the system pointer while the panel is visible. This relies on undocumented macOS behavior and may fail, leaving both visible. Other modes keep the system pointer. This test uses one shape across apps and a 60 Hz timer, so it can trail fast movement. It does not capture the screen or save settings.

Turn off Show lens or close the control window to restore the pointer. Quit with Command-Q while Glass Lab is active.

## Glass Lab 3.1 • Optics

Start with the AppKit circle. Move the lens slowly over a stripe in the chart and then over Finder. Compare Reset with Zero bend. Look for displacement of straight lines inside the rim. Toggle Tune material off for an unmodified control. Try Offset if the pointer obscures the center. Uncheck Circle to test the existing SwiftUI arrow separately.

This experiment changes undocumented Core Animation filter inputs on the lab's own material. macOS may ignore or reset them, change their names, or stop supporting them. Before write counts matching properties across detected filters at the start of a tuning pass. It cannot verify rendered pixels. Scale shows the backdrop scale if available. Tuning raises positive scales below 1 to 1, and disabling progressive blur also suppresses edge bleed. Offset starts on to keep the native arrow out of the lens. No adjustable filter means the lab could not locate the expected properties. No screen pixels are requested.

Edge light is a decorative highlight. Keep it off for comparison. The native pointer stays visible throughout Optics mode. Closing the window discards all changes.

### 3.2 • Dome experiment

Dome starts on. Reach is a percentage of half the shorter lens dimension. At 100% the requested inner refraction extends from the rim to the center of the circle. Inner strength scales with radius in this mode. Outer depth stays at 5. Turn Dome off to compare the fixed 10-point depth and unscaled strength from 3.1. Reset restores the Dome defaults.

Move slowly so a stripe crosses halfway between the center and rim. Compare the curvature there with Dome off and on. The center itself can stay stationary by symmetry. Try 125% if the middle still looks flat, or lower Reach if a seam appears. These controls test the native falloff and do not guarantee spherical optics.

### 3.3 • Direction and light (historical)

With Glass Lab active, hold the mouse still over the checkerboard and press Command-B to reverse Inner between +12 and −12. Outer stays fixed. Look for wider squares near the center. Command-L toggles simulated reflections that move with pointer position on the display. The lighting uses no screen pixels. Uncheck Circle to compare the arrow, which still uses a separate SwiftUI rendering path.

### 3.6 • Checking for stale corners

Fixed panel keeps one transparent, click-through window on the active display and moves the small lens inside it. It invalidates the previous and current lens areas. This can cost more graphics memory than the smaller moving panel. Command-P switches between them and rebuilds the lens, so compare repeated movement after switching.

1. Quit regular PrismPointer for the first run. With Glass Lab active, leave Offset on and press Command-S. A cyan stripe crosses the target every four seconds. Hold the lens still. Look for a corner that retains an earlier color after the stripe passes.
2. Move quickly back and forth across the target and stop. Repeat in both panel modes. If the artifact appears, try Command-S before switching panels to see if a moving background clears it.
3. Repeat with Circle off. If the effect only occurs with regular PrismPointer running, note that too. Solid gives a neutral gray background for judging the softer highlight.

No screenshot is required. These are visual tests of the compositor. Filter readback alone cannot confirm that the output updated.

### 3.7 • Edge sampling

Extra margin (Shift-Command-M) requests a larger sampling area on the backdrop layer inside the lens. Margin shows the last observed value before writing, or a dash if unavailable. Native scale (Command-N) leaves the system sampling resolution alone. Both switches rebuild the lens, so compare after moving for a while. A brief improvement directly after switching is inconclusive. If a corner sticks, note the shape, Scale and Margin and whether it clears when Sweep crosses the area.

### 4.0 • Oversized glass

Positive Inner and Outer are restored. Command-G opens the grid. Command-K toggles between a lens drawn at 142% and cropped to its original silhouette, and the original 3.8 geometry. Both use the same positive controls. The arrow expands around an interior point to accommodate its concave edge. The optical center and rim highlights may change. The old direction shortcut is retired.
