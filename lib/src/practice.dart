import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'pose_figure.dart';
import 'theme.dart';
import 'ui.dart';

/// What to practise.
enum PracticeKind {
  gesture('Timed poses'),
  lines('Straight lines'),
  ellipses('Ellipses');

  const PracticeKind(this.label);
  final String label;
}

/// A new pose for gesture drawing, made here from the pose figure so no
/// outside pictures are used: a starting pose with every limb turned a
/// little at random, sometimes mirrored.
Pose randomPose(math.Random r) {
  var p = PosePreset.values[r.nextInt(PosePreset.values.length)].pose;
  const swing = {
    Joint.chest: 0.35,
    Joint.head: 0.4,
    Joint.elbowL: 0.9,
    Joint.handL: 0.9,
    Joint.elbowR: 0.9,
    Joint.handR: 0.9,
    Joint.kneeL: 0.6,
    Joint.footL: 0.7,
    Joint.kneeR: 0.6,
    Joint.footR: 0.7,
  };
  for (final MapEntry(key: j, value: most) in swing.entries) {
    final parent = Pose.bones.firstWhere((b) => b.$2 == j).$1;
    final a = (r.nextDouble() * 2 - 1) * most;
    final v = p[j] - p[parent];
    final c = math.cos(a), s = math.sin(a);
    p = p.drag(j, p[parent] + Offset(v.dx * c - v.dy * s, v.dx * s + v.dy * c));
  }
  return r.nextBool() ? p.flipped() : p;
}

/// [pose] drawn on paper, to show in the reference window.
Future<ui.Image> poseImage(Pose pose, {int size = 480, Color ink = const Color(0xFF3B3631)}) {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec)..drawColor(const Color(0xFFF7F2E8), BlendMode.src);
  const pad = 0.08;
  canvas
    ..translate(size * pad, size * pad)
    ..scale(1 - pad * 2);
  paintPose(canvas, Size(size.toDouble(), size.toDouble()), pose, ink);
  return rec.endRecording().toImage(size, size);
}

/// One line or ellipse to draw over, and how near a stroke came to it.
sealed class DrillTarget {
  const DrillTarget();

  /// Draws the target faintly, in screen space.
  void paint(Canvas canvas, Offset Function(Offset) toScreen, Color color);

  /// 0 to 100: how closely [stroke] (canvas points) follows the target.
  int score(List<Offset> stroke);
}

/// A straight line from [a] to [b], shown as two dots and a faint line.
class LineTarget extends DrillTarget {
  const LineTarget(this.a, this.b);
  final Offset a, b;

  @override
  void paint(Canvas canvas, Offset Function(Offset) toScreen, Color color) {
    final p = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final sa = toScreen(a), sb = toScreen(b);
    canvas.drawLine(sa, sb, p);
    final dot = Paint()..color = color.withValues(alpha: 0.8);
    canvas
      ..drawCircle(sa, 6, dot)
      ..drawCircle(sb, 6, dot);
  }

  @override
  int score(List<Offset> stroke) {
    if (stroke.length < 2) return 0;
    final len = (b - a).distance;
    if (len < 1) return 0;
    final dir = (b - a) / len;
    // How far each point strays from the line, and how near the ends are.
    var off = 0.0;
    for (final p in stroke) {
      final v = p - a;
      off += (v.dx * dir.dy - v.dy * dir.dx).abs();
    }
    off /= stroke.length;
    final s0 = stroke.first, s1 = stroke.last;
    final ends = math.min((s0 - a).distance + (s1 - b).distance, (s0 - b).distance + (s1 - a).distance) / 2;
    final miss = off / (len * 0.03) + ends / (len * 0.08);
    return (100 * math.exp(-miss / 2)).round().clamp(0, 100);
  }
}

/// An ellipse round [centre] with radii [rx] and [ry], turned by [angle].
class EllipseTarget extends DrillTarget {
  const EllipseTarget(this.centre, this.rx, this.ry, this.angle);
  final Offset centre;
  final double rx, ry, angle;

  Offset pointAt(double t) {
    final x = math.cos(t) * rx, y = math.sin(t) * ry;
    final c = math.cos(angle), s = math.sin(angle);
    return centre + Offset(x * c - y * s, x * s + y * c);
  }

  @override
  void paint(Canvas canvas, Offset Function(Offset) toScreen, Color color) {
    final path = Path();
    for (var i = 0; i <= 72; i++) {
      final p = toScreen(pointAt(i / 72 * 2 * math.pi));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(toScreen(centre), 4, Paint()..color = color.withValues(alpha: 0.6));
  }

  @override
  int score(List<Offset> stroke) {
    if (stroke.length < 8) return 0;
    final c = math.cos(-angle), s = math.sin(-angle);
    var off = 0.0, swept = 0.0;
    double? last;
    for (final p in stroke) {
      final v = p - centre;
      final x = (v.dx * c - v.dy * s) / rx, y = (v.dx * s + v.dy * c) / ry;
      off += (math.sqrt(x * x + y * y) - 1).abs();
      final t = math.atan2(y, x);
      if (last != null) {
        var d = t - last;
        if (d > math.pi) d -= 2 * math.pi;
        if (d < -math.pi) d += 2 * math.pi;
        swept += d;
      }
      last = t;
    }
    off /= stroke.length;
    // Most of the way round, and not far off the line.
    final round = (swept.abs() / (2 * math.pi)).clamp(0.0, 1.0);
    final miss = off / 0.05 + (1 - round) / 0.08;
    return (100 * math.exp(-miss / 2)).round().clamp(0, 100);
  }
}

/// [count] targets spread over a canvas of [size].
List<DrillTarget> makeDrills(PracticeKind kind, Size size, math.Random r, {int count = 10}) {
  final m = math.min(size.width, size.height);
  Offset inside(double margin) =>
      Offset(margin + r.nextDouble() * (size.width - 2 * margin), margin + r.nextDouble() * (size.height - 2 * margin));
  return [
    for (var i = 0; i < count; i++)
      if (kind == PracticeKind.ellipses)
        () {
          final rx = m * (0.06 + r.nextDouble() * 0.14);
          final ry = rx * (0.35 + r.nextDouble() * 0.65);
          return EllipseTarget(inside(rx + m * 0.05), rx, ry, r.nextDouble() * math.pi);
        }()
      else
        () {
          final len = m * (0.18 + r.nextDouble() * 0.32);
          final a = inside(m * 0.08);
          final t = r.nextDouble() * 2 * math.pi;
          var b = a + Offset(math.cos(t), math.sin(t)) * len;
          b = Offset(b.dx.clamp(m * 0.05, size.width - m * 0.05), b.dy.clamp(m * 0.05, size.height - m * 0.05));
          return LineTarget(a, b);
        }(),
  ];
}

/// Picks what to practise and for how long.
class PracticeSheet extends StatefulWidget {
  const PracticeSheet({super.key, required this.onStart});
  final void Function(PracticeKind kind, int seconds) onStart;

  @override
  State<PracticeSheet> createState() => _PracticeSheetState();
}

class _PracticeSheetState extends State<PracticeSheet> {
  PracticeKind _kind = PracticeKind.gesture;
  int _seconds = 60;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          SheetHead(tr('Practice'), onClose: () => Navigator.pop(context)),
          Segmented<PracticeKind>(
            items: [for (final k in PracticeKind.values) (k, k.label)],
            value: _kind,
            onChanged: (k) => setState(() => _kind = k),
          ),
          Text(
            tr(switch (_kind) {
              PracticeKind.gesture =>
                'A new pose shows in the reference window every so often. Draw it quickly on a new layer each time.',
              PracticeKind.lines => 'Draw a line from dot to dot in one stroke. Ten lines, each with a score.',
              PracticeKind.ellipses =>
                'Draw over each ellipse in one stroke, all the way round. Ten, each with a score.',
            }),
            style: TextStyle(fontSize: 13, color: c.text2),
          ),
          if (_kind == PracticeKind.gesture)
            Segmented<int>(
              items: const [(30, '30 s'), (60, '1 min'), (120, '2 min'), (300, '5 min')],
              value: _seconds,
              onChanged: (s) => setState(() => _seconds = s),
            ),
          StudioButton('Start', onPressed: () => widget.onStart(_kind, _seconds)),
        ],
      ),
    );
  }
}

/// Shows how the practice is going, with next and stop.
class PracticeBar extends StatelessWidget {
  const PracticeBar({
    super.key,
    required this.text,
    required this.onStop,
    this.onNext,
    this.onPause,
    this.paused = false,
  });
  final String text;
  final VoidCallback onStop;
  final VoidCallback? onNext, onPause;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Material(
      color: c.bar,
      borderRadius: BorderRadius.circular(22),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: c.text,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (onPause != null)
              ToolButton(
                icon: paused ? 'play' : 'pause',
                label: tr(paused ? 'Carry on' : 'Pause'),
                size: 44,
                onPressed: onPause,
              ),
            if (onNext != null) ToolButton(icon: 'pose', label: tr('Next pose'), size: 44, onPressed: onNext),
            ToolButton(icon: 'close', label: tr('Stop practising'), size: 44, onPressed: onStop),
          ],
        ),
      ),
    );
  }
}
