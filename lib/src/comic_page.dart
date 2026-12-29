import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'text_sheet.dart' show RenderedText;
import 'theme.dart';
import 'ui.dart';

/// Ways to split a comic page into panels. Rects are in parts of the page
/// inside its margin, left to right and top to bottom.
enum PanelLayout {
  single('One panel', [Rect.fromLTRB(0, 0, 1, 1)]),
  twoRows('Two rows', [Rect.fromLTRB(0, 0, 1, .5), Rect.fromLTRB(0, .5, 1, 1)]),
  threeRows('Three rows', [
    Rect.fromLTRB(0, 0, 1, 1 / 3),
    Rect.fromLTRB(0, 1 / 3, 1, 2 / 3),
    Rect.fromLTRB(0, 2 / 3, 1, 1),
  ]),
  four('Four', [
    Rect.fromLTRB(0, 0, .5, .5),
    Rect.fromLTRB(.5, 0, 1, .5),
    Rect.fromLTRB(0, .5, .5, 1),
    Rect.fromLTRB(.5, .5, 1, 1),
  ]),
  bigTop('Big panel on top', [Rect.fromLTRB(0, 0, 1, .55), Rect.fromLTRB(0, .55, .5, 1), Rect.fromLTRB(.5, .55, 1, 1)]),
  six('Six', [
    Rect.fromLTRB(0, 0, .5, 1 / 3),
    Rect.fromLTRB(.5, 0, 1, 1 / 3),
    Rect.fromLTRB(0, 1 / 3, .5, 2 / 3),
    Rect.fromLTRB(.5, 1 / 3, 1, 2 / 3),
    Rect.fromLTRB(0, 2 / 3, .5, 1),
    Rect.fromLTRB(.5, 2 / 3, 1, 1),
  ]),
  nine('Nine', [
    Rect.fromLTRB(0, 0, 1 / 3, 1 / 3),
    Rect.fromLTRB(1 / 3, 0, 2 / 3, 1 / 3),
    Rect.fromLTRB(2 / 3, 0, 1, 1 / 3),
    Rect.fromLTRB(0, 1 / 3, 1 / 3, 2 / 3),
    Rect.fromLTRB(1 / 3, 1 / 3, 2 / 3, 2 / 3),
    Rect.fromLTRB(2 / 3, 1 / 3, 1, 2 / 3),
    Rect.fromLTRB(0, 2 / 3, 1 / 3, 1),
    Rect.fromLTRB(1 / 3, 2 / 3, 2 / 3, 1),
    Rect.fromLTRB(2 / 3, 2 / 3, 1, 1),
  ]),
  manga('Manga', [
    Rect.fromLTRB(0, 0, .6, .33),
    Rect.fromLTRB(.6, 0, 1, .33),
    Rect.fromLTRB(0, .33, 1, .62),
    Rect.fromLTRB(0, .62, .42, 1),
    Rect.fromLTRB(.42, .62, 1, 1),
  ]);

  const PanelLayout(this.title, this.parts);
  final String title;
  final List<Rect> parts;

  /// The panels in canvas pixels on a page of [page] with a [margin] round
  /// the edge and [gutter] between panels.
  List<Rect> panels(Size page, double margin, double gutter) {
    final inner = Rect.fromLTWH(margin, margin, page.width - margin * 2, page.height - margin * 2);
    return [
      for (final p in parts)
        Rect.fromLTRB(
          inner.left + p.left * inner.width + (p.left > 0 ? gutter / 2 : 0),
          inner.top + p.top * inner.height + (p.top > 0 ? gutter / 2 : 0),
          inner.left + p.right * inner.width - (p.right < 1 ? gutter / 2 : 0),
          inner.top + p.bottom * inner.height - (p.bottom < 1 ? gutter / 2 : 0),
        ),
    ];
  }
}

/// Draws the page's panel borders, with the margin and gutters filled in
/// [paper] so art drawn on the layers below stays inside the panels.
Future<RenderedText?> renderPanels(
  PanelLayout layout,
  Size page, {
  required double margin,
  required double gutter,
  required double line,
  required Color ink,
  required Color paper,
}) async {
  final w = page.width.round(), h = page.height.round();
  if (w < 1 || h < 1) return null;
  final panels = layout.panels(page, margin, gutter);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final outside = Path()..fillType = PathFillType.evenOdd;
  outside.addRect(Offset.zero & page);
  for (final p in panels) {
    outside.addRect(p);
  }
  canvas.drawPath(outside, Paint()..color = paper);
  final stroke = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = line
    ..strokeJoin = StrokeJoin.miter;
  for (final p in panels) {
    // The border sits just inside the panel, so the gutter stays clean.
    canvas.drawRect(p.deflate(line / 2), stroke);
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  image.dispose();
  if (data == null) return null;
  return (rgba: data.buffer.asUint8List(), width: w, height: h);
}

/// Picks a panel layout, margins and border for a comic page.
class ComicPageSheet extends StatefulWidget {
  const ComicPageSheet({super.key, required this.page, required this.onAdd, this.onClose});
  final Size page;
  final void Function(PanelLayout layout, double margin, double gutter, double line) onAdd;
  final VoidCallback? onClose;

  @override
  State<ComicPageSheet> createState() => _ComicPageSheetState();
}

class _ComicPageSheetState extends State<ComicPageSheet> {
  PanelLayout _layout = PanelLayout.bigTop;
  late double _margin = (widget.page.shortestSide * 0.05).roundToDouble();
  late double _gutter = (widget.page.shortestSide * 0.025).roundToDouble();
  late double _line = (widget.page.shortestSide * 0.004).clamp(2, 40).roundToDouble();

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final side = widget.page.shortestSide;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(tr('Comic page'), onClose: widget.onClose),
        Text(
          tr('Adds panel borders on a new top layer. Draw on the layers below; the gaps stay clean.'),
          style: TextStyle(fontSize: 13, color: c.text2),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final l in PanelLayout.values)
              Semantics(
                button: true,
                selected: l == _layout,
                label: tr(l.title),
                child: Tooltip(
                  message: tr(l.title),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() => _layout = l),
                    child: Container(
                      width: 56,
                      height: 72,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: c.raise,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: l == _layout ? c.accent : c.line, width: l == _layout ? 2 : 1),
                      ),
                      child: CustomPaint(painter: _LayoutPreview(l, c.text)),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        LabeledSlider(
          label: tr('Margin'),
          value: _margin.clamp(0, side * 0.2),
          max: side * 0.2,
          text: '${_margin.round()} px',
          onChanged: (v) => setState(() => _margin = v.roundToDouble()),
        ),
        LabeledSlider(
          label: tr('Gap'),
          value: _gutter.clamp(0, side * 0.1),
          max: side * 0.1,
          text: '${_gutter.round()} px',
          onChanged: (v) => setState(() => _gutter = v.roundToDouble()),
        ),
        LabeledSlider(
          label: tr('Border'),
          value: _line.clamp(1, 60),
          min: 1,
          max: 60,
          text: '${_line.round()} px',
          onChanged: (v) => setState(() => _line = v.roundToDouble()),
        ),
        const SizedBox(height: 12),
        StudioButton('Add the panels', onPressed: () => widget.onAdd(_layout, _margin, _gutter, _line)),
      ],
    );
  }
}

class _LayoutPreview extends CustomPainter {
  _LayoutPreview(this.layout, this.color);
  final PanelLayout layout;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final r in layout.panels(size, 0, 3)) {
      canvas.drawRect(r, p);
    }
  }

  @override
  bool shouldRepaint(_LayoutPreview old) => old.layout != layout || old.color != color;
}
