import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'l10n.dart';
import 'theme.dart';

/// Brush tip shapes made in the app, to start a brush of your own from.
enum TipShape {
  square('Square'),
  chalk('Chalk'),
  splatter('Splatter'),
  leaf('Leaf'),
  star('Star'),
  bristles('Bristles'),
  hatch('Hatching'),
  sponge('Sponge');

  const TipShape(this.label);
  final String label;

  static const side = 64;

  /// The tip, the same every time.
  MPaintBrushTip make() {
    const n = side;
    final a = Uint8List(n * n);
    final rnd = math.Random(index * 7919 + 13);
    double v(int x, int y) {
      final u = (x + 0.5) / n * 2 - 1, w = (y + 0.5) / n * 2 - 1;
      final r = math.sqrt(u * u + w * w);
      switch (this) {
        case TipShape.square:
          return (u.abs() < 0.85 && w.abs() < 0.85) ? 1 : 0;
        case TipShape.chalk:
          return r < 0.9 ? (rnd.nextDouble() < 0.55 + 0.4 * (1 - r) ? 0.6 + 0.4 * rnd.nextDouble() : 0) : 0;
        case TipShape.splatter:
          return 0;
        case TipShape.leaf:
          // A pointed oval, along the brush.
          final t = u * u / 0.95 + w * w / (0.32 * (1 - u * u * 0.7));
          return t < 1 ? 1 - t * t * 0.3 : 0;
        case TipShape.star:
          final ang = math.atan2(w, u);
          final edge = 0.45 + 0.45 * math.pow(math.cos(ang * 2.5).abs(), 3);
          return r < edge ? 1 : 0;
        case TipShape.bristles:
          return 0;
        case TipShape.hatch:
          final line = ((u + w) * 5).remainder(1).abs();
          return (r < 0.92 && line < 0.25) ? 1 : 0;
        case TipShape.sponge:
          final s = math.sin(u * 13.1 + math.cos(w * 9.7) * 2) * math.cos(w * 11.3 + math.sin(u * 7.9) * 2);
          return r < 0.92 && s > -0.1 ? (0.5 + 0.5 * s).clamp(0.3, 1.0) : 0;
      }
    }

    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        a[y * n + x] = (v(x, y).clamp(0.0, 1.0) * 255).round();
      }
    }
    void dot(double cx, double cy, double rad) {
      for (var y = (cy - rad).floor(); y <= (cy + rad).ceil(); y++) {
        for (var x = (cx - rad).floor(); x <= (cx + rad).ceil(); x++) {
          if (x < 0 || y < 0 || x >= n || y >= n) continue;
          final d = math.sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy));
          final val = ((rad - d + 0.5).clamp(0.0, 1.0) * 255).round();
          if (val > a[y * n + x]) a[y * n + x] = val;
        }
      }
    }

    if (this == TipShape.splatter) {
      for (var i = 0; i < 26; i++) {
        final ang = rnd.nextDouble() * math.pi * 2, dist = math.sqrt(rnd.nextDouble()) * n * 0.42;
        dot(n / 2 + math.cos(ang) * dist, n / 2 + math.sin(ang) * dist, 1.2 + rnd.nextDouble() * (i < 4 ? 7 : 3));
      }
    } else if (this == TipShape.bristles) {
      for (var i = 0; i < 22; i++) {
        final x = n * (0.08 + 0.84 * i / 21) + rnd.nextDouble() * 2 - 1;
        final y = n / 2 + (rnd.nextDouble() - 0.5) * n * 0.25;
        dot(x, y, 1.6 + rnd.nextDouble() * 1.6);
      }
    }
    return MPaintBrushTip(n, n, a);
  }
}

/// Draws a tip as dark on the panel colour, for a button or list.
class TipThumb extends StatelessWidget {
  const TipThumb(this.tip, {super.key, this.size = 36});
  final MPaintBrushTip? tip;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final t = tip;
    return SizedBox.square(
      dimension: size,
      child: t == null
          ? Center(
              child: Container(
                width: size * 0.62,
                height: size * 0.62,
                decoration: BoxDecoration(color: c.text, shape: BoxShape.circle),
              ),
            )
          : FutureBuilder<ui.Image>(
              future: _image(t, c.text),
              builder: (context, snap) =>
                  snap.hasData ? RawImage(image: snap.data, fit: BoxFit.contain) : const SizedBox(),
            ),
    );
  }

  static final _cache = Expando<Map<int, Future<ui.Image>>>();

  static Future<ui.Image> _image(MPaintBrushTip t, Color ink) {
    final byColor = _cache[t] ??= {};
    return byColor[ink.toARGB32()] ??= () {
      final px = Uint8List(t.width * t.height * 4);
      final r = (ink.r * 255).round(), g = (ink.g * 255).round(), b = (ink.b * 255).round();
      for (var i = 0; i < t.alpha.length; i++) {
        px
          ..[i * 4] = r
          ..[i * 4 + 1] = g
          ..[i * 4 + 2] = b
          ..[i * 4 + 3] = t.alpha[i];
      }
      final done = Completer<ui.Image>();
      ui.decodeImageFromPixels(px, t.width, t.height, ui.PixelFormat.rgba8888, done.complete);
      return done.future;
    }();
  }
}

/// Pick the brush's tip: round, one of the app's shapes, or a picture.
class TipPicker extends StatelessWidget {
  const TipPicker({super.key, required this.tip, required this.onTip, this.onFromPicture});
  final MPaintBrushTip? tip;
  final ValueChanged<MPaintBrushTip?> onTip;

  /// Asks for a picture to make the tip from.
  final VoidCallback? onFromPicture;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    Widget cell(String label, MPaintBrushTip? t, bool selected, VoidCallback onTap) => Tooltip(
      message: tr(label),
      child: Semantics(
        button: true,
        selected: selected,
        label: tr(label),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: selected ? c.accent : c.line, width: selected ? 2 : 1),
            ),
            child: TipThumb(t, size: 34),
          ),
        ),
      ),
    );
    final shapes = [for (final s in TipShape.values) (s, s.make())];
    final custom = tip != null && !shapes.any((s) => s.$2 == tip);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            tr('Tip shape'),
            style: TextStyle(fontWeight: FontWeight.w600, color: c.text),
          ),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            cell('Round', null, tip == null, () => onTip(null)),
            for (final (s, t) in shapes) cell(s.label, t, tip == t, () => onTip(t)),
            if (custom) cell('Your tip', tip, true, () {}),
            if (onFromPicture != null)
              Tooltip(
                message: tr('Make a tip from a picture'),
                child: InkWell(
                  onTap: onFromPicture,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.line),
                    ),
                    child: Icon(Icons.add_photo_alternate_outlined, color: c.text2),
                  ),
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Text(
            tr('A picture works best as a dark mark on white, or a shape on a see-through background.'),
            style: TextStyle(fontSize: 12, color: c.text2),
          ),
        ),
      ],
    );
  }
}
