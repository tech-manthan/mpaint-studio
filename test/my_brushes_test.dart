import 'package:mpaint_studio/src/tip_shapes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/my_brushes.dart';
import 'package:mpaint_studio/src/settings.dart';
import 'package:mpaint_studio/src/sheets.dart';
import 'package:mpaint_studio/src/theme.dart';

void main() {
  test('brush files round trip and refuse other files', () {
    final mine = [
      MyBrush('Soft wash', BrushPreset.wash, BrushSettings.preset(BrushPreset.wash).copyWith(radius: 2000)),
      MyBrush('Quick ink', BrushPreset.ink, BrushSettings.preset(BrushPreset.ink).copyWith(speedSize: 0.6)),
    ];
    final back = MyBrushFile.decode(MyBrushFile.encode(mine))!;
    expect(back.map((b) => b.name), ['Soft wash', 'Quick ink']);
    expect(back.first.preset, BrushPreset.wash);
    expect(back.first.settings.radius, 2000);
    expect(back.last.settings.speedSize, 0.6);
    expect(MyBrushFile.decode('{"hello": 1}'), isNull);
    expect(MyBrushFile.decode('not json'), isNull);
    final s = AppSettings.memory()..myBrushes = mine;
    expect((s.toJson()['myBrushes'] as List).length, 2);
  });

  testWidgets('the brush list finds brushes by name and shows My brushes first', (tester) async {
    MyBrush? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: BrushesSheet(
              preset: BrushPreset.pencil,
              compact: true,
              onPick: (_) {},
              onSettings: (_) {},
              mine: [MyBrush('Night sky', BrushPreset.sparkle, BrushSettings.preset(BrushPreset.sparkle))],
              onPickMine: (b) => picked = b,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Night sky'), findsOneWidget);
    expect(find.text('Charcoal'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'charc');
    await tester.pump();
    expect(find.text('Charcoal'), findsOneWidget);
    expect(find.text('Pencil'), findsNothing);
    expect(find.text('Night sky'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzzz');
    await tester.pump();
    expect(find.text('No brush by that name'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'night');
    await tester.pump();
    await tester.tap(find.text('Night sky'));
    expect(picked?.name, 'Night sky');
  });

  test('a brush keeps its picture tip, and every tip shape has paint', () {
    for (final shape in TipShape.values) {
      final t = shape.make();
      expect(t.alpha.where((a) => a > 128).length, greaterThan(40), reason: shape.name);
      expect(shape.make(), t, reason: 'the same every time');
    }
    final tip = TipShape.leaf.make();
    final b = MyBrush('Leafy', BrushPreset.ink, BrushSettings.preset(BrushPreset.ink), tip: tip);
    final back = MyBrushFile.decode(MyBrushFile.encode([b]))!.single;
    expect(back.tip, tip);
    expect(
      MyBrushFile.decode(
        MyBrushFile.encode([MyBrush('Plain', BrushPreset.ink, BrushSettings.preset(BrushPreset.ink))]),
      )!.single.tip,
      isNull,
    );
  });

  testWidgets('the tip picker offers round, shapes and a picture', (tester) async {
    MPaintBrushTip? picked = TipShape.star.make();
    var asked = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, set) =>
                TipPicker(tip: picked, onTip: (t) => set(() => picked = t), onFromPicture: () => asked = true),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Round'));
    await tester.pump();
    expect(picked, isNull);
    await tester.tap(find.byTooltip('Splatter'));
    await tester.pump();
    expect(picked, TipShape.splatter.make());
    await tester.tap(find.byTooltip('Make a tip from a picture'));
    expect(asked, isTrue);
  });
}
