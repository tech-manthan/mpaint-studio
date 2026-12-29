import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/pressure_tuner.dart';
import 'package:mpaint_studio/src/settings.dart';
import 'package:mpaint_studio/src/theme.dart';

void main() {
  testWidgets('pressure tuner: presets, the test pad and dragging the curve', (tester) async {
    tester.view.physicalSize = const Size(420, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final s = AppSettings.memory();
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: PressureTunerPage(settings: s),
      ),
    );
    await tester.tap(find.text('Soft'));
    await tester.pump();
    expect(s.penResponse, PenResponse.soft);
    // A light pen press reads stronger on the brush with Soft.
    await tester.ensureVisible(find.byKey(const Key('pressure pad')));
    await tester.pumpAndSettle();
    final pad = tester.getCenter(find.byKey(const Key('pressure pad')));
    final g = await tester.createGesture(pointer: 7, kind: PointerDeviceKind.stylus);
    await g.downWithCustomEvent(
      pad,
      PointerDownEvent(
        pointer: 7,
        position: pad,
        kind: PointerDeviceKind.stylus,
        pressure: 0.3,
        pressureMin: 0,
        pressureMax: 1,
      ),
    );
    await tester.pump();
    final label = tester.widget<Text>(find.textContaining('Pen 30% → brush')).data!;
    final shown = int.parse(RegExp(r'brush (\d+)%').firstMatch(label)!.group(1)!);
    expect(shown, greaterThan(50));
    await g.up();
    // Dragging a handle makes a curve of one's own.
    final curve = find.byType(CurveEditor);
    await tester.ensureVisible(curve);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    final box = tester.getRect(curve);
    final handle = Offset(box.left + box.width * 0.1, box.bottom - box.height * 0.55);
    await tester.dragFrom(handle, const Offset(80, 60));
    await tester.pump();
    expect(s.penResponse, isNot(PenResponse.soft));
    expect(tester.takeException(), isNull);
  });
}
