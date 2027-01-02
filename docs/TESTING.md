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

## 3c. Mac

This needs the full Xcode from the App Store (the command line tools alone
are not enough), opened once so it can finish installing.

```sh
rustup target add aarch64-apple-darwin x86_64-apple-darwin
~/dev/mpaint/tool/build_macos.sh
cd ~/dev/mpaint-studio && flutter run -d macos --release
```

The window opens in the computer layout: menus at the top, tools on the
left, brush, colour and layers on the right. A window narrower than 1100
points switches to the tablet layout.

To check on the Mac: drawing with the mouse or a drawing tablet, scroll to
move the canvas, Ctrl or Command and scroll to zoom, Space and drag to move,
a trackpad pinch to zoom and turn, the keys (press **?** for the list), each
menu, and Share. Note how fast the line follows the pointer.

Always test with `--release`: debug builds are much slower.

## 3d. Linux

Needs the GTK development files (on Ubuntu: `sudo apt install libgtk-3-dev
ninja-build clang cmake`). From the folder with both repositories:

```
mpaint/tool/build_linux.sh
cd mpaint-studio
flutter run -d linux --release
```

The app opens in a window with the computer layout. On Linux the engine
draws each frame into memory and Flutter copies it to the screen, so it is a
little slower than on phones; a mouse or a drawing tablet both work.

## 3e. Windows

Needs Visual Studio 2022 with "Desktop development with C++", Rust (the
MSVC toolchain) and Git for Windows. In Git Bash, from the folder with both
repositories:

```
mpaint/tool/build_windows.sh
cd mpaint-studio
flutter run -d windows --release
```

The Windows build has only been compiled on GitHub; nobody has opened it on
a Windows computer yet.

## 4. What to check

The first time the app opens it asks how you draw (pen or finger) and with
which hand. Turn on **Show timing** in the ⋯ menu: a small box at the top
shows the engine's own timing.

| Check | Good result |
|---|---|
| Lag | The line stays right under the pen tip when you draw fast. Compare with Notes on iPad or Samsung Notes. |
| Keeping up | Draw fast circles: the line's end stays close to the pen tip and doesn't overshoot past where the pen stops or jump on sharp turns. Settings, Keep the line up with the pen, turns the guess off to compare. |
| Smoothness | No stutter while drawing or zooming; 120 Hz screens should feel as smooth as scrolling. |
| Pen to screen | On a real device, under about 20 ms on average on a 60 Hz screen and about 12 ms on 120 Hz. Emulator numbers don't count. |
| Pressure | Light touches draw thin and pale lines with the pencil, firm ones thick and dark. |
| Tilt | Tilting the pencil flattens its tip, for shading with the side of it. |
| Palm | With a stylus, a resting palm leaves no marks after the pen has touched once. |
| Gestures | Two fingers move, zoom and rotate; a two-finger tap undoes, three fingers redo. A four-finger tap hides all the bars, and another brings them back. |
| Shapes | Draw a wobbly line, circle or box and keep the pen still for half a second before lifting: it turns neat ("Straight line", "Ellipse" or "Box" shows for a moment), and a line's end keeps following the pen. A scribble stays as drawn. Settings can turn this off. |
| Symmetry | ⋯ menu, Symmetry: pick Four ways or Radial and draw; every stroke repeats round the middle, and faint blue lines show where. One undo takes the whole stroke back. Smudge strokes don't repeat. |
| Adjust | ⋯ menu, **Adjust colours and filters** (Ctrl U on a computer): pick one, move a slider and let go; the drawing shows the change. **Apply** keeps it, **Cancel** or the back arrow takes it away, and Undo removes an applied one. With a selection, only the selected part changes. |
| Magic wand | Lasso tool, then the wand button (W on a computer): tap a colour and the area around it is selected, with dashed edges. The feather button softens the edge. |
| Gradients | Fill tool, then the straight or round gradient button: drag across the drawing; the colour in use fades to clear along the line. |
| Text | ⋯ menu, **Add text** (T on a computer): type in English or Hindi, pick a font (two have Hindi letters of their own), size, alignment and bold, then **Add to the drawing**. The text lands on a new layer in the middle, ready to drag, turn and resize; Apply sets it. **Add a font file** loads your own .ttf or .otf. |
| Pictures | ⋯ menu, **Import a picture** (File menu on a computer): pick a photo or image; it lands on a new layer, shrunk to fit if it is bigger than the drawing, ready to move. |
| Open a file | My drawings, folder button at the top: pick a Photoshop (.psd), OpenRaster (.ora), MPaint, PNG or JPEG file. It opens as a new drawing with its layers (Photoshop layer masks are applied to the paint; groups open as their layers). |
| My drawings | Hold a drawing (or tap its ⋯ button, or right-click on a computer): **Rename**, **Make a copy**, **Version history** (a copy is kept about every ten minutes while you draw; opening one makes a new drawing), **Delete**. Deleted drawings wait in **Recently deleted** (trash button at the top) for 30 days. |
| Masks and groups | Layers panel, pick a layer: **Add a mask** (circle-in-square button). Paint on the mask to hide parts of the layer (it shows red while you paint), erase to bring them back; the small dark chip on the layer's row switches between the layer and its mask. **Put in a new group** makes a group; tap its name to fold it, hold to rename, the eye hides the whole group, and the Group slider sets its opacity. |
| Liquify | ⋯ menu, **Liquify** (Layer menu or Ctrl Shift X on a computer). Drag over the drawing: Push moves paint along, Twirl, Pinch and Swell work while you hold still, Restore brings it back. Size and Strength sliders; **Done** keeps it (one undo), the cross cancels. |
| Ruler and 3-point | ⋯ menu, **Drawing guides**, pick **Ruler** or **Three-point perspective**. Drag the blue dots on the drawing to place them. Strokes started near the ruler run right along it. |
| Reference | ⋯ menu, **Reference** (View menu on a computer). A small window shows the whole drawing, kept up to date, or a picture you pick. Drag its top bar to move it and its corner to resize it. |
| Animation | ⋯ menu, **Animation** (View menu on a computer). Each layer is a frame, bottom first. Draw, tap **+** for a new frame: the frame before shows faint red and the one after faint green (onion skin button turns this off). Play loops the frames at the speed shown (tap it to change). Share or export then offers **Animation (.gif)** and, on phones and Macs, **Animation video (.mp4)**. |
| Guides | ⋯ menu, **Drawing guides**: Grid, Isometric, One-point or Two-point perspective show faint lines. With **Snap strokes to the guides** on, a wobbly stroke comes out straight along the nearest guide line (or toward a vanishing point). |
| Hold to pick | Touch and hold still on the drawing for about half a second: the colour under your finger becomes the brush colour, and nothing is drawn. It can be turned off in Settings. |
| Bars | On a phone in portrait the tools sit at the bottom and the size and opacity sliders on the side; in landscape the tools are on the left; on a tablet the tools are at the top. Nothing covers the canvas edges you need, and every button is reachable. |
| Left hand | Settings, Hand you draw with: Left moves the sliders to the other side. |
| Hindi | Settings, Language: हिन्दी switches the screens to Hindi at once, English switches back, Follow the phone uses the phone's language. Check that nothing is cut off or overlaps. A few messages with numbers in them stay in English for now. |
| Light and dark | ⋯ menu, Dark look, or Settings, Look: the whole app switches. |
| New drawing | ⋯ menu, New drawing: pick Square, Phone wallpaper, A4 page or Wide, and a paper colour. The canvas has that size and paper. |
| Paper | Layers panel, the ⋯ on the Paper row changes the paper colour of the drawing. It is saved with it. |
| Brushes | Tap the brush button again for the list: 40 brushes in five groups (Sketching, Inking, Painting, Airbrush, Texture), each with a stroke picture. Each should feel different: the flat brush and brush pen turn with the stroke, spray paint, stipple, splatter, sponge, sparkle, grass and leaves throw dots, blades or leaves around the line; the palette knife lays a thin flat blade of paint. The sliders button opens a brush's settings (Stroke, Tip, Pen, Random). Reset brings it back. |
| Eraser | The eraser button, or the eraser end of a stylus, removes paint; undo brings it back. |
| Smudge | The hand button drags the paint under the brush along the stroke and blends colours; undo brings the old paint back. It should keep up with a fast stroke and carry the colour well along it. |
| Fill | The bucket button, then a tap inside a closed shape, fills it with the colour; no white rim is left inside the lines. |
| Colours | The colour circle at the top opens the picker: a square, a hue strip, a hex box, recent colours and a palette. The dropper there picks from the drawing. |
| Layers | Add a layer, paint on it, change its opacity and blend mode, rename it, duplicate it, move it up and down, hide it, delete it, undo each step. |
| Clipping and lock | Paint a shape, add a layer above, turn on **Clip to the layer below** and paint across: colour shows only on the shape. On a layer with paint, **Paint only on what is there** lets you recolour it without going outside. Both survive saving, and the Photoshop export keeps them. |
| Selection | The lasso button: draw a loop to select inside it. Strokes, the eraser, smudge and fill then stay inside. The bar has new, add and take away, invert, clear what is selected, deselect and Done. |
| Move | The four-arrow button: drag moves the layer (or the selection), two fingers turn and resize it, the flip button mirrors it, Apply keeps it (undo takes it back), the cross cancels it. |
| Timelapse | Draw a few strokes, then ⋯ menu, **Watch timelapse**: it plays the drawing being made. Share or export, **Timelapse video (.mp4)** makes a video of about 20 seconds and opens the share sheet. Settings, Record a timelapse turns it off. |
| Saving | Draw, close the app fully, open it again: the drawing comes back with its layers. **My drawings** shows them all with small pictures. |
| Share | ⋯ menu, Share or export: PNG, PNG without paper, JPEG, or with layers as OpenRaster (opens in Krita or MyPaint) or Photoshop (opens in Photoshop, Procreate, Affinity or photopea.com with every layer). |
| Brush maker | Brush settings, More, Tip: pick a tip shape, or Make a tip from a picture. Save it as one of My brushes and it keeps its tip. Import brushes takes a Photoshop .abr or a Procreate .brush or .brushset file. |
| Adjustment layers | Layers, Add an adjustment layer (or search for it): pick Curves, drag the curve, keep it. The drawing below changes; hide the layer and it goes back; Change the adjustment edits it later. |
| Phone as a drawing pad | Needs a computer and a phone on the same Wi-Fi. On the computer: View, Phone as a drawing pad. On the phone: More, Use as a drawing pad, pick the computer (or type its address) and the 4-digit code. Draw on the phone: the line appears on the computer with the brush chosen there, and the phone shows the drawing. Undo and redo on the phone work on the computer. |
| Print-ready colour | Search for Print preview: Printed and What changes show how the drawing may print; bright screen colours are marked. More, Use a print shop's profile takes their .icc file. Save for print makes a CMYK TIFF. |
| SVG and PDF | Add a stroke layer, draw, then Share, More formats, SVG with sharp lines or PDF with sharp lines. Zoom far in on the file in a browser or PDF viewer: the lines stay sharp. |
| 3D reference | View (or More), 3D reference: drag to turn the head, the sun button then moves the light, the shapes and looks change at the bottom, the picture button puts the view on a new layer. |
| Text in any language | Text (T): type in Hindi, Bengali, Tamil, Urdu or Arabic. Letters join and sit correctly, and Urdu, Arabic and Hebrew run right to left. Fonts for other scripts shows one font per script. Add it, move it, then pick its layer and open Text again: change the words, and the new text appears where you moved it. |
| Warp | Layer (or More), Warp: drag the mesh points and the layer bends; More changes the number of points. Pins: tap to put pins, drag one, and the others hold their part. Done keeps it, one undo takes it back. |
| Pixel art | Start a small drawing (64 by 64), View (or More), Pixel art mode. Size 1 paints one pixel with no soft edge. Zoom in: the pixels stay sharp and a grid shows. Make some animation frames, then Share, More formats, Sprite sheet: one PNG and one JSON file. |
| Palm rejection | On a tablet with a pen: rest your hand on the screen and draw with the pen; the hand leaves no marks. Touch with a finger right after lifting the pen: nothing. A finger alone still draws unless Pen only is on. More, Ignore my palm turns it off. |
| Pen and shapes | More (or U), Pen and shapes. Box, Oval, Star: drag corner to corner, each one goes in as you let go. Pen: tap three points, drag out of one for a curve, tap the first point, Done. Pick the Shapes layer and Edit lines: each shape is a line you can move or recolour. Share as SVG: the shapes stay sharp. More: star points, polygon, fill. |
| Perspective | Draw something, More, Warp, Perspective: drag the corners; the drawing follows like a picture on a wall. Done keeps it. |
| Paper | More, Paper, Canvas. Draw with a pencil and a big brush: the weave shows in the strokes. Try Rough watercolour. Close and open the drawing: the paper is still picked. |
| Storyboard | More, Storyboard: each frame is a panel. Add a panel, write a shot note, make one longer with +. Add sound, then Share as a video: each panel stays up for its time, with the sound. Share the board: one picture with every panel and note. |
| Krita files | Save a drawing with a few layers in Krita (.kra), then My drawings, Open a file: it opens with each layer, its name, blend mode and opacity. |
| Draw together | Two devices on the same Wi-Fi. On one: File (or More), Draw together, Start. On the other: Draw together, Join someone, pick it (or type the address) and the code. The second device gets the drawing. Draw on either: each line appears on the other when it ends. Undo on either takes back the newest step on both. Get their drawing again lines the two up after layer changes. |
| Practice | View (or More, or P), Practice. Timed poses: a pose shows in the reference window and a new layer starts; when time runs out the next pose comes. Straight lines and Ellipses: draw over each target in one stroke, see the score, ten each. |
| Shortcuts | Settings, Shortcuts: set a key (Add a key), a two-finger tap and the pen's side button to something else, then try them on the drawing. Put the usual shortcuts back restores them. |
| Languages | Settings, Language: pick each language; the main screens change, Urdu, Arabic and Hebrew turn right to left. Follow the phone uses the phone's language. Tell me any word that reads wrong; those translations are machine-made. |

To measure the real pen-to-pixel delay, film the pen tip with a phone in
240 fps slow motion while drawing fast, and count frames between the tip and
the end of the line (each frame is about 4 ms).

Results so far are in [TEST-RESULTS.md](TEST-RESULTS.md).

## 5. Report back

For each device, send the model, the GPU line and the two timing numbers from
the box, and a short video or a note on anything that felt slow, jumped or
drew in the wrong place.
