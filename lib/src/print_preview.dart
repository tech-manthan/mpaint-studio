import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'color_models.dart';
import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// Roughly the most colourful a typical coated-paper CMYK print gets at
/// each hue: (hue in degrees, chroma, lightness where that chroma is).
/// Read off published press gamut charts; an estimate, not a profile.
const _press = [
  (0.0, 72.0, 48.0), // magenta-red
  (30.0, 78.0, 50.0), // red
  (70.0, 80.0, 65.0), // orange
  (95.0, 92.0, 88.0), // yellow
  (135.0, 75.0, 55.0), // green
  (195.0, 50.0, 55.0), // cyan
  (250.0, 55.0, 32.0), // blue
  (305.0, 62.0, 30.0), // violet
  (340.0, 74.0, 46.0), // magenta
];

/// Paper is not as white, and the darkest ink not as black, as a screen.
const _paperL = 95.0, _inkL = 14.0;

/// The most chroma a print reaches at hue [h] (degrees) and lightness [l].
double pressChroma(double h, double l) {
  final hh = h % 360;
  var i = 0;
  while (i < _press.length - 1 && _press[i + 1].$1 <= hh) {
    i++;
  }
  final a = _press[i], b = _press[(i + 1) % _press.length];
  final span = ((b.$1 - a.$1) % 360 + 360) % 360;
  final t = span == 0 ? 0.0 : ((hh - a.$1) % 360 + 360) % 360 / span;
  final cMax = a.$2 + (b.$2 - a.$2) * t, lPeak = a.$3 + (b.$3 - a.$3) * t;
  // Less chroma towards paper white and ink black.
  final f = l >= lPeak ? (_paperL - l) / (_paperL - lPeak) : (l - _inkL) / (lPeak - _inkL);
  return cMax * f.clamp(0.0, 1.0);
}

/// How [lab] would look printed: lightness squeezed between ink and paper,
/// chroma cut to what the press reaches.
Lab printLab(Lab lab) {
  final l = _inkL + (lab.l.clamp(0.0, 100.0) / 100) * (_paperL - _inkL);
  final c = math.sqrt(lab.a * lab.a + lab.b * lab.b);
  final h = math.atan2(lab.b, lab.a) * 180 / math.pi;
  final m = pressChroma(h, l);
  final k = c > m && c > 0 ? m / c : 1.0;
  return (l: l, a: lab.a * k, b: lab.b * k);
}

/// The result of [estimatePrint]: the picture as it may print, the areas
/// that change most marked, and how much of the drawing that is.
class PrintEstimate {
  const PrintEstimate(this.width, this.height, this.printed, this.marked, this.changedShare);
  final int width, height;
  final Uint8List printed, marked;

  /// Part of the visible pixels (0..1) whose colour changes noticeably.
  final double changedShare;
}

/// Works out [PrintEstimate] for straight RGBA [rgba], shrunk to at most
/// [maxSide] pixels. Slow on big pictures: run it with [compute].
PrintEstimate estimatePrint(({Uint8List rgba, int width, int height, int maxSide}) a) {
  final scale = math.min(1.0, a.maxSide / math.max(a.width, a.height));
  final w = math.max(1, (a.width * scale).round()), h = math.max(1, (a.height * scale).round());
  // One answer per 6-bit colour, worked out the first time it is seen.
  final lut = Int32List(1 << 18)..fillRange(0, 1 << 18, -1);
  final changed = Uint8List(1 << 18);
  final printed = Uint8List(w * h * 4), marked = Uint8List(w * h * 4);
  var visible = 0, moved = 0;
  for (var y = 0; y < h; y++) {
    final sy = math.min(a.height - 1, (y / scale).floor());
    for (var x = 0; x < w; x++) {
      final sx = math.min(a.width - 1, (x / scale).floor());
      final si = (sy * a.width + sx) * 4, di = (y * w + x) * 4;
      final r = a.rgba[si], g = a.rgba[si + 1], b = a.rgba[si + 2], al = a.rgba[si + 3];
      final key = (r >> 2) << 12 | (g >> 2) << 6 | (b >> 2);
      var out = lut[key];
      if (out < 0) {
        final src = Color.fromARGB(255, r, g, b);
        final lab = toLab(src);
        final p = printLab(lab);
        final dl = lab.l - p.l, da = lab.a - p.a, db = lab.b - p.b;
        // Lightness squeezes everything a little; count chroma loss most.
        changed[key] = math.sqrt(dl * dl * 0.15 + da * da + db * db) > 8 ? 1 : 0;
        final c = fromLab(p);
        out = (c.r * 255).round() << 16 | (c.g * 255).round() << 8 | (c.b * 255).round();
        lut[key] = out;
      }
      printed[di] = out >> 16 & 255;
      printed[di + 1] = out >> 8 & 255;
      printed[di + 2] = out & 255;
      printed[di + 3] = al;
      final hit = al > 16 && changed[key] == 1;
      if (al > 16) visible++;
      if (hit) moved++;
      // Changed areas in bright magenta stripes over a grey copy.
      final grey = (0.3 * r + 0.59 * g + 0.11 * b).round();
      final stripe = hit && ((x + y) ~/ 4).isEven;
      marked[di] = stripe ? 255 : grey;
      marked[di + 1] = stripe ? 0 : grey;
      marked[di + 2] = stripe ? 200 : grey;
      marked[di + 3] = al;
    }
  }
  return PrintEstimate(w, h, printed, marked, visible == 0 ? 0 : moved / visible);
}

enum _Show { screen, print, changed }

/// Shows the drawing as it is, as it may print, and which areas may change.
class PrintPreviewPage extends StatefulWidget {
  const PrintPreviewPage({super.key, required this.rgba, required this.width, required this.height});
  final Uint8List rgba;
  final int width, height;

  @override
  State<PrintPreviewPage> createState() => _PrintPreviewPageState();
}

class _PrintPreviewPageState extends State<PrintPreviewPage> {
  PrintEstimate? _estimate;
  final _images = <_Show, ui.Image>{};
  _Show _show = _Show.print;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final e = await compute(estimatePrint, (
      rgba: widget.rgba,
      width: widget.width,
      height: widget.height,
      maxSide: 1200,
    ));
    Future<ui.Image> image(Uint8List px) async {
      final buf = await ui.ImmutableBuffer.fromUint8List(px);
      final d = ui.ImageDescriptor.raw(buf, width: e.width, height: e.height, pixelFormat: ui.PixelFormat.rgba8888);
      final frame = await (await d.instantiateCodec()).getNextFrame();
      return frame.image;
    }

    // The screen picture at the same size.
    final screen = estimateScreen(widget.rgba, widget.width, widget.height, e.width, e.height);
    final imgs = {
      _Show.screen: await image(screen),
      _Show.print: await image(e.printed),
      _Show.changed: await image(e.marked),
    };
    if (!mounted) {
      for (final i in imgs.values) {
        i.dispose();
      }
      return;
    }
    setState(() {
      _estimate = e;
      _images.addAll(imgs);
    });
  }

  @override
  void dispose() {
    for (final i in _images.values) {
      i.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final e = _estimate;
    final img = _images[_show];
    return Scaffold(
      backgroundColor: c.desk,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ToolButton(icon: 'back', label: tr('Back'), onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: 4),
                  Text(
                    tr('Print preview'),
                    style: TextStyle(fontFamily: titleFont, fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Segmented<_Show>(
                items: const [(_Show.screen, 'Screen'), (_Show.print, 'Printed'), (_Show.changed, 'What changes')],
                value: _show,
                onChanged: (v) => setState(() => _show = v),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: img == null
                    ? Center(
                        child: Text(tr('Working out the print colours…'), style: TextStyle(color: c.text2)),
                      )
                    : Container(
                        color: _show == _Show.screen ? const Color(0xFFFFFFFF) : const Color(0xFFF6F3EA),
                        child: RawImage(image: img, fit: BoxFit.contain),
                      ),
              ),
              const SizedBox(height: 10),
              if (e != null)
                Text(
                  e.changedShare < 0.005
                      ? tr('Nearly every colour should print close to how it looks here.')
                      : '${(e.changedShare * 100).toStringAsFixed(e.changedShare < 0.1 ? 1 : 0)}% '
                            '${tr('of the drawing is brighter than print can show, and will print duller.')}',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              const SizedBox(height: 4),
              Text(
                tr(
                  'An estimate for a typical printer on white paper. For exact colours, ask your print shop for their colour profile.',
                ),
                style: TextStyle(fontSize: 12, color: c.text2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [rgba] shrunk to [w] by [h] by picking pixels, like [estimatePrint].
Uint8List estimateScreen(Uint8List rgba, int width, int height, int w, int h) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    final sy = math.min(height - 1, y * height ~/ h);
    for (var x = 0; x < w; x++) {
      final sx = math.min(width - 1, x * width ~/ w);
      out.setRange((y * w + x) * 4, (y * w + x) * 4 + 4, rgba, (sy * width + sx) * 4);
    }
  }
  return out;
}
