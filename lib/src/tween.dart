import 'dart:math' as math;
import 'dart:ui';

import 'package:mpaint/mpaint.dart';

/// Part [t] (0..1) of the way from no change to [end], a move, turn and
/// uniform resize of a layer: turning and sizing happen round [centre], and
/// [centre] travels in a straight line to where [end] takes it. At 1 this is
/// [end] itself (flips aside).
ViewTransform tweenStep(ViewTransform end, Offset centre, double t) {
  final scale = end.scale, turn = end.rotation;
  final s = 1 + (scale - 1) * t;
  final r = turn * t;
  final target = end.apply(centre);
  final c = centre + (target - centre) * t;
  final sin = math.sin(r), cos = math.cos(r);
  final a = s * cos, b = s * sin, cc = -s * sin, d = s * cos;
  // p -> R S (p - centre) + c
  return ViewTransform(a, b, cc, d, c.dx - (a * centre.dx + cc * centre.dy), c.dy - (b * centre.dx + d * centre.dy));
}
