import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/color_models.dart';
import 'package:mpaint_studio/src/print_preview.dart';

void main() {
  double chroma(Lab l) => math.sqrt(l.a * l.a + l.b * l.b);

  test('print keeps soft colours, dulls screen-bright ones', () {
    final skin = toLab(const Color(0xFFD9A98A));
    expect(chroma(printLab(skin)), closeTo(chroma(skin), 2));
    final rgbBlue = toLab(const Color(0xFF0040FF));
    expect(chroma(printLab(rgbBlue)), lessThan(chroma(rgbBlue) * 0.8));
    final neon = toLab(const Color(0xFF00FF40));
    expect(chroma(printLab(neon)), lessThan(chroma(neon) * 0.8));
    // White is paper, black is ink.
    expect(printLab(toLab(const Color(0xFFFFFFFF))).l, lessThan(97));
    expect(printLab(toLab(const Color(0xFF000000))).l, greaterThan(10));
  });

  test('the estimate marks the bright half and shrinks big pictures', () {
    const w = 400, h = 100;
    final px = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = (y * w + x) * 4;
        // Left half a soft grey-brown, right half screen green.
        final bright = x >= w / 2;
        px.setAll(i, bright ? [0, 255, 64, 255] : [150, 130, 110, 255]);
      }
    }
    final e = estimatePrint((rgba: px, width: w, height: h, maxSide: 200));
    expect((e.width, e.height), (200, 50));
    expect(e.changedShare, closeTo(0.5, 0.05));
    expect(e.printed.length, 200 * 50 * 4);
    // Some magenta stripes on the right, none on the left.
    bool magenta(int x, int y) {
      final i = (y * 200 + x) * 4;
      return e.marked[i] == 255 && e.marked[i + 1] == 0;
    }

    expect(List.generate(8, (k) => magenta(150 + k, 10)).any((m) => m), isTrue);
    expect(List.generate(8, (k) => magenta(20 + k, 10)).any((m) => m), isFalse);
  });

  testWidgets('the print preview page says how much will print duller', (tester) async {
    const w = 60, h = 40;
    final px = Uint8List(w * h * 4);
    for (var i = 0; i < w * h; i++) {
      px.setAll(i * 4, i % w < 30 ? [255, 0, 255, 255] : [200, 190, 170, 255]);
    }
    await tester.pumpWidget(
      MaterialApp(
        home: PrintPreviewPage(rgba: px, width: w, height: h),
      ),
    );
    for (var i = 0; i < 40 && find.textContaining('will print duller').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.textContaining('will print duller'), findsOneWidget);
    await tester.tap(find.text('What changes'));
    await tester.pump();
    expect(find.byType(RawImage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
