# MPaint Studio

A sketching and painting app for phones, tablets and computers, built with
Flutter on the [MPaint](https://github.com/tech-manthan/mpaint) engine
(Rust, GPU brushes and tiled layers).

> MPaint Studio and MPaint are separate projects from MyPaint and are not
> affiliated with it.

**Status: feature-complete test build, not yet tried on a real phone or
tablet** (only an Android emulator so far).

What's in it, simple options first and everything else one tap away under
More (or always open, with a switch in Settings):

- **Drawing:** 40 brushes in groups, brush search and your own brushes,
  pen pressure with a curve you can tune, smudge, clone, fill that closes
  small gaps in line art, eraser, stroke prediction, symmetry, QuickShape,
  liquify, and real wet watercolour that flows and dries with dark edges.
- **Brush maker:** pick a tip shape or make one from a picture, then tune
  it; import Photoshop (.abr) and Procreate (.brush, .brushset) brushes.
- **Editable lines:** stroke layers keep every line, so you can pick one
  later and move, bend, recolour, thicken, smooth or delete it.
- **Guides:** grid, isometric, 1, 2 and 3-point perspective, ruler and
  ellipse ruler, all with snapping; tile mode for seamless patterns.
- **Layers:** blend modes, groups, masks, clipping, alpha lock, layer comps
  (saved sets of which layers show), lasso, magic wand and same-colour
  selection, move, turn, flip; a mirrored view to check the drawing;
  adjustment layers (curves, hue, levels, gradient map and more) that you
  can change or remove later without touching the paint.
- **Colour:** wheel, RGB/HSB/Lab/CMYK, colour names, harmonies, palettes
  in and out or made from a photo or the drawing, colour-blind and greyscale
  preview; print-ready colour: a CMYK print preview with a built-in press
  profile or your print shop's .icc profile, colours print can't show
  marked, and CMYK TIFF export.
- **Looks:** hue, levels, colour balance, gradient map, blurs,
  sharpen, noise, pixelate, halftone, glitch, glow, posterize, patterns,
  watercolour edges, thick paint.
- **Comics and lettering:** panel layouts, speech, thought and shout
  balloons, Devanagari and ruled writing lines, rangoli and kolam starts,
  a pose figure to draw over, and a 3D reference (head, sphere, cube,
  cylinder, cone, ring) to turn and light, with its shadow, to copy angles
  and light from.
- **Animation:** frames, onion skin, in-between frames, a sound track with
  its wave, GIF, MP4 with sound, APNG, PNG frames, flipbook PDF; timelapse
  of every drawing.
- **Files:** autosave, version history, a history slider, Recently
  deleted; PNG, JPEG, TIFF, PDF, OpenRaster and Photoshop (with layers, and
  PSD opening); SVG and PDF with sharp lines from stroke layers; each layer
  as its own PNG; export every drawing at once.
- **Phone as a drawing pad:** draw on a phone or tablet and see it live on
  the computer, over your own Wi-Fi, linked with a 4-digit code.
- **Friendly:** find any tool or setting by typing, first-use tips, Hindi
  and English, light and dark, left-hand layout, large-text and
  screen-reader support, buttons to zoom and turn with one finger.

It builds for Android, iPhone and iPad, Mac, Windows and Linux (see
[docs/TESTING.md](docs/TESTING.md)).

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
