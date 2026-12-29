import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/comic_page.dart';

void main() {
  test('panels fill the page inside the margin with even gaps', () {
    for (final l in PanelLayout.values) {
      final ps = l.panels(const Size(1000, 1400), 50, 20);
      expect(ps, hasLength(l.parts.length));
      for (final p in ps) {
        expect(p.left, greaterThanOrEqualTo(50 - 1e-6), reason: l.name);
        expect(p.right, lessThanOrEqualTo(950 + 1e-6), reason: l.name);
        expect(p.bottom, lessThanOrEqualTo(1350 + 1e-6), reason: l.name);
        expect(p.width, greaterThan(100), reason: l.name);
        for (final q in ps) {
          if (identical(p, q)) continue;
          expect(p.overlaps(q), isFalse, reason: '${l.name}: panels never overlap');
        }
      }
    }
    final four = PanelLayout.four.panels(const Size(1000, 1000), 0, 20);
    expect(four[1].left - four[0].right, closeTo(20, 1e-9));
  });

  testWidgets('the panels layer has borders, paper in the gaps and clear panels', (tester) async {
    await tester.runAsync(() async {
      final px = (await renderPanels(
        PanelLayout.twoRows,
        const Size(200, 300),
        margin: 10,
        gutter: 10,
        line: 4,
        ink: const Color(0xFF000000),
        paper: const Color(0xFFFFFFFF),
      ))!;
      expect((px.width, px.height), (200, 300));
      int alpha(int x, int y) => px.rgba[(y * 200 + x) * 4 + 3];
      int red(int x, int y) => px.rgba[(y * 200 + x) * 4];
      expect((alpha(2, 2), red(2, 2)), (255, 255), reason: 'margin is paper');
      expect((alpha(100, 150), red(100, 150)), (255, 255), reason: 'gap between rows is paper');
      expect(alpha(100, 70), 0, reason: 'inside a panel is clear');
      expect((alpha(12, 70), red(12, 70)), (255, 0), reason: 'border');
    });
  });
}
