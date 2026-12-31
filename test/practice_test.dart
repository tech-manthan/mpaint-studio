import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpaint_studio/src/practice.dart';
import 'package:mpaint_studio/src/pose_figure.dart';
import 'package:mpaint_studio/src/shortcuts.dart';

void main() {
  test('a careful line scores high, a wobbly or short one low', () {
    const t = LineTarget(Offset(100, 100), Offset(500, 100));
    final good = [for (var i = 0; i <= 40; i++) Offset(100 + i * 10.0, 100 + (i.isEven ? 1.0 : -1.0))];
    final wobbly = [for (var i = 0; i <= 40; i++) Offset(100 + i * 10.0, 100 + math.sin(i / 3) * 40)];
    final short = [for (var i = 0; i <= 20; i++) Offset(100 + i * 10.0, 100)];
    expect(t.score(good), greaterThan(85));
    expect(t.score(wobbly), lessThan(40));
    expect(t.score(short), lessThan(50));
    // Drawn from the other end counts the same.
    expect(t.score(good.reversed.toList()), t.score(good));
  });

  test('an ellipse drawn all the way round scores high, half of one low', () {
    const t = EllipseTarget(Offset(300, 300), 120, 60, 0.4);
    final round = [for (var i = 0; i <= 90; i++) t.pointAt(i / 90 * 2 * math.pi)];
    final half = [for (var i = 0; i <= 45; i++) t.pointAt(i / 90 * 2 * math.pi)];
    final circle = [for (var i = 0; i <= 90; i++) const Offset(300, 300) + Offset.fromDirection(i / 90 * 6.283, 90)];
    expect(t.score(round), greaterThan(95));
    expect(t.score(half), lessThan(20));
    expect(t.score(circle), lessThan(40));
  });

  test('drills stay on the canvas', () {
    final r = math.Random(4);
    for (final kind in [PracticeKind.lines, PracticeKind.ellipses]) {
      final d = makeDrills(kind, const Size(800, 600), r);
      expect(d.length, 10);
      for (final t in d) {
        final pts = switch (t) {
          LineTarget(:final a, :final b) => [a, b],
          final EllipseTarget e => [for (var i = 0; i < 16; i++) e.pointAt(i / 16 * 6.283)],
        };
        for (final p in pts) {
          expect(p.dx, inInclusiveRange(0, 800));
          expect(p.dy, inInclusiveRange(0, 600));
        }
      }
    }
  });

  test('random poses keep the figure in one piece', () {
    final r = math.Random(1);
    final base = PosePreset.stand.pose;
    for (var n = 0; n < 30; n++) {
      final p = randomPose(r);
      for (final (a, b) in Pose.bones) {
        final want = (base[b] - base[a]).distance;
        // Each preset has its own lengths, so only check nothing flew apart.
        expect((p[b] - p[a]).distance, lessThan(want * 3 + 0.2));
      }
    }
  });

  test('shortcuts: the usual ones, changes, and saving', () {
    var m = ShortcutMap();
    expect(m[OtherTrigger.tap2], StudioAction.undo);
    expect(m[KeyTrigger(LogicalKeyboardKey.keyB)], StudioAction.brush);
    expect(m.buttonsUsed, isTrue);
    m = m
        .set(OtherTrigger.penButton, StudioAction.eraserToggle)
        .set(KeyTrigger(LogicalKeyboardKey.keyQ), StudioAction.eraser);
    m = m.set(KeyTrigger(LogicalKeyboardKey.keyB), StudioAction.none);
    final back = ShortcutMap.fromJson(m.toJson());
    expect(back[OtherTrigger.penButton], StudioAction.eraserToggle);
    expect(back[KeyTrigger(LogicalKeyboardKey.keyQ)], StudioAction.eraser);
    expect(back[KeyTrigger(LogicalKeyboardKey.keyB)], StudioAction.none);
    expect(back.keys.map((k) => k.$1.label), contains('Q'));
    expect(back.keys.map((k) => k.$1.label), isNot(contains('B')));
    // Setting a key back to what it was drops the change.
    expect(ShortcutMap().set(OtherTrigger.tap2, StudioAction.undo).changed, isFalse);
    final none = OtherTrigger.values.fold(ShortcutMap(), (m, t) => t.group == 1 ? m.set(t, StudioAction.none) : m);
    expect(none.buttonsUsed, isFalse);
    expect(KeyTrigger.reserved(LogicalKeyboardKey.enter), isTrue);
  });
}
