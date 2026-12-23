# Testing MPaint Studio on your phone or iPad

This is the device test from the architecture plan: does drawing feel instant
and smooth on a real Android phone or tablet and on an iPad? Everything here
runs on a Mac. A Claude Code session on the Mac can follow these steps for you.

## 1. Install once

| What | How |
|---|---|
| Xcode (for iPad) | The full Xcode app from the Mac App Store, not only the Command Line Tools. Open it once and accept its licence |
| Homebrew | https://brew.sh |
| Rust | `curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \| sh` |
| Flutter 3.50 | `brew install --cask flutter` (check with `flutter --version`) |
| CocoaPods (for iPad) | `brew install cocoapods` |
| Android Studio (for Android) | https://developer.android.com/studio, then in **Settings > Languages & Frameworks > Android SDK > SDK Tools** tick **NDK (Side by side)** |

Then run `flutter doctor` and fix anything it marks red for the platform you
test.

## 2. Get both repositories side by side

MPaint Studio uses the MPaint engine from a folder next to it. The engine
repository is private, so sign in to GitHub first (`gh auth login`, or
GitHub Desktop).

```sh
mkdir -p ~/dev && cd ~/dev
git clone https://github.com/tech-manthan/mpaint
git clone https://github.com/tech-manthan/mpaint-studio
```

You should now have `~/dev/mpaint` and `~/dev/mpaint-studio`.

## 3a. Android phone or tablet

```sh
rustup target add aarch64-linux-android x86_64-linux-android
cargo install cargo-ndk
~/dev/mpaint/tool/build_android.sh
```

The script finds a working NDK by itself and prints which one it uses. It
skips NDK folders that are broken (an NDK 30 download on macOS left a folder
without `source.properties`). To choose one yourself:
`export ANDROID_NDK_HOME=~/Library/Android/sdk/ndk/28.2.13676358`.

For the Android emulator, start it from Android Studio's Device Manager
instead of plugging in a device, then run the same `flutter run` command.
The emulator checks that everything works, but its speed and timing numbers
say little about a real device, and it can't test pressure, tilt, palm
rejection or multi-finger gestures: a mouse has no pressure and `adb` can't
send it. Those need a real phone or tablet with a stylus.

On a real device, turn on **Developer options > USB debugging** (tap **Build
number** seven times in **Settings > About**), plug it in, then:

```sh
cd ~/dev/mpaint-studio
flutter run --release
```

## 3b. iPad (or iPhone)

```sh
rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios
~/dev/mpaint/tool/build_ios.sh
cd ~/dev/mpaint-studio && flutter pub get
open ios/Runner.xcworkspace
```

In Xcode, select **Runner**, then **Signing & Capabilities**: tick
**Automatically manage signing** and pick your Apple ID as **Team** (add it in
**Xcode > Settings > Accounts** if it isn't there). If Xcode says the bundle
identifier is taken, change it to something of your own, such as
`com.yourname.mpaintstudio`.

On the iPad, turn on **Settings > Privacy & Security > Developer Mode**. Plug
it in, then:

```sh
flutter run --release
```

The first time, the iPad asks you to trust the developer: **Settings >
General > VPN & Device Management**. With a free Apple ID the app stops
opening after 7 days; run the last command again to reinstall it.

Always test with `--release`: debug builds are much slower.

## 4. What to check

Keep **Show timing** on (in the ⋯ menu). It shows the GPU in use and the
engine's own timing.

| Check | Good result |
|---|---|
| Lag | The line stays right under the pen tip when you draw fast. Compare with Notes on iPad or Samsung Notes. |
| Smoothness | No stutter while drawing or zooming; 120 Hz screens should feel as smooth as scrolling. |
| Input to frame | On a real device, under about 20 ms on average on a 60 Hz screen and about 12 ms on 120 Hz. It counts from the engine getting the pen sample to the frame being handed to the screen, including **waiting for the screen**, which is shown on its own line. Emulator numbers don't count. |
| Pressure | Light touches draw thin and pale lines with the pencil, firm ones thick and dark. |
| Tilt | Tilting the pencil flattens its tip, for shading with the side of it. |
| Palm | With a stylus, a resting palm leaves no marks after the pen has touched once. |
| Gestures | Two fingers move, zoom and rotate; a two-finger tap undoes, three fingers redo. |
| Eraser | The eraser button, or the eraser end of a stylus, removes paint; undo brings it back. |
| Layers | Add a layer, paint on it, change its opacity and blend mode, move it, hide it, undo each step. |
| Big brush | The airbrush at size 300 stays smooth. |
| Selection | The dashed-square button: draw a loop to select inside it. Strokes, the eraser, smudge and fill then stay inside; the bar's Clear empties it, Invert flips it, Deselect frees the whole canvas. The plus and minus buttons add or take away with the next loop. With a selection, the four-arrow button moves only what is selected, and the dashed line follows. |
| Move layer | The four-arrow button: drag moves the selected layer, two fingers turn and resize it, Apply keeps it (undo takes it back), Cancel or undo drops it. The edges stay smooth after a turn. |
| Fill | The bucket button, then a tap inside a closed shape, fills it with the colour; no white rim is left inside the lines. Undo removes it. Two fingers still move the canvas. |
| Colours | The + at the end of the palette opens a full colour picker. Colours you paint with show up as recent ones. The dropper button picks a colour from the drawing; it turns itself off when you lift the pen. |
| Brush settings | Tap the brush in use again: sliders for opacity, flow, hardness, smoothing and grain, and switches for pressure. Reset brings the brush back. |
| Smudge | The hand button drags the paint under the brush along the stroke and blends colours; undo brings the old paint back. It should keep up with a fast stroke. |
| Grain | Charcoal (and lightly the pencil) shows paper grain that stays fixed to the canvas, not to the pen: going over the same spot builds the colour up in the grain's tops first. |
| Saving | Draw, close the app fully, open it again: the drawing comes back with its layers. **New drawing** and **My drawings** (⋯ menu) switch between drawings. Undo history starts fresh after reopening. |
| Rename | Long-press a layer in the layers panel to rename it; the name survives closing the app. |
| Export | **Share as PNG**, **JPEG** and **with layers (OpenRaster)** open the share sheet. The `.ora` file opens in Krita or MyPaint on a computer with its layers. |


To measure the real pen-to-pixel delay, film the pen tip with a phone in
240 fps slow motion while drawing fast, and count frames between the tip and
the end of the line (each frame is about 4 ms).

Results so far are in [TEST-RESULTS.md](TEST-RESULTS.md).

## 5. Report back

For each device, send the model, the GPU line and the two timing numbers from
the box, and a short video or a note on anything that felt slow, jumped or
drew in the wrong place.
