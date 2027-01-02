import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// What the pen and shapes tool draws.
enum ShapeKind {
  pen('Pen'),
  line('Line'),
  rect('Box'),
  ellipse('Oval'),
  star('Star');

  const ShapeKind(this.label);
  final String label;
}

/// A shape or pen path being made. Shapes are dragged out corner to
/// corner; the pen puts down points, and a drag from a new point pulls out
/// its curve. Everything is kept as lines on a stroke layer, so it stays
/// sharp in SVG and PDF and can be changed later with Edit lines.
class ShapeState {
  ShapeState(this.kind);

  ShapeKind kind;

  /// A star's points, or a polygon's sides.
  int points = 5;

  /// Straight-sided polygon instead of a star.
  bool polygon = false;

  /// How far a star's inner points come in, 0.2 to 0.9 of the outer size.
  double inner = 0.45;

  /// Fill the shape with the colour as well as drawing its outline.
  bool fill = false;

  /// The pen's points and where each one's curve handle is (equal to the
  /// point for a sharp corner).
  final anchors = <Offset>[];
  final handles = <Offset>[];
  bool closed = false;

  /// A shape being dragged out: from where to where.
  Offset? from, to;

  int? _dragging;
  bool _newPoint = false;
  Offset? _downAt;
  bool _moved = false;

  bool get isEmpty => kind == ShapeKind.pen ? anchors.length < 2 : from == null || to == null;

  /// Starts over.
  void clear() {
    anchors.clear();
    handles.clear();
    closed = false;
    from = null;
    to = null;
  }

  /// A press at [p] in canvas pixels; [reach] is how near a point has to be
  /// to pick it up.
  void down(Offset p, double reach) {
    _downAt = p;
    _moved = false;
    _newPoint = false;
    if (kind != ShapeKind.pen) {
      from = p;
      to = p;
      return;
    }
    if (closed) {
      _dragging = _nearest(p, reach);
      return;
    }
    final near = _nearest(p, reach);
    if (near == 0 && anchors.length >= 3) {
      // Back on the first point: close the path.
      closed = true;
      _dragging = null;
      return;
    }
    if (near != null) {
      _dragging = near;
      return;
    }
    anchors.add(p);
    handles.add(p);
    _dragging = anchors.length - 1;
    _newPoint = true;
  }

  /// Returns whether anything changed.
  bool move(Offset p) {
    if (!_moved && (p - (_downAt ?? p)).distance < 2) return false;
    _moved = true;
    if (kind != ShapeKind.pen) {
      if (from == null) return false;
      to = p;
      return true;
    }
    final i = _dragging;
    if (i == null) return false;
    if (_newPoint) {
      // Pulling out of a new point shapes its curve.
      handles[i] = p;
    } else {
      final d = p - anchors[i];
      anchors[i] = p;
      handles[i] += d;
    }
    return true;
  }

  /// The end of a press. For a shape, whether one was dragged out and is
  /// ready to keep.
  bool up() {
    _dragging = null;
    if (kind == ShapeKind.pen) return false;
    final f = from, t = to;
    if (f == null || t == null || (t - f).distance < 3) {
      from = null;
      to = null;
      return false;
    }
    return true;
  }

  /// Takes the last pen point away.
  void undoPoint() {
    if (closed) {
      closed = false;
      return;
    }
    if (anchors.isNotEmpty) {
      anchors.removeLast();
      handles.removeLast();
    }
  }

  int? _nearest(Offset p, double reach) {
    int? best;
    var bestD = reach;
    for (final (i, a) in anchors.indexed) {
      final d = (a - p).distance;
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  /// The lines to draw, as points close enough together to look smooth,
  /// and whether each one closes on itself.
  List<(List<Offset>, bool)> outlines() {
    if (kind == ShapeKind.pen) {
      if (anchors.length < 2) return const [];
      final pts = <Offset>[anchors.first];
      final n = closed ? anchors.length : anchors.length - 1;
      for (var i = 0; i < n; i++) {
        final j = (i + 1) % anchors.length;
        final p0 = anchors[i], p1 = handles[i], p3 = anchors[j];
        final p2 = anchors[j] * 2 - handles[j];
        final straight = (p1 - p0).distance < 0.5 && (p2 - p3).distance < 0.5;
        final steps = straight ? 1 : math.max(8, ((p3 - p0).distance / 6).ceil());
        for (var k = 1; k <= steps; k++) {
          pts.add(cubic(p0, p1, p2, p3, k / steps));
        }
      }
      return [(pts, closed)];
    }
    final f = from, t = to;
    if (f == null || t == null) return const [];
    final box = Rect.fromPoints(f, t);
    return switch (kind) {
      ShapeKind.line => [
        ([f, t], false),
      ],
      ShapeKind.rect => [
        ([box.topLeft, box.topRight, box.bottomRight, box.bottomLeft, box.topLeft], true),
      ],
      ShapeKind.ellipse => [
        (
          [
            for (var k = 0; k <= 96; k++)
              box.center +
                  Offset(
                    math.cos(k / 96 * 2 * math.pi) * box.width / 2,
                    math.sin(k / 96 * 2 * math.pi) * box.height / 2,
                  ),
          ],
          true,
        ),
      ],
      ShapeKind.star => [(_star(box), true)],
      ShapeKind.pen => const [],
    };
  }

  List<Offset> _star(Rect box) {
    final n = points.clamp(3, 24);
    final corners = polygon ? n : n * 2;
    return [
      for (var k = 0; k <= corners; k++)
        () {
          final a = -math.pi / 2 + k / corners * 2 * math.pi;
          final r = polygon || k.isEven ? 1.0 : inner;
          return box.center + Offset(math.cos(a) * box.width / 2 * r, math.sin(a) * box.height / 2 * r);
        }(),
    ];
  }

  static Offset cubic(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final u = 1 - t;
    return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t);
  }

  /// The filled area, for a fill under the outline.
  Path fillPath() {
    final path = Path();
    for (final (pts, _) in outlines()) {
      for (final (i, p) in pts.indexed) {
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
    }
    return path;
  }

  /// Draws the shape as it will be, with the pen's points and handles.
  void paint(Canvas canvas, Offset Function(Offset) toScreen, Color color) {
    final line = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final under = Paint()
      ..color = const Color(0x99FFFFFF)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;
    for (final (pts, _) in outlines()) {
      final path = Path();
      for (final (i, p) in pts.map(toScreen).indexed) {
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas
        ..drawPath(path, under)
        ..drawPath(path, line);
    }
    if (kind != ShapeKind.pen) return;
    final blue = Paint()..color = const Color(0xFF1E6FD9);
    final ring = Paint()..color = const Color(0xFFFFFFFF);
    final arm = Paint()
      ..color = const Color(0xCC1E6FD9)
      ..strokeWidth = 1.2;
    for (final (i, a) in anchors.indexed) {
      final p = toScreen(a);
      if ((handles[i] - a).distance > 0.5) {
        final h = toScreen(handles[i]), back = toScreen(a * 2 - handles[i]);
        canvas
          ..drawLine(back, h, arm)
          ..drawCircle(h, 4, blue)
          ..drawCircle(back, 4, blue);
      }
      canvas
        ..drawRect(Rect.fromCenter(center: p, width: 14, height: 14), ring)
        ..drawRect(Rect.fromCenter(center: p, width: 10, height: 10), i == 0 && !closed ? ring : blue);
      if (i == 0 && !closed) {
        canvas.drawRect(
          Rect.fromCenter(center: p, width: 10, height: 10),
          Paint()
            ..color = const Color(0xFF1E6FD9)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
  }
}

/// The bar for the pen and shapes tool: what to draw, take back a point,
/// cancel and done, and under More the star's points and the fill.
class ShapeBar extends StatelessWidget {
  const ShapeBar({
    super.key,
    required this.state,
    required this.onChanged,
    required this.onUndoPoint,
    required this.onCancel,
    required this.onDone,
    this.more = false,
    this.onMore,
  });
  final ShapeState state;
  final VoidCallback onChanged, onUndoPoint, onCancel, onDone;
  final bool more;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final s = state;
    return Material(
      color: c.bar,
      borderRadius: BorderRadius.circular(22),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 330),
                    child: Segmented<ShapeKind>(
                      items: [for (final k in ShapeKind.values) (k, k.label)],
                      value: s.kind,
                      onChanged: (k) {
                        s
                          ..kind = k
                          ..clear();
                        onChanged();
                      },
                    ),
                  ),
                ),
                if (s.kind == ShapeKind.pen)
                  ToolButton(icon: 'undo', label: tr('Take back the last point'), size: 44, onPressed: onUndoPoint),
                if (onMore != null)
                  ToolButton(icon: 'more', label: tr('More'), size: 44, selected: more, onPressed: onMore),
                ToolButton(icon: 'close', label: tr('Cancel'), size: 44, onPressed: onCancel),
                ToolButton(icon: 'check', label: tr('Done'), size: 44, onPressed: onDone),
              ],
            ),
            if (more)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: SizedBox(
                  width: 320,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (s.kind == ShapeKind.star) ...[
                        Segmented<bool>(
                          items: [(false, tr('Star')), (true, tr('Polygon'))],
                          value: s.polygon,
                          onChanged: (v) {
                            s.polygon = v;
                            onChanged();
                          },
                        ),
                        LabeledSlider(
                          label: tr(s.polygon ? 'Sides' : 'Points'),
                          value: s.points.toDouble(),
                          min: 3,
                          max: 12,
                          text: '${s.points}',
                          onChanged: (v) {
                            s.points = v.round();
                            onChanged();
                          },
                        ),
                        if (!s.polygon)
                          LabeledSlider(
                            label: tr('Inner points'),
                            value: s.inner,
                            min: 0.2,
                            max: 0.9,
                            text: '${(s.inner * 100).round()}%',
                            onChanged: (v) {
                              s.inner = v;
                              onChanged();
                            },
                          ),
                      ],
                      if (s.kind != ShapeKind.line)
                        SwitchListTile(
                          key: const Key('shape fill'),
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          title: Text(tr('Fill with the colour'), style: TextStyle(fontSize: 14, color: c.text)),
                          value: s.fill,
                          onChanged: (v) {
                            s.fill = v;
                            onChanged();
                          },
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
