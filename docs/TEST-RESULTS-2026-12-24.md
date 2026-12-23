# MPaint Studio test results, second run

2026-12-24. **Emulator only** (AVD `Pixel_9a`, Android 15, GPU: Apple M4 over
Vulkan), release APK. No real phone or iPad was tested.

Commits: mpaint `871be71`, mpaint-studio `e762b65`. Built with NDK 28.2.13676358.
Input was injected with `adb shell input`.

## Automated tests

| Suite | Result |
|---|---|
| `cargo test --workspace` | pass |
| mpaint Flutter package, including the two engine tests run against a Mac build | 10 passed |
| mpaint-studio `flutter analyze` | no issues |
| mpaint-studio `flutter test` | 3 passed |

## Worked in the app

- Charcoal brush and the brush settings panel (opened, sliders not changed).
- Fill inside a closed shape.
- Lasso selection; painting is limited to the selection.
- Moving a selection and applying it.
- Smudge (see below).
- Eyedropper picking a colour from the canvas.
- Drawing restored after a force-stop.
- New drawing, "My drawings", reopening a saved drawing.
- Share as PNG opens the share sheet with the right image.
- Landscape layout, with all tools visible.
- No crashes (crash log empty).
- The canvas no longer sits under the size slider or toolbars (reported in the
  first run).

## Problems found

1. **Move and selection bars are wider than a 1080 px phone.** "Apply" and
   "Deselect" are clipped at the right edge, and "Done" is off screen.
2. **The timing box draws over other controls:** those bar buttons, the colour
   panel's eyedropper, and the colour palette (both orientations). Taps pass
   through it, but the controls are hard to see.
3. **The colour palette wraps to two rows in portrait**, leaving "+" alone on
   the second row and overlapping the bottom of the size slider.
4. **Only the four brushes show in the tool row in portrait.** Eraser, smudge,
   lasso, move and fill need a sideways scroll, with no hint that it scrolls.

## To check by hand

- Smudge at size 37 dragged across a filled edge smeared the colour only a
  short way, much less than the drag. It may be intended.

## Timing (app's timing box)

| Moment | Input to frame, ms (max) |
|---|---|
| Charcoal stroke | 10.0 (29.7) |
| After drawing a box with ink | 7.5 (12.2) |
| After smudging | 46 to 56 (87 to 107) |

Emulator numbers with injected input. They don't show how it feels on a device.

## Not tested

- Pressure, tilt, two-finger gestures, palm rejection, stylus eraser end.
- Eraser and layer controls in this build, including rename.
- Brush setting sliders; lasso add, take away, invert, clear and select all;
  rotating or resizing a selection.
- Sharing as transparent PNG, JPEG and OpenRaster.
- Frame rate.
- iPad: Xcode is still not installed.
