import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'l10n.dart';
import 'settings.dart';
import 'theme.dart';
import 'ui.dart';

/// Tunes how pen pressure feels: pick soft, normal or firm, or drag the
/// curve's two handles, and try it on the pad below.
class PressureTunerPage extends StatefulWidget {
  const PressureTunerPage({super.key, required this.settings});
  final AppSettings settings;

  @override
  State<PressureTunerPage> createState() => _PressureTunerPageState();
}

class _PressureTunerPageState extends State<PressureTunerPage> {
  late PenResponse _r = widget.settings.penResponse;
  final List<List<(Offset, double)>> _lines = [];
  double? _raw;

  void _set(PenResponse r) {
    setState(() => _r = r);
    widget.settings.penResponse = r;
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final raw = _raw;
    return Scaffold(
      backgroundColor: c.desk,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
          children: [
            Row(
              children: [
                ToolButton(icon: 'back', label: tr('Back'), onPressed: () => Navigator.pop(context)),
                const SizedBox(width: 4),
                Text(
                  tr('Pen pressure'),
                  style: TextStyle(fontFamily: titleFont, fontSize: 24, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              tr('Light hands get a full line sooner with Soft. Heavy hands get more control with Firm.'),
              style: TextStyle(fontSize: 13, color: c.text2),
            ),
            const SizedBox(height: 12),
            Segmented<PenResponse?>(
              items: const [(PenResponse.soft, 'Soft'), (PenResponse.linear, 'Normal'), (PenResponse.firm, 'Firm')],
              value: const [PenResponse.soft, PenResponse.linear, PenResponse.firm].contains(_r) ? _r : null,
              onChanged: (v) {
                if (v != null) _set(v);
              },
            ),
            const SizedBox(height: 14),
            Center(
              child: SizedBox(
                width: 280,
                height: 280,
                child: CurveEditor(
                  response: _r,
                  onChanged: _set,
                  marker: raw,
                  color: c.accent,
                  line: c.line,
                  text: c.text2,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                raw == null
                    ? tr('Draw on the pad to see your pressure')
                    : '${tr('Pen')} ${(raw * 100).round()}% → ${tr('brush')} ${(_r.apply(raw) * 100).round()}%',
                style: TextStyle(fontSize: 13, color: c.text2),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              height: 200,
              decoration: BoxDecoration(
                color: StudioColors.paper,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.line),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Listener(
                  key: const Key('pressure pad'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => setState(() {
                    _raw = normalizedPressure(e);
                    _lines.add([(e.localPosition, _r.apply(_raw!))]);
                    if (_lines.length > 30) _lines.removeAt(0);
                  }),
                  onPointerMove: (e) => setState(() {
                    _raw = normalizedPressure(e);
                    if (_lines.isNotEmpty) _lines.last.add((e.localPosition, _r.apply(_raw!)));
                  }),
                  child: CustomPaint(painter: _PadPainter(_lines, const Color(0xFF222222)), size: Size.infinite),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(_lines.clear),
                child: Text(tr('Clear the pad'), style: TextStyle(color: c.text)),
              ),
            ),
            Text(
              tr('Fingers and mice have no pressure, so this only changes pens.'),
              style: TextStyle(fontSize: 12, color: c.text2),
            ),
          ],
        ),
      ),
    );
  }
}

/// A square curve from no pressure (bottom left) to full (top right) with
/// two handles to drag.
class CurveEditor extends StatefulWidget {
  const CurveEditor({
    super.key,
    required this.response,
    required this.onChanged,
    required this.color,
    required this.line,
    required this.text,
    this.marker,
  });
  final PenResponse response;
  final ValueChanged<PenResponse> onChanged;
  final Color color, line, text;

  /// The pen's last pressure, shown as a dot on the curve.
  final double? marker;

  @override
  State<CurveEditor> createState() => _CurveEditorState();
}

class _CurveEditorState extends State<CurveEditor> {
  int? _dragging;

  Offset _toUnit(Offset p, Size s) => Offset((p.dx / s.width).clamp(0, 1), (1 - p.dy / s.height).clamp(0, 1));

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final s = box.biggest;
      Offset toPx(Offset u) => Offset(u.dx * s.width, (1 - u.dy) * s.height);
      return Semantics(
        label: tr('Pressure curve'),
        // Takes the pointer straight away, so dragging a handle up or down
        // doesn't scroll the page.
        child: RawGestureDetector(
          gestures: {
            EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              EagerGestureRecognizer.new,
              (_) {},
            ),
          },
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              final p1 = toPx(widget.response.c1), p2 = toPx(widget.response.c2);
              final d1 = (e.localPosition - p1).distance, d2 = (e.localPosition - p2).distance;
              _dragging = d1 <= d2 ? 1 : 2;
            },
            onPointerMove: (e) {
              if (_dragging == null) return;
              final u = _toUnit(e.localPosition, s);
              final r = widget.response;
              widget.onChanged(_dragging == 1 ? PenResponse(u, r.c2) : PenResponse(r.c1, u));
            },
            onPointerUp: (_) => _dragging = null,
            onPointerCancel: (_) => _dragging = null,
            child: CustomPaint(
              size: s,
              painter: _CurvePainter(widget.response, widget.color, widget.line, widget.text, widget.marker),
            ),
          ),
        ),
      );
    },
  );
}

class _CurvePainter extends CustomPainter {
  _CurvePainter(this.r, this.color, this.line, this.text, this.marker);
  final PenResponse r;
  final Color color, line, text;
  final double? marker;

  @override
  void paint(Canvas canvas, Size s) {
    Offset px(Offset u) => Offset(u.dx * s.width, (1 - u.dy) * s.height);
    final grid = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final t = i / 4;
      canvas.drawLine(Offset(t * s.width, 0), Offset(t * s.width, s.height), grid);
      canvas.drawLine(Offset(0, t * s.height), Offset(s.width, t * s.height), grid);
    }
    final path = Path()..moveTo(0, s.height);
    for (var i = 1; i <= 64; i++) {
      final x = i / 64;
      path.lineTo(x * s.width, (1 - r.apply(x)) * s.height);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    final arm = Paint()
      ..color = text
      ..strokeWidth = 1;
    canvas.drawLine(px(Offset.zero), px(r.c1), arm);
    canvas.drawLine(px(const Offset(1, 1)), px(r.c2), arm);
    for (final c in [r.c1, r.c2]) {
      canvas.drawCircle(px(c), 11, Paint()..color = color);
      canvas.drawCircle(px(c), 5, Paint()..color = const Color(0xFFFFFFFF));
    }
    final m = marker;
    if (m != null) canvas.drawCircle(px(Offset(m, r.apply(m))), 6, Paint()..color = text);
  }

  @override
  bool shouldRepaint(_CurvePainter old) => old.r != r || old.marker != marker || old.color != color;
}

class _PadPainter extends CustomPainter {
  _PadPainter(this.lines, this.color);
  final List<List<(Offset, double)>> lines;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round;
    for (final l in lines) {
      for (var i = 1; i < l.length; i++) {
        p.strokeWidth = 1 + 15 * l[i].$2;
        canvas.drawLine(l[i - 1].$1, l[i].$1, p);
      }
      if (l.length == 1) canvas.drawCircle(l.first.$1, (1 + 15 * l.first.$2) / 2, p);
    }
  }

  @override
  bool shouldRepaint(_PadPainter old) => true;
}
