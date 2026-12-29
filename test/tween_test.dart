import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/tween.dart';

void main() {
  test('tween steps go from no change to the end, the centre in a straight line', () {
    const centre = Offset(100, 100);
    final end = ViewTransform.from(scale: 2, rotation: 0.8, tx: 50, ty: -30);
    final zero = tweenStep(end, centre, 0);
    for (final p in [const Offset(0, 0), const Offset(37, 250)]) {
      expect((zero.apply(p) - p).distance, lessThan(1e-9));
      expect((tweenStep(end, centre, 1).apply(p) - end.apply(p)).distance, lessThan(1e-6));
    }
    final half = tweenStep(end, centre, 0.5);
    expect((half.apply(centre) - (centre + end.apply(centre)) / 2).distance, lessThan(1e-9));
    expect(half.scale, closeTo(1.5, 1e-9));
    expect(half.rotation, closeTo(0.4, 1e-9));
  });
}
