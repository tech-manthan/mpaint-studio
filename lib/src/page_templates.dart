import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'l10n.dart';
import 'text_sheet.dart' show RenderedText;
import 'theme.dart';
import 'ui.dart';

/// Draws with [paint] onto a clear picture of [size], as straight RGBA8.
Future<RenderedText?> renderLayer(Size size, void Function(Canvas canvas) paint) async {
  final w = size.width.round(), h = size.height.round();
  if (w < 1 || h < 1) return null;
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  image.dispose();
  if (data == null) return null;
  return (rgba: data.buffer.asUint8List(), width: w, height: h);
}

/// Practice lines for handwriting and lettering.
enum WritingLines {
  hindi(
    'Hindi (Devanagari)',
    'A strong headline (shirorekha) to hang letters from, with dashed lines for the marks above and below',
  ),
  fourLine('English four lines', 'Lines for capitals, small letters and the tails below'),
  ruled('Ruled', 'Plain evenly spaced lines'),
  calligraphy('Calligraphy slant', 'Ruled lines with slanted guides at 55 degrees');

  const WritingLines(this.title, this.sub);
  final String title, sub;
}

/// Draws [style] lines across [page] with [gap] pixels per row of letters.
void paintWritingLines(Canvas canvas, Size page, WritingLines style, double gap, Color color) {
  final strong = Paint()
    ..color = color
    ..strokeWidth = math.max(2, gap * 0.04);
  final light = Paint()
    ..color = color.withValues(alpha: color.a * 0.55)
    ..strokeWidth = math.max(1, gap * 0.02);
  final margin = gap * 0.8;
  void dashed(double y, Paint p) {
    final dash = gap * 0.12;
    for (var x = margin; x < page.width - margin; x += dash * 2) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + dash, page.width - margin), y), p);
    }
  }

  void line(double y, Paint p) => canvas.drawLine(Offset(margin, y), Offset(page.width - margin, y), p);
  switch (style) {
    case WritingLines.hindi:
      // Each row: marks above, the headline, the body, the base, marks below.
      final row = gap * 2.3;
      for (var top = margin + gap * 0.45; top + gap * 1.45 < page.height - margin; top += row) {
        dashed(top - gap * 0.4, light);
        line(top, strong..strokeWidth = math.max(3, gap * 0.06));
        line(top + gap, light);
        dashed(top + gap * 1.4, light);
      }
    case WritingLines.fourLine:
      final row = gap * 1.6;
      for (var top = margin; top + gap < page.height - margin; top += row) {
        line(top, light);
        dashed(top + gap / 3, light);
        line(top + gap * 2 / 3, strong);
        line(top + gap, light);
      }
    case WritingLines.ruled:
      for (var y = margin + gap; y < page.height - margin; y += gap) {
        line(y, light);
      }
    case WritingLines.calligraphy:
      for (var y = margin + gap; y < page.height - margin; y += gap) {
        line(y, strong);
      }
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(margin, margin, page.width - margin, page.height - margin));
      final slant = math.tan(35 * math.pi / 180) * page.height;
      for (var x = margin - slant; x < page.width; x += gap * 1.2) {
        canvas.drawLine(Offset(x + slant, 0), Offset(x, page.height), light);
      }
      canvas.restore();
  }
}

/// Patterns that start a rangoli, kolam or mandala, each with its own
/// symmetry.
enum RangoliStart {
  kolam('Kolam dots', 'A diamond of dots to loop lines around, mirrored four ways'),
  rangoli('Rangoli', 'Rings and petals guides, repeated 8 times round the middle'),
  mandala('Mandala', 'Rings and spokes, repeated 12 times round the middle');

  const RangoliStart(this.title, this.sub);
  final String title, sub;

  MPaintSymmetry symmetry(Offset centre) => switch (this) {
    RangoliStart.kolam => MPaintSymmetry(MPaintSymmetryKind.quadrant, center: centre),
    RangoliStart.rangoli => MPaintSymmetry(MPaintSymmetryKind.kaleidoscope, center: centre, count: 8),
    RangoliStart.mandala => MPaintSymmetry(MPaintSymmetryKind.kaleidoscope, center: centre, count: 12),
  };
}

/// Colours used for rangoli powder.
const rangoliColours = [
  Color(0xFFFFFFFF),
  Color(0xFFE23B2E),
  Color(0xFFFF8F1F),
  Color(0xFFFFC21A),
  Color(0xFFE0457B),
  Color(0xFF8E3FB5),
  Color(0xFF2456C6),
  Color(0xFF1F9E5C),
  Color(0xFF7AC943),
  Color(0xFF6B3B1F),
];

/// Draws the guides for [start] on [page], [size] across, centred.
void paintRangoliGuide(Canvas canvas, Size page, RangoliStart start, int dots, Color color) {
  final c = page.center(Offset.zero);
  final reach = page.shortestSide * 0.46;
  final line = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.5, page.shortestSide / 900);
  switch (start) {
    case RangoliStart.kolam:
      // Dots on a diamond: rows of 1, 3, 5 ... n ... 3, 1.
      final n = dots.isOdd ? dots : dots + 1;
      final step = reach * 2 / (n + 1);
      final dot = Paint()..color = color;
      final r = math.max(3.0, step * 0.08);
      for (var row = 0; row < n; row++) {
        final count = row <= n ~/ 2 ? row * 2 + 1 : (n - 1 - row) * 2 + 1;
        final y = c.dy + (row - n ~/ 2) * step;
        for (var i = 0; i < count; i++) {
          canvas.drawCircle(Offset(c.dx + (i - count ~/ 2) * step, y), r, dot);
        }
      }
    case RangoliStart.rangoli:
    case RangoliStart.mandala:
      final rings = start == RangoliStart.mandala ? 6 : 4;
      for (var i = 1; i <= rings; i++) {
        canvas.drawCircle(c, reach * i / rings, line);
      }
      final spokes = start == RangoliStart.mandala ? 24 : 16;
      for (var i = 0; i < spokes; i++) {
        final a = i / spokes * 2 * math.pi;
        canvas.drawLine(c, c + Offset(math.cos(a), math.sin(a)) * reach, line);
      }
      if (start == RangoliStart.rangoli) {
        // Petal outlines between the second and third rings.
        for (var i = 0; i < 8; i++) {
          final a = i / 8 * 2 * math.pi;
          canvas.save();
          canvas.translate(c.dx, c.dy);
          canvas.rotate(a);
          canvas.drawOval(Rect.fromLTRB(reach * 0.3, -reach * 0.1, reach * 0.78, reach * 0.1), line);
          canvas.restore();
        }
      }
  }
}

/// Writing practice lines, and rangoli, kolam and mandala starts.
class TemplatesSheet extends StatefulWidget {
  const TemplatesSheet({super.key, required this.page, required this.onLines, required this.onRangoli, this.onClose});
  final Size page;
  final void Function(WritingLines style, double gap) onLines;
  final void Function(RangoliStart start, int dots) onRangoli;
  final VoidCallback? onClose;

  @override
  State<TemplatesSheet> createState() => _TemplatesSheetState();
}

class _TemplatesSheetState extends State<TemplatesSheet> {
  WritingLines _lines = WritingLines.hindi;
  late double _gap = (widget.page.height / 14).roundToDouble().clamp(24, 600);
  RangoliStart _start = RangoliStart.rangoli;
  int _dots = 9;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    Widget option<T>(T v, T group, String title, String sub, ValueChanged<T> pick) => Semantics(
      button: true,
      selected: v == group,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => pick(v),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Row(
            spacing: 10,
            children: [
              Icon(v == group ? Icons.radio_button_checked : Icons.radio_button_off, color: c.accent, size: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr(title), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    Text(tr(sub), style: TextStyle(fontSize: 12, color: c.text2)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(tr('Writing lines and rangoli'), onClose: widget.onClose),
        const SectionLabel('Writing lines'),
        for (final l in WritingLines.values) option(l, _lines, l.title, l.sub, (v) => setState(() => _lines = v)),
        LabeledSlider(
          label: tr('Row height'),
          value: _gap.clamp(24, 600),
          min: 24,
          max: 600,
          text: '${_gap.round()} px',
          onChanged: (v) => setState(() => _gap = v.roundToDouble()),
        ),
        StudioButton('Add writing lines', kind: StudioButtonKind.soft, onPressed: () => widget.onLines(_lines, _gap)),
        const SizedBox(height: 14),
        const SectionLabel('Rangoli, kolam and mandala'),
        for (final r in RangoliStart.values) option(r, _start, r.title, r.sub, (v) => setState(() => _start = v)),
        if (_start == RangoliStart.kolam)
          LabeledSlider(
            label: tr('Dots across'),
            value: _dots.toDouble(),
            min: 3,
            max: 25,
            text: '$_dots',
            onChanged: (v) => setState(() => _dots = v.round() | 1),
          ),
        StudioButton(
          'Start the pattern',
          kind: StudioButtonKind.soft,
          onPressed: () => widget.onRangoli(_start, _dots),
        ),
        const SizedBox(height: 6),
        Text(
          tr('The guides go on their own faint layer, and symmetry turns on so every stroke repeats.'),
          style: TextStyle(fontSize: 12, color: c.text2),
        ),
      ],
    );
  }
}
