import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/toolbars.dart';

/// A 1080 x 2400 phone at 2.625 pixels per point: 411 points wide.
const phone = Size(1080, 2400);
const dpr = 2.625;

const _tools = [
  'pencil: tap again for settings',
  'ink',
  'airbrush',
  'charcoal',
  'Eraser',
  'Smudge',
  'Select with a lasso',
  'Move, turn or resize the layer or selection',
  'Fill',
  'Undo',
  'Redo',
  'Layers',
];

Future<void> _phone(WidgetTester tester, {bool portrait = true}) async {
  tester.view.physicalSize = portrait ? phone : Size(phone.height, phone.width);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
}

/// Fully on screen, so it can be seen and tapped.
void _onScreen(WidgetTester tester, Finder f, String what) {
  final r = tester.getRect(f);
  final screen = Offset.zero & (tester.view.physicalSize / dpr);
  expect(
    screen.contains(r.topLeft) && screen.contains(r.bottomRight - const Offset(0.01, 0.01)),
    isTrue,
    reason: '$what at $r is not inside $screen',
  );
}

Widget _bar({required bool twoRows}) => StudioToolBar(
  twoRows: twoRows,
  preset: BrushPreset.pencil,
  eraser: false,
  smudge: false,
  fill: false,
  onFill: () {},
  transforming: false,
  onTransform: () {},
  selecting: false,
  onSelect: () {},
  onPreset: (_) {},
  onEraser: () {},
  onSmudge: () {},
  canUndo: true,
  canRedo: true,
  onUndo: () {},
  onRedo: () {},
  onLayers: () {},
  onMenu: (_) {},
  penOnly: false,
  showStats: true,
);

Future<void> _checkTopBar(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Stack(children: [Positioned(left: 12, right: 12, top: 8, child: _bar(twoRows: true))]),
      ),
    ),
  );
  expect(tester.takeException(), isNull, reason: 'no overflow');
  expect(find.byType(SingleChildScrollView), findsNothing);
  for (final t in _tools) {
    _onScreen(tester, find.byTooltip(t), t);
  }
  // Both rows end above where the canvas starts (112 points down).
  expect(tester.getRect(find.byType(StudioToolBar)).bottom, lessThan(112));
}

void main() {
  testWidgets('every tool shows on a portrait phone, with no scrolling', (tester) async {
    await _phone(tester);
    await _checkTopBar(tester);
    // A narrower phone, 360 points wide.
    tester.view.physicalSize = const Size(360 * dpr, 780 * dpr);
    await _checkTopBar(tester);
  });

  testWidgets('the selection bar fits a portrait phone', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 96,
                child: Center(
                  child: SelectionBar(
                    selecting: true,
                    mode: SelectMode.add,
                    hasSelection: true,
                    onMode: (_) {},
                    onAll: () {},
                    onInvert: () {},
                    onClear: () {},
                    onDeselect: () {},
                    onDone: () {},
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    for (final t in [
      'New selection',
      'Add to the selection',
      'Take away from the selection',
      'Select all',
      'Invert',
      'Clear what is selected',
      'Deselect',
      'Done selecting',
    ]) {
      _onScreen(tester, find.byTooltip(t), t);
    }
  });

  testWidgets('the palette keeps one row in portrait and one column in landscape', (tester) async {
    for (final portrait in [true, false]) {
      await _phone(tester, portrait: portrait);
      final palette = [for (var i = 0; i < 9; i++) Color(0xFF000000 + i * 0x111111)];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned(
                  left: portrait ? 12 : null,
                  right: 12,
                  top: portrait ? null : 76,
                  bottom: 12,
                  child: ColorPalette(
                    vertical: !portrait,
                    colors: palette,
                    selected: palette.first,
                    onPick: (_) {},
                    onMore: () {},
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final more = tester.getRect(find.byTooltip('More colours'));
      _onScreen(tester, find.byTooltip('More colours'), 'the + button');
      final first = tester.getRect(find.byType(GestureDetector).first);
      if (portrait) {
        expect(more.center.dy, moreOrLessEquals(first.center.dy), reason: '+ on the same row');
        expect(more.top, greaterThan(tester.view.physicalSize.height / dpr - 70));
      } else {
        expect(more.center.dx, moreOrLessEquals(first.center.dx), reason: '+ in the same column');
      }
    }
  });
}
