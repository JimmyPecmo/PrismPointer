# PrismPointer Glass Lab

A standalone macOS 26+ experiment. It leaves the system pointer visible and draws a click-through arrow beside it. The existing PrismPointer app and preferences are untouched. Quit PrismPointer first so you can see the experiment on its own.

Run from the repository root with the macOS 26 or newer SDK installed.

```sh
bash GlassLab/run.sh
```

Close the control window to quit. The experiment uses Apple's glass material in a transparent panel. It reads the pointer position and, for System size, the cursor size preference. It does not capture the screen, record input, hide the system cursor, install anything or save settings.

## Test for refraction

1. Leave the large arrow on Clear with tint and glints off. Move across a white line, pause and look at the line just inside the rim. Switch to No glass for comparison. A line that only fades or blurs is not evidence of refraction.
2. Repeat over a Finder window or text in another app with that app in focus. Try the checkerboard, Regular and Circle. If the circle bends lines but the arrow does not, the custom shape may be the limitation.
3. Compare the preview at System size. This estimates the arrow height from the macOS arrow image and size preference. Turn off Offset to align the rounded tip near the real pointer. Clicks always go to the real pointer.
4. Try the optional tint and glints separately. These are decorative. Neither generates distortion. Motion deformation and saved gradient presets are outside this optical test.

The test panel moves at up to 60 updates per second. This is a visual feasibility test, not the final cursor replacement. Native glass appearance can vary with OS version and accessibility settings. If the effect appears opaque, note whether Reduce Transparency is on.
