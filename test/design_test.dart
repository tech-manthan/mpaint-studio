import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/gallery_page.dart';
import 'package:mpaint_studio/src/settings.dart';
import 'package:mpaint_studio/src/settings_page.dart';
import 'package:mpaint_studio/src/sheets.dart';
import 'package:mpaint_studio/src/theme.dart';
import 'package:mpaint_studio/src/toolbars.dart';

const dpr = 2.625;

Future<void> _screen(WidgetTester tester, Size points) async {
  tester.view.physicalSize = points * dpr;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
}

Widget _app(Widget child, {Brightness b = Brightness.light}) => MaterialApp(
  theme: studioTheme(b),
  home: Scaffold(body: child),
);

/// Fully on screen, so it can be seen and tapped.
void _onScreen(WidgetTester tester, String tooltip) {
  final r = tester.getRect(find.byTooltip(tooltip));
  final screen = Offset.zero & (tester.view.physicalSize / dpr);
  expect(
    screen.contains(r.topLeft) && screen.contains(r.bottomRight - const Offset(0.01, 0.01)),
    isTrue,
    reason: '$tooltip at $r is not inside $screen',
  );
}

Widget _bottom(Widget bar) => Stack(
  children: [Positioned(left: 0, right: 0, bottom: 22, child: Center(child: bar))],
);

void main() {
  for (final width in [360.0, 411.0]) {
    for (final b in Brightness.values) {
      testWidgets('dock, lasso bar and move bar fit a $width point phone (${b.name})', (tester) async {
        await _screen(tester, Size(width, 780));
        await tester.pumpWidget(
          _app(
            _bottom(ToolDock(tool: Tool.brush, preset: BrushPreset.pencil, onTool: (_) {})),
            b: b,
          ),
        );
        expect(tester.takeException(), isNull);
        for (final t in [
          'Pencil. Tap again for brushes',
          'Smudge',
          'Eraser',
          'Fill',
          'Select with a lasso',
          'Move, turn or resize',
        ]) {
          _onScreen(tester, t);
        }
        await tester.pumpWidget(
          _app(
            _bottom(
              SelectionBar(
                mode: SelectMode.add,
                hasSelection: true,
                compact: width < 380,
                onMode: (_) {},
                onInvert: () {},
                onClear: () {},
                onDeselect: () {},
                onDone: () {},
              ),
            ),
            b: b,
          ),
        );
        expect(tester.takeException(), isNull);
        for (final t in [
          'New selection',
          'Add to the selection',
          'Take away from the selection',
          'Invert the selection',
          'Clear what is selected',
          'Deselect',
        ]) {
          _onScreen(tester, t);
        }
        expect(find.text('Done'), findsOneWidget);
        await tester.pumpWidget(
          _app(
            _bottom(
              MoveBar(
                compact: width < 380,
                transform: ViewTransform.from(scale: 0.85, rotation: 0.21),
                onFlip: () {},
                onReset: () {},
                onCancel: () {},
                onApply: () {},
              ),
            ),
            b: b,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(width < 380 ? find.text('85%') : find.text('12° · 85%'), findsOneWidget);
        for (final t in ['Flip across', 'Reset', 'Cancel the move']) {
          _onScreen(tester, t);
        }
      });
    }
  }

  testWidgets('brush settings shows the main ones, then four tabs under More', (tester) async {
    await _screen(tester, const Size(390, 844));
    var brush = BrushSettings.preset(BrushPreset.charcoal).copyWith(radius: 30);
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          child: StatefulBuilder(
            builder: (context, setState) => BrushSettingsSheet(
              preset: BrushPreset.charcoal,
              brush: brush,
              maxSize: 120,
              onChanged: (b) => setState(() => brush = b),
              onBack: () {},
              onClose: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('Charcoal'), findsOneWidget);
    expect(find.text('30 px'), findsOneWidget);
    // The main settings first; the rest under More settings.
    expect(find.text('Tip'), findsNothing);
    expect(find.text('Pressure changes size'), findsOneWidget);
    await tester.tap(find.text('More settings'));
    await tester.pump();
    await tester.tap(find.text('Tip'));
    await tester.pump();
    expect(find.text('Grain size'), findsOneWidget, reason: 'charcoal has grain');
    await tester.tap(find.text('Pen'));
    await tester.pump();
    await tester.tap(find.text('Pressure changes size'));
    await tester.pump();
    expect(brush.sizeMin, 1);
    await tester.tap(find.text('Pressure changes size'));
    await tester.pump();
    expect(brush.sizeMin, BrushSettings.preset(BrushPreset.charcoal).sizeMin);
    await tester.tap(find.text('Stroke'));
    await tester.pump();
    await tester.drag(find.byType(Slider).at(1), const Offset(-400, 0));
    await tester.pump();
    expect(brush.opacity, lessThan(0.1));
    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(brush.opacity, 1);
    expect(brush.radius, 30);
  });

  testWidgets('new drawing offers sizes and papers', (tester) async {
    await _screen(tester, const Size(390, 844));
    NewDrawingSpec? got;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async {
                got = await showModalBottomSheet<NewDrawingSpec>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const NewDrawingSheet(),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('A4 page'));
    await tester.tap(find.text('Ink'));
    await tester.pump();
    await tester.tap(find.text('Start drawing'));
    await tester.pumpAndSettle();
    expect(got?.width, 2480);
    expect(got?.height, 3508);
    expect(got?.paper, const Color(0xFF1D1D21));
  });

  testWidgets('settings change the hand, the guess ahead, the look and timing', (tester) async {
    await _screen(tester, const Size(390, 844));
    final s = AppSettings.memory();
    await tester.pumpWidget(_app(SettingsPage(settings: s)));
    await tester.tap(find.text('Left'));
    await tester.pump();
    expect(s.leftHanded, isTrue);
    expect(s.drawAhead, isTrue, reason: 'the line keeps up with the pen by default');
    await tester.tap(find.text('Keep the line up with the pen'));
    await tester.pump();
    expect(s.drawAhead, isFalse);
    expect(s.quickShape, isTrue, reason: 'shapes are on by default');
    await tester.tap(find.text('Hold at the end to make shapes'));
    await tester.pump();
    expect(s.quickShape, isFalse);
    await tester.scrollUntilVisible(find.text('Dark'), 200);
    await tester.ensureVisible(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pump();
    expect(s.theme, ThemeMode.dark);
    await tester.scrollUntilVisible(find.text('Show timing'), 200);
    await tester.tap(find.text('Show timing'));
    await tester.pump();
    expect(s.showTiming, isTrue);
    expect(AppSettings.memory().showTiming, isFalse, reason: 'timing is off by default');
  });

  testWidgets('the More menu switches the look', (tester) async {
    await _screen(tester, const Size(390, 844));
    var dark = false;
    await tester.pumpWidget(
      _app(
        Center(
          child: StatefulBuilder(
            builder: (context, setState) => MoreMenu(
              penOnly: false,
              dark: dark,
              timing: false,
              onShare: () {},
              onNew: () {},
              onDrawings: () {},
              onFit: () {},
              onSettings: () {},
              onPenOnly: (_) {},
              onDark: (v) => setState(() => dark = v),
              onTiming: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Dark look'));
    await tester.pump();
    expect(dark, isTrue);
  });
}
