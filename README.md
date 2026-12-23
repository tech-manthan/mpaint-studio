# MPaint Studio

A sketching and painting app for phones, tablets and computers, built with
Flutter on the [MPaint](https://github.com/tech-manthan/mpaint) engine
(Rust, GPU brushes and tiled layers).

> MPaint Studio and MPaint are separate projects from MyPaint and are not
> affiliated with it.

**Status: early test build.** A canvas with pencil, ink, airbrush and charcoal (with paper grain), pen
pressure, eraser, smudge, fill, an eyedropper and colour picker, lasso
selection, moving, turning and resizing a layer or selection, undo and redo,
layers with blend modes, and two-finger zoom and rotate. Tilting the pencil shades with its side. Drawings save by
themselves and reopen with their layers; they can be shared as PNG, JPEG or
OpenRaster (`.ora`, which Krita and MyPaint open with layers). It has not yet
been tested on a real phone or tablet, only on an Android emulator.

## Run it

The app needs the MPaint repository in a folder next to this one. See
[docs/TESTING.md](docs/TESTING.md) for the full steps on Android and iPad.

```sh
git clone https://github.com/tech-manthan/mpaint
git clone https://github.com/tech-manthan/mpaint-studio
mpaint/tool/build_android.sh     # or mpaint/tool/build_ios.sh on a Mac
cd mpaint-studio && flutter run --release
```
