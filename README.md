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
- **Warp:** bend part of a drawing without redrawing it, with a mesh you
  drag (3, 4 or 5 points a side under More) or with puppet pins: pins you
  leave still hold their part while you drag the others. Perspective pins
  a layer's four corners, to lay a drawing onto a wall, a box or a sign.
- **Pen and shapes:** a Bezier pen (tap for corners, drag for curves, tap
  the first point to close), lines, boxes, ovals, stars and polygons (points
  or sides and a fill under More). They go on a stroke layer, so they stay
  sharp in SVG and PDF and can be changed later with Edit lines.
- **Paper:** draw on fine drawing paper, smooth card, rough watercolour,
  canvas or sanded pastel paper; every brush picks up its texture (how
  strongly under More).
- **Palm rejection:** a resting hand leaves no marks: wide touches, and any
  touch while the pen is down, are ignored, and Pen only lets just the pen
  draw. Both are in More and Settings.
- **Pixel art mode:** brushes paint solid whole pixels, the drawing shows
  sharp pixels and a pixel grid when zoomed in, and animations export as a
  sprite sheet (one PNG with every frame, plus the JSON frame list game
  engines read).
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
- **Text in any language:** type on the drawing in Hindi, English, Bengali,
  Tamil, Telugu, Urdu, Arabic, Hebrew, Thai and many more scripts, shaped
  correctly, with right-to-left text for Urdu, Arabic and Hebrew. Text stays
  editable: pick its layer and open Text again to change the words, font,
  size or colour, even after moving, turning or resizing it.
- **Comics and lettering:** panel layouts, speech, thought and shout
  balloons, Devanagari and ruled writing lines, rangoli and kolam starts,
  a pose figure to draw over, and a 3D reference (head, sphere, cube,
  cylinder, cone, ring) to turn and light, with its shadow, to copy angles
  and light from.
- **Animation:** frames, onion skin, in-between frames, a sound track with
  its wave, GIF, MP4 with sound, APNG, PNG frames, flipbook PDF; timelapse
  of every drawing.
- **Storyboard:** the frames as numbered panels with a shot note and a time
  each, the total running time, a rough video (animatic) that holds each
  panel for its time with the sound under it, and the whole board as one
  picture with the notes.
- **Files:** autosave, version history, a history slider, Recently
  deleted; PNG, JPEG, TIFF, PDF, OpenRaster and Photoshop (with layers, and
  PSD opening); Krita files open with their layers; SVG and PDF with sharp lines from stroke layers; each layer
  as its own PNG; export every drawing at once.
- **Phone as a drawing pad:** draw on a phone or tablet and see it live on
  the computer, over your own Wi-Fi, linked with a 4-digit code.
- **Draw together:** two people on one drawing over the same Wi-Fi, with
  no account and no internet. One starts and shows a 4-digit code; the
  other joins and gets a copy. Strokes (each one as it ends), fills, new
  layers, undo and redo go both ways. Moving, renaming or deleting layers,
  filters, transforms and text stay on the screen they were made on until
  the one who joined taps Get their drawing again. Undo takes back the
  newest step on both screens, whoever made it.
- **Practice:** timed poses (30 seconds to 5 minutes each, a new pose and
  a new layer each time, from the app's own pose figure, so no outside
  pictures) and straight-line and ellipse drills that score each stroke.
- **Your own shortcuts:** set what each key, two-, three- and four-finger
  tap, pen side button and mouse back or forward button does.
- **Friendly:** find any tool or setting by typing, first-use tips, the
  app in 26 languages, light and dark, left-hand layout, large-text and
  screen-reader support, buttons to zoom and turn with one finger.

It builds for Android, iPhone and iPad, Mac, Windows and Linux (see
[docs/TESTING.md](docs/TESTING.md)).

## Languages

The app's screens come in English, Hindi, Bengali, Marathi, Telugu, Tamil,
Gujarati, Kannada, Malayalam, Odia, Punjabi, Urdu, Assamese, Nepali,
Spanish, French, German, Portuguese, Russian, Arabic, Hebrew, Chinese
(simplified), Japanese, Korean, Indonesian and Turkish. Settings > Language
follows the phone by default. Urdu, Arabic and Hebrew lay the screens out
right to left.

**Translations other than Hindi are machine-made and cover the main screens
only** (welcome, toolbars, menus, settings and the common buttons, about 180
texts); everything else shows in English for now. They have not been checked
by a native speaker. To check or add one, edit
[lib/src/l10n_world.dart](lib/src/l10n_world.dart) (one list per language,
in the same order as the English list at the top) or, for Hindi,
[lib/src/l10n_hi.dart](lib/src/l10n_hi.dart).

Fonts: [Inter](https://github.com/rsms/inter),
[Space Grotesk](https://github.com/floriankarsten/space-grotesk) and the Noto
fonts for other scripts ([notofonts](https://github.com/notofonts): Indian
scripts, Arabic, Nastaliq Urdu, Hebrew, Thai, Lao, Khmer, Myanmar, Sinhala,
Georgian, Armenian and Ethiopic), all under the SIL Open Font License 1.1
(see `assets/fonts`). Chinese, Japanese and Korean use the system's own
fonts, which every phone and computer has.

## Run it

The app needs the MPaint repository in a folder next to this one. See
[docs/TESTING.md](docs/TESTING.md) for the full steps on Android and iPad.

```sh
git clone https://github.com/tech-manthan/mpaint
git clone https://github.com/tech-manthan/mpaint-studio
mpaint/tool/build_android.sh     # or mpaint/tool/build_ios.sh on a Mac
cd mpaint-studio && flutter run --release
```
