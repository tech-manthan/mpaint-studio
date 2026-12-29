import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// The joints of the pose figure.
enum Joint {
  pelvis,
  chest,
  neck,
  head,
  shoulderL,
  elbowL,
  handL,
  shoulderR,
  elbowR,
  handR,
  hipL,
  kneeL,
  footL,
  hipR,
  kneeR,
  footR,
}

/// Which joint each one hangs from (the pelvis hangs from none).
const _parent = {
  Joint.chest: Joint.pelvis,
  Joint.neck: Joint.chest,
  Joint.head: Joint.neck,
  Joint.shoulderL: Joint.chest,
  Joint.elbowL: Joint.shoulderL,
  Joint.handL: Joint.elbowL,
  Joint.shoulderR: Joint.chest,
  Joint.elbowR: Joint.shoulderR,
  Joint.handR: Joint.elbowR,
  Joint.hipL: Joint.pelvis,
  Joint.kneeL: Joint.hipL,
  Joint.footL: Joint.kneeL,
  Joint.hipR: Joint.pelvis,
  Joint.kneeR: Joint.hipR,
  Joint.footR: Joint.kneeR,
};

/// A pose: where each joint is, in a box one unit tall (y down, the feet
/// near 1 when standing).
class Pose {
  const Pose(this.at);
  final Map<Joint, Offset> at;

  Offset operator [](Joint j) => at[j] ?? Offset.zero;

  /// The joints that hang from [j], all the way down.
  static Iterable<Joint> below(Joint j) sync* {
    for (final e in _parent.entries) {
      if (e.value == j) {
        yield e.key;
        yield* below(e.key);
      }
    }
  }

  /// [j] dragged towards [to]: its bone turns round its parent and keeps
  /// its length, and everything below turns with it. The pelvis moves the
  /// whole figure.
  Pose drag(Joint j, Offset to) {
    final next = Map.of(at);
    final parent = _parent[j];
    if (parent == null) {
      final d = to - this[j];
      next.updateAll((_, v) => v + d);
      return Pose(next);
    }
    final p = this[parent];
    final from = this[j] - p, want = to - p;
    if (want.distance < 1e-6 || from.distance < 1e-6) return this;
    final turn = want.direction - from.direction;
    Offset rot(Offset v) {
      final r = v - p;
      final c = math.cos(turn), s = math.sin(turn);
      return p + Offset(r.dx * c - r.dy * s, r.dx * s + r.dy * c);
    }

    for (final k in [j, ...below(j)]) {
      next[k] = rot(this[k]);
    }
    return Pose(next);
  }

  /// Mirrored left to right round the middle of the figure.
  Pose flipped() {
    final mid = this[Joint.pelvis].dx;
    return Pose({for (final e in at.entries) e.key: Offset(2 * mid - e.value.dx, e.value.dy)});
  }

  /// The bones, as pairs of joints.
  static Iterable<(Joint, Joint)> get bones => _parent.entries.map((e) => (e.value, e.key));
}

Pose _pose(List<double> xy) => Pose({for (final (i, j) in Joint.values.indexed) j: Offset(xy[i * 2], xy[i * 2 + 1])});

/// Starting poses.
enum PosePreset {
  stand('Standing', [
    .5, .52, .5, .3, .5, .2, .5, .12, .41, .23, .38, .37, .37, .5, .59, .23, .62, .37, .63, .5, //
    .45, .53, .45, .75, .45, .97, .55, .53, .55, .75, .55, .97,
  ]),
  walk('Walking', [
    .5, .52, .51, .3, .52, .2, .53, .12, .43, .23, .47, .37, .52, .48, .61, .23, .58, .37, .52, .5, //
    .46, .53, .4, .74, .33, .94, .54, .53, .6, .74, .6, .97,
  ]),
  run('Running', [
    .5, .52, .55, .31, .58, .21, .61, .13, .48, .24, .4, .33, .48, .4, .65, .25, .74, .34, .78, .25, //
    .46, .53, .37, .68, .23, .78, .54, .53, .64, .7, .62, .93,
  ]),
  sit('Sitting', [
    .45, .62, .45, .4, .45, .3, .46, .22, .36, .33, .38, .47, .5, .55, .54, .33, .58, .47, .68, .55, //
    .41, .63, .62, .63, .62, .88, .5, .63, .7, .64, .7, .89,
  ]),
  jump('Jumping', [
    .5, .5, .5, .28, .5, .18, .5, .1, .41, .21, .32, .1, .27, .0, .59, .21, .68, .1, .73, .0, //
    .45, .51, .38, .66, .45, .8, .55, .51, .62, .66, .55, .8,
  ]);

  const PosePreset(this.title, this.xy);
  final String title;
  final List<double> xy;

  Pose get pose => _pose(xy);
}

/// Paints [pose] in a box of [size]: a simple wooden-doll figure with a
/// head, a chest and hips, and limbs with round joints.
void paintPose(Canvas canvas, Size size, Pose pose, Color color, {Joint? active, bool handles = false}) {
  final s = size.height;
  Offset at(Joint j) => Offset(pose[j].dx * s + (size.width - s) / 2, pose[j].dy * s);
  final fill = Paint()..color = color.withValues(alpha: color.a * 0.35);
  final line = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.5, s * 0.004)
    ..strokeJoin = StrokeJoin.round;
  void limb(Joint a, Joint b, double w) {
    final limb = Paint()
      ..color = fill.color
      ..strokeWidth = w * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(at(a), at(b), limb);
    final dir = at(b) - at(a);
    if (dir.distance < 1) return;
    final n = Offset(-dir.dy, dir.dx) / dir.distance * (w * s / 2);
    canvas.drawLine(at(a) + n, at(b) + n, line);
    canvas.drawLine(at(a) - n, at(b) - n, line);
  }

  // Chest and hips as boxes between the shoulders and the hips.
  final torso = Path()
    ..moveTo(at(Joint.shoulderL).dx, at(Joint.shoulderL).dy)
    ..lineTo(at(Joint.shoulderR).dx, at(Joint.shoulderR).dy)
    ..lineTo(at(Joint.hipR).dx, at(Joint.hipR).dy)
    ..lineTo(at(Joint.hipL).dx, at(Joint.hipL).dy)
    ..close();
  canvas.drawPath(torso, fill);
  canvas.drawPath(torso, line);
  for (final (a, b, w) in [
    (Joint.neck, Joint.head, 0.045),
    (Joint.shoulderL, Joint.elbowL, 0.05),
    (Joint.elbowL, Joint.handL, 0.042),
    (Joint.shoulderR, Joint.elbowR, 0.05),
    (Joint.elbowR, Joint.handR, 0.042),
    (Joint.hipL, Joint.kneeL, 0.07),
    (Joint.kneeL, Joint.footL, 0.055),
    (Joint.hipR, Joint.kneeR, 0.07),
    (Joint.kneeR, Joint.footR, 0.055),
  ]) {
    limb(a, b, w);
  }
  // The head, an oval a little taller than wide.
  final head = Rect.fromCenter(center: at(Joint.head), width: s * 0.09, height: s * 0.115);
  canvas.drawOval(head, Paint()..color = color.withValues(alpha: color.a * 0.45));
  canvas.drawOval(head, line);
  // A line down the middle of the chest shows which way it faces.
  canvas.drawLine(at(Joint.chest), at(Joint.pelvis), line);
  for (final j in Joint.values) {
    if (j == Joint.head) continue;
    canvas.drawCircle(at(j), s * 0.012, Paint()..color = color);
  }
  if (handles) {
    for (final j in Joint.values) {
      canvas.drawCircle(
        at(j),
        j == active ? s * 0.03 : s * 0.022,
        Paint()
          ..color = (j == Joint.pelvis ? const Color(0xFFE0457B) : const Color(0xFF1E6FD9)).withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }
}

/// A page to pose the figure, then put it on the drawing as a guide.
class PoseFigurePage extends StatefulWidget {
  const PoseFigurePage({super.key, required this.onAdd});
  final void Function(Pose pose) onAdd;

  @override
  State<PoseFigurePage> createState() => _PoseFigurePageState();
}

class _PoseFigurePageState extends State<PoseFigurePage> {
  Pose _pose = PosePreset.stand.pose;
  Joint? _drag;

  Joint? _hit(Offset p, Size size) {
    final s = size.height;
    Joint? best;
    var bestD = 28.0;
    for (final j in Joint.values) {
      final at = Offset(_pose[j].dx * s + (size.width - s) / 2, _pose[j].dy * s);
      final d = (at - p).distance;
      if (d < bestD) {
        best = j;
        bestD = d;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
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
                  Expanded(
                    child: Text(
                      tr('Pose figure'),
                      style: TextStyle(fontFamily: titleFont, fontSize: 24, fontWeight: FontWeight.w700),
                    ),
                  ),
                  ToolButton(
                    icon: 'flip',
                    label: tr('Flip the pose'),
                    onPressed: () => setState(() => _pose = _pose.flipped()),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                tr('Drag a joint to bend the figure; the pink one at the hips moves all of it.'),
                style: TextStyle(fontSize: 13, color: c.text2),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in PosePreset.values)
                    ActionChip(label: Text(tr(p.title)), onPressed: () => setState(() => _pose = p.pose)),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: StudioColors.paper,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.line),
                  ),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final size = Size(box.maxWidth - 24, box.maxHeight - 24);
                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: RawGestureDetector(
                          gestures: {
                            EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                              EagerGestureRecognizer.new,
                              (_) {},
                            ),
                          },
                          child: Listener(
                            key: const Key('pose area'),
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: (e) => setState(() => _drag = _hit(e.localPosition, size)),
                            onPointerMove: (e) {
                              final j = _drag;
                              if (j == null) return;
                              final s = size.height;
                              final to = Offset(
                                (e.localPosition.dx - (size.width - s) / 2) / s,
                                e.localPosition.dy / s,
                              );
                              setState(() => _pose = _pose.drag(j, to));
                            },
                            onPointerUp: (_) => setState(() => _drag = null),
                            child: CustomPaint(size: size, painter: _PosePainter(_pose, _drag)),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              StudioButton('Add to the drawing', onPressed: () => widget.onAdd(_pose)),
              const SizedBox(height: 4),
              Text(
                tr('It goes on a faint layer at the bottom, to draw over.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: c.text2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PosePainter extends CustomPainter {
  _PosePainter(this.pose, this.active);
  final Pose pose;
  final Joint? active;

  @override
  void paint(Canvas canvas, Size size) =>
      paintPose(canvas, size, pose, const Color(0xFF3B6FB6), active: active, handles: true);

  @override
  bool shouldRepaint(_PosePainter old) => old.pose != pose || old.active != active;
}
