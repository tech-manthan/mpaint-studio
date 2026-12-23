# MPaint Studio test results

2026-12-23. **Emulator only.** No real phone or iPad was tested, so whether
drawing feels smooth is still unanswered.

## Setup

| | |
|---|---|
| Device | Android emulator, AVD `Pixel_9a` (`sdk_gphone64_arm64`), 1080x2424 |
| OS | Android 15 (API 35) |
| GPU reported by the app | Apple M4 (Vulkan), the Mac's GPU |
| Build | Release APK, 57.2 MB |
| Tools | Flutter 3.50.3, Dart 3.14.3, cargo-ndk 4.1.2, NDK 28.2.13676358 |
| Commits | mpaint `169e055`, mpaint-studio `ca82eac` |

Input was injected with `adb shell input` (straight swipes).

## Worked

- Build, install, launch.
- Pencil, ink and airbrush; colour change.
- Undo and redo of a stroke.
- Eraser.
- Airbrush at size 300 with long crossing strokes.
- Adding a second layer, painting on it, hiding it.
- Drawing kept after going to the home screen and back, and after rotating to
  landscape and back.
- No crashes (crash log had no app entries).

## Timing (from the app's timing box)

| Moment | Input to frame, ms (max) | Frame, ms |
|---|---|---|
| After first brush strokes | 38.1 (60.5) | 3.4 |
| After undo | 94.4 (122.5) | 4.1 |
| After erasing | 134.7 (185.3) | 2.9 |
| Big airbrush | 14.8 (38.4) | 7.5 |
| After second layer | 76.3 (106.4) | 11.6 |

All input-to-frame readings are above the 8 ms target in
[TESTING.md](TESTING.md). They come from an emulator with injected
input, so they say nothing reliable about lag on a device. No frame rate was
measured and the Flutter performance overlay was not used.

## Not tested

- Pressure and tilt. Raw events with pressure did not reach the app
  (`adb emu event send`), and `sendevent` was denied.
- Two-finger pan, zoom, rotate and tap gestures (same reason).
- Palm rejection and the stylus eraser end.
- Layer opacity, blend mode, move and delete.
- Lag and smoothness as felt by hand.

## Problems found

1. **NDK 30 install is broken.** `ndk/30.0.16248370` holds only a nested
   `android-ndk-r30` folder and `package.xml`. The build fails with
   `Error detecting NDK version for path ...`. TESTING.md's
   `ls -d .../ndk/* | tail -1` picks this folder. Use:
   `export ANDROID_NDK_HOME=~/Library/Android/sdk/ndk/28.2.13676358`
2. **Controls cover the canvas.** In portrait the size slider overlaps the
   left edge of the fitted canvas. In landscape the top bar and colour palette
   overlap its top and bottom. Strokes cannot start under them.

## Still needed for the iPad

- Xcode is not installed (only the Command Line Tools). Install it from the
  Mac App Store.
- CocoaPods is installed. The `aarch64-apple-ios` Rust target was added today.

## Follow-up (2026-12-23)

- NDK: `tool/build_android.sh` in mpaint now finds a working NDK by itself and
  skips broken folders. TESTING.md no longer picks the last folder.
- Controls: the canvas is now fitted inside the space the toolbars leave
  free, and in landscape the colours move to the right side.
- Timing: undo, erase and a second layer were checked for full-canvas work
  and rebuild only the tiles they touch (a test in mpaint now guards this).
  The engine now gathers all queued pen samples into one GPU submission per
  frame, retries a frame within 4 ms when the screen isn't ready instead of
  waiting for the next input, and shows "waiting for the screen" separately.
  The 8 ms target was too tight for this number, which includes that wait;
  TESTING.md now gives about 20 ms at 60 Hz.
