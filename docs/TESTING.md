# Testing MPaint Studio on your phone or iPad

This is the device test from the architecture plan: does drawing feel instant
and smooth on a real Android phone or tablet and on an iPad? Everything here
runs on a Mac. A Claude Code session on the Mac can follow these steps for you.

## 1. Install once

| What | How |
|---|---|
| Xcode (for iPad) | Mac App Store, then open it once and accept its licence |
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
export ANDROID_NDK_HOME="$(ls -d ~/Library/Android/sdk/ndk/* | tail -1)"
~/dev/mpaint/tool/build_android.sh
```

Turn on **Developer options > USB debugging** on the device (tap **Build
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
| Input to frame | Under about 8 ms on average in the timing box. This is engine time only; the screen adds its own delay on top. |
| Pressure | Light touches draw thin and pale lines with the pencil, firm ones thick and dark. |
| Tilt | Tilting the pencil flattens its tip, for shading with the side of it. |
| Palm | With a stylus, a resting palm leaves no marks after the pen has touched once. |
| Gestures | Two fingers move, zoom and rotate; a two-finger tap undoes, three fingers redo. |
| Eraser | The eraser button, or the eraser end of a stylus, removes paint; undo brings it back. |
| Layers | Add a layer, paint on it, change its opacity and blend mode, move it, hide it, undo each step. |
| Big brush | The airbrush at size 300 stays smooth. |


To measure the real pen-to-pixel delay, film the pen tip with a phone in
240 fps slow motion while drawing fast, and count frames between the tip and
the end of the line (each frame is about 4 ms).

## 5. Report back

For each device, send the model, the GPU line and the two timing numbers from
the box, and a short video or a note on anything that felt slow, jumped or
drew in the wrong place.
