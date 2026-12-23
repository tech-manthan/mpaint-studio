# MPaint Studio

A sketching and painting app for phones, tablets and computers, built with
Flutter on the [MPaint](https://github.com/tech-manthan/mpaint) engine
(Rust, GPU brushes and tiled layers).

> MPaint Studio and MPaint are separate projects from MyPaint and are not
> affiliated with it.

**Status: early test build.** A canvas with pencil, ink, airbrush and
charcoal (with paper grain), pen pressure and tilt, eraser, smudge, fill, a
colour picker with touch-and-hold colour picking, lasso selection, moving,
turning, resizing and flipping a layer or selection, undo and redo, layers
with blend modes, and two-finger zoom and rotate. New drawings come in four
sizes and four paper colours. Drawings save by themselves and can be shared
as PNG, JPEG, OpenRaster (`.ora`, which Krita and MyPaint open with
layers) or Photoshop (`.psd`, with layers). The look is "Paper and ink", in light and dark, with layouts for
phones, phones on their side, tablets and computers (a menu bar, keyboard
shortcuts, and brush, colour and layers always open on the side), and a
left-hand setting. It builds for Android, iPhone and iPad, and Mac (see
[docs/TESTING.md](docs/TESTING.md)); Windows and Linux come later. It has not
yet been tested on a real phone or tablet, only on an Android emulator.

Fonts: [Inter](https://github.com/rsms/inter) and
[Space Grotesk](https://github.com/floriankarsten/space-grotesk), both under
the SIL Open Font License 1.1 (see `assets/fonts`).

## Run it

The app needs the MPaint repository in a folder next to this one. See
[docs/TESTING.md](docs/TESTING.md) for the full steps on Android and iPad.

```sh
git clone https://github.com/tech-manthan/mpaint
git clone https://github.com/tech-manthan/mpaint-studio
mpaint/tool/build_android.sh     # or mpaint/tool/build_ios.sh on a Mac
cd mpaint-studio && flutter run --release
```
