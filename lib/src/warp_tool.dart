import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// How a warp bends the layer.
enum WarpKind {
  mesh('Mesh'),
  pins('Pins');

  const WarpKind(this.label);
  final String label;
}

/// A warp in progress: a mesh of points over [box], or pins.
class WarpState {
  WarpState(this.kind, this.box, {int size = 3}) : cols = size, rows = size {
    reset();
  }

  WarpKind kind;
  Rect box;
  int cols, rows;
  final mesh = <Offset>[];
  final pinsFrom = <Offset>[];
  final pinsTo = <Offset>[];
  int? _dragging;
  Offset? _downAt;
  bool _moved = false;

  Offset home(int c, int r) => Offset(box.left + box.width * c / (cols - 1), box.top + box.height * r / (rows - 1));

  void reset() {
    mesh
      ..clear()
      ..addAll([
        for (var r = 0; r < rows; r++)
          for (var c = 0; c < cols; c++) home(c, r),
      ]);
    pinsFrom.clear();
    pinsTo.clear();
  }

  /// Changes the mesh to [size] by [size] points, starting over.
  void resize(int size) {
    cols = size;
    rows = size;
    reset();
  }

  bool get changed => switch (kind) {
    WarpKind.mesh => [
      for (var r = 0; r < rows; r++)
        for (var c = 0; c < cols; c++) (mesh[r * cols + c] - home(c, r)).distance > 0.5,
    ].any((m) => m),
    WarpKind.pins => [for (var i = 0; i < pinsFrom.length; i++) (pinsTo[i] - pinsFrom[i]).distance > 0.5].any((m) => m),
  };

  List<Offset> get _handles => kind == WarpKind.mesh ? mesh : pinsTo;

  int? _nearest(Offset p, double reach) {
    int? best;
    var bestD = reach;
    for (final (i, h) in _handles.indexed) {
      final d = (h - p).distance;
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  /// A drag on the drawing at [p] (canvas pixels). [reach] is how close,
  /// in canvas pixels, a handle has to be to pick it up. Returns whether
  /// the warp changed and should be sent again.
  bool down(Offset p, double reach) {
    _downAt = p;
    _moved = false;
    _dragging = _nearest(p, reach);
    if (_dragging == null && kind == WarpKind.pins && pinsFrom.length < 24) {
      // A new pin where the drag starts.
      pinsFrom.add(p);
      pinsTo.add(p);
      _dragging = pinsTo.length - 1;
      _moved = true;
    }
    return false;
  }

  bool move(Offset p) {
    final i = _dragging;
    if (i == null) return false;
    if (!_moved && (p - (_downAt ?? p)).distance < 2) return false;
    _moved = true;
    _handles[i] = p;
    return true;
  }

  /// The end of a drag. A tap on a pin without moving it takes it away.
  bool up() {
    final i = _dragging;
    _dragging = null;
    if (i != null && !_moved && kind == WarpKind.pins) {
      pinsFrom.removeAt(i);
      pinsTo.removeAt(i);
      return true;
    }
    return false;
  }

  /// Draws the mesh or the pins over the drawing.
  void paint(Canvas canvas, Offset Function(Offset) toScreen) {
    final line = Paint()
      ..color = const Color(0xCC1E6FD9)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final under = Paint()
      ..color = const Color(0x99FFFFFF)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke;
    final dot = Paint()..color = const Color(0xFF1E6FD9);
    final ring = Paint()..color = const Color(0xFFFFFFFF);
    if (kind == WarpKind.mesh) {
      final path = Path();
      Offset at(int c, int r) => toScreen(_meshPoint(c.toDouble(), r.toDouble()));
      for (var r = 0; r < rows; r++) {
        _curve(path, [for (var k = 0; k <= (cols - 1) * 8; k++) toScreen(_meshPoint(k / 8, r.toDouble()))]);
      }
      for (var c = 0; c < cols; c++) {
        _curve(path, [for (var k = 0; k <= (rows - 1) * 8; k++) toScreen(_meshPoint(c.toDouble(), k / 8))]);
      }
      canvas
        ..drawPath(path, under)
        ..drawPath(path, line);
      for (var r = 0; r < rows; r++) {
        for (var c = 0; c < cols; c++) {
          canvas
            ..drawCircle(at(c, r), 8, ring)
            ..drawCircle(at(c, r), 6, dot);
        }
      }
    } else {
      final still = Paint()..color = const Color(0xFF6B6B6B);
      for (var i = 0; i < pinsTo.length; i++) {
        final from = toScreen(pinsFrom[i]), to = toScreen(pinsTo[i]);
        final moved = (pinsTo[i] - pinsFrom[i]).distance > 0.5;
        if (moved) {
          canvas
            ..drawLine(from, to, under)
            ..drawLine(from, to, line);
        }
        canvas
          ..drawCircle(to, 10, ring)
          ..drawCircle(to, 7, moved ? dot : still);
      }
    }
  }

  void _curve(Path path, List<Offset> pts) {
    for (final (i, p) in pts.indexed) {
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
  }

  /// A point of the bent mesh at grid position ([u], [v]), following the
  /// same smooth curve as the engine.
  Offset _meshPoint(double u, double v) {
    Offset disp(int c, int r) {
      c = c.clamp(0, cols - 1);
      r = r.clamp(0, rows - 1);
      return mesh[r * cols + c] - home(c, r);
    }

    double cm(double p0, double p1, double p2, double p3, double t) {
      final t2 = t * t;
      return 0.5 *
          (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t2 * t);
    }

    final ci = math.min(u.floor(), cols - 2), ri = math.min(v.floor(), rows - 2);
    final tu = u - ci, tv = v - ri;
    double comp(double Function(Offset) k) {
      double row(int r) => cm(k(disp(ci - 1, r)), k(disp(ci, r)), k(disp(ci + 1, r)), k(disp(ci + 2, r)), tu);
      return cm(row(ri - 1), row(ri), row(ri + 1), row(ri + 2), tv);
    }

    final base = Offset(box.left + box.width * u / (cols - 1), box.top + box.height * v / (rows - 1));
    return base + Offset(comp((o) => o.dx), comp((o) => o.dy));
  }
}

/// The bar while warping: mesh or pins, start over, cancel and done, and
/// under More the mesh's size.
class WarpBar extends StatelessWidget {
  const WarpBar({
    super.key,
    required this.kind,
    required this.meshSize,
    required this.onKind,
    required this.onMeshSize,
    required this.onReset,
    required this.onCancel,
    required this.onDone,
    this.more = false,
    this.onMore,
  });
  final WarpKind kind;
  final int meshSize;
  final ValueChanged<WarpKind> onKind;
  final ValueChanged<int> onMeshSize;
  final VoidCallback onReset, onCancel, onDone;
  final bool more;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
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
                SizedBox(
                  width: 180,
                  child: Segmented<WarpKind>(
                    items: [for (final k in WarpKind.values) (k, k.label)],
                    value: kind,
                    onChanged: onKind,
                  ),
                ),
                ToolButton(icon: 'reset', label: tr('Start the warp over'), size: 44, onPressed: onReset),
                if (onMore != null)
                  ToolButton(icon: 'more', label: tr('More'), size: 44, selected: more, onPressed: onMore),
                ToolButton(icon: 'close', label: tr('Cancel the warp'), size: 44, onPressed: onCancel),
                ToolButton(icon: 'check', label: tr('Done'), size: 44, onPressed: onDone),
              ],
            ),
            if (more && kind == WarpKind.mesh)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Text(tr('Mesh points'), style: TextStyle(fontSize: 13, color: c.text2)),
                    SizedBox(
                      width: 180,
                      child: Segmented<int>(
                        items: const [(3, '3 × 3'), (4, '4 × 4'), (5, '5 × 5')],
                        value: meshSize,
                        onChanged: onMeshSize,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
