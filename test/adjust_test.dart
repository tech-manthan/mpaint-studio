import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/adjust_sheet.dart';
import 'package:mpaint_studio/src/theme.dart';
import 'package:mpaint_studio/src/toolbars.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: studioTheme(Brightness.light),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );

  testWidgets('adjust panel previews, cancels and applies', (tester) async {
    final previews = <MPaintFilter>[];
    var applied = 0, cancelled = 0;
    await pump(
      tester,
      AdjustSheet(
        layerName: 'Sketch',
        color: const Color(0xFF3366CC),
        onPreview: previews.add,
        onApply: () => applied++,
        onCancel: () => cancelled++,
      ),
    );
    expect(find.text('Hue and saturation'), findsOneWidget);
    expect(find.textContaining('Sketch'), findsOneWidget);
    for (final a in Adjustment.values) {
      expect(find.text(a.title), findsOneWidget, reason: a.name);
    }

    // Sliders preview when let go; Cancel takes it back.
    await tester.tap(find.text('Hue and saturation'));
    await tester.pumpAndSettle();
    expect(find.text('Saturation'), findsOneWidget);
    expect(previews, isEmpty);
    await tester.drag(find.byType(Slider).at(1), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(previews.single.kind, 0);
    expect(previews.single.params[1], lessThan(0));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(cancelled, 1);
    expect(find.text('Levels'), findsOneWidget, reason: 'back at the list');

    // Blur shows straight away and Apply keeps it.
    await tester.tap(find.text('Blur'));
    await tester.pumpAndSettle();
    expect(previews.last.kind, 7);
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(applied, 1);

    // The gradient map uses the colour in use.
    await tester.tap(find.text('Gradient map'));
    await tester.pumpAndSettle();
    expect(previews.last.kind, 5);
    expect(previews.last.params[4], closeTo(0x33 / 255, 0.01));
    await tester.tap(find.text('Your colour to white'));
    await tester.pumpAndSettle();
    expect(previews.last.params[0], closeTo(0x33 / 255, 0.01));
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(cancelled, 2);
  });

  testWidgets('fill bar and wand buttons report the mode', (tester) async {
    FillMode? mode;
    bool? wand;
    await pump(
      tester,
      Column(
        children: [
          FillBar(mode: FillMode.bucket, onMode: (m) => mode = m),
          SelectionBar(
            mode: SelectMode.replace,
            hasSelection: false,
            onMode: (_) {},
            onInvert: () {},
            onClear: () {},
            onDeselect: () {},
            onDone: () {},
            onWand: (v) => wand = v,
            onFeather: () {},
            compact: true,
          ),
        ],
      ),
    );
    await tester.tap(find.byTooltip('Round gradient: drag from the middle'));
    expect(mode, FillMode.radial);
    await tester.tap(find.byTooltip('Magic wand: tap a colour'));
    expect(wand, isTrue);
    expect(tester.takeException(), isNull);
  });
}
