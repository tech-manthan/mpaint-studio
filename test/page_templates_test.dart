import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/page_templates.dart';

void main() {
  int inkedRows(List<int> rgba, int w, int h) {
    var rows = 0;
    for (var y = 0; y < h; y++) {
      var n = 0;
      for (var x = 0; x < w; x++) {
        if (rgba[(y * w + x) * 4 + 3] > 0) n++;
      }
      if (n > w / 2) rows++;
    }
    return rows;
  }

  testWidgets('writing lines: Hindi rows have a strong headline; every style draws lines', (tester) async {
    await tester.runAsync(() async {
      const page = Size(400, 600);
      for (final s in WritingLines.values) {
        final px = (await renderLayer(page, (c) => paintWritingLines(c, page, s, 60, const Color(0xFF0000FF))))!;
        expect(inkedRows(px.rgba, 400, 600), greaterThan(4), reason: s.name);
      }
      // The Hindi headline is thicker than its base line.
      final hindi = (await renderLayer(
        page,
        (c) => paintWritingLines(c, page, WritingLines.hindi, 100, const Color(0xFF0000FF)),
      ))!;
      final runs = <int>[];
      var run = 0;
      for (var y = 0; y < 600; y++) {
        final on = hindi.rgba[(y * 400 + 201) * 4 + 3] > 0;
        if (on) {
          run++;
        } else if (run > 0) {
          runs.add(run);
          run = 0;
        }
      }
      expect(runs.reduce(math.max), greaterThan(runs.reduce(math.min)), reason: 'headline vs base line: $runs');
    });
  });

  testWidgets('rangoli starts: kolam dots in a diamond, rings for rangoli and mandala', (tester) async {
    await tester.runAsync(() async {
      const page = Size(500, 500);
      final kolam = (await renderLayer(
        page,
        (c) => paintRangoliGuide(c, page, RangoliStart.kolam, 7, const Color(0xFF000000)),
      ))!;
      int a(int x, int y) => kolam.rgba[(y * 500 + x) * 4 + 3];
      expect(a(250, 250), greaterThan(0), reason: 'a dot in the middle');
      expect(a(10, 10), 0, reason: 'no dots in the corners of the diamond');
      for (final r in [RangoliStart.rangoli, RangoliStart.mandala]) {
        final px = (await renderLayer(page, (c) => paintRangoliGuide(c, page, r, 7, const Color(0xFF000000))))!;
        var ink = 0;
        for (var i = 3; i < px.rgba.length; i += 4) {
          if (px.rgba[i] > 0) ink++;
        }
        expect(ink, greaterThan(2000), reason: r.name);
      }
      expect(RangoliStart.mandala.symmetry(const Offset(250, 250)).count, 12);
      expect(RangoliStart.kolam.symmetry(Offset.zero).kind, MPaintSymmetryKind.quadrant);
    });
  });
}
