// The drawing screen with the real engine. Runs when MPAINT_FFI_LIB points
// at a desktop build of the engine (see docs/TESTING.md); skipped otherwise.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/settings.dart';
import 'package:mpaint_studio/src/studio_page.dart';
import 'package:mpaint_studio/src/theme.dart';

final _skip = Platform.environment['MPAINT_FFI_LIB'] == null ? 'needs MPAINT_FFI_LIB' : null;

void main() {
  setUp(() {
    // No platform side in tests: pretend views are made.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.mpaint/mpaint'),
      (call) async => call.method == 'disposeView' ? null : 1,
    );
  });

  for (final (name, size) in [
    ('phone', Size(360, 780)),
    ('tall phone', Size(411, 914)),
    ('phone landscape', Size(844, 390)),
    ('tablet', Size(1194, 834)),
  ]) {
    for (final b in Brightness.values) {
      for (final leftHanded in [false, true]) {
        testWidgets(
          '$name, ${b.name}, ${leftHanded ? 'left' : 'right'}-handed: bars and panels fit',
          skip: _skip != null,
          (tester) async {
            tester.view.physicalSize = size * 2;
            tester.view.devicePixelRatio = 2;
            addTearDown(tester.view.reset);
            final s = AppSettings.memory()..leftHanded = leftHanded;
            await tester.pumpWidget(
              MaterialApp(
                theme: studioTheme(b),
                home: StudioPage(settings: s),
              ),
            );
            // The engine opens, the drawing starts.
            for (var i = 0; i < 20 && find.byTooltip('Layers').evaluate().isEmpty; i++) {
              await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
              await tester.pump();
            }
            expect(find.byTooltip('Layers'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'no overflow');
            final screen = Offset.zero & size;
            for (final t in [
              'Undo',
              'Redo',
              'Smudge',
              'Eraser',
              'Fill',
              'Select with a lasso',
              'Move, turn or resize',
              'More',
            ]) {
              final r = tester.getRect(find.byTooltip(t).first);
              expect(screen.contains(r.center), isTrue, reason: '$t at $r');
            }
            // Every panel opens without overflowing, then closes.
            for (final open in ['Layers', 'Colour']) {
              await tester.tap(find.byTooltip(open));
              await tester.pump();
              expect(tester.takeException(), isNull, reason: '$open panel');
              if (open == 'Layers') {
                // The paper colour can be changed from the paper row.
                tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
                await tester.tap(find.byTooltip('Paper colour'));
                for (var i = 0; i < 6; i++) {
                  await tester.pump(const Duration(milliseconds: 200));
                }
                await tester.tap(find.text('Grey paper'));
                for (var i = 0; i < 6; i++) {
                  await tester.pump(const Duration(milliseconds: 200));
                }
                expect(tester.takeException(), isNull, reason: 'paper menu');
              }
              await tester.tap(find.byTooltip('Close').first);
              await tester.pump();
            }
            // The brush list, then a brush's settings.
            await tester.tap(find.byTooltip('Pencil. Tap again for brushes'));
            await tester.pump();
            expect(find.text('Brushes'), findsOneWidget);
            await tester.tap(find.byTooltip('Ink pen settings'));
            await tester.pump();
            expect(tester.takeException(), isNull, reason: 'brush settings');
            await tester.tap(find.byTooltip('Close').first);
            await tester.pump();
            // Lasso and move modes swap the dock for their bars.
            await tester.tap(find.byTooltip('Select with a lasso'));
            await tester.pump();
            expect(find.text('Done'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'lasso bar');
            await tester.tap(find.text('Done'));
            await tester.pump();
            await tester.tap(find.byTooltip('Move, turn or resize'));
            await tester.pump();
            expect(find.text('Apply'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'move bar');
            await tester.tap(find.byTooltip('Flip across'));
            await tester.pump();
            await tester.tap(find.text('Apply'));
            await tester.pump();
            // More menu and the share panel.
            await tester.tap(find.byTooltip('More'));
            await tester.pump();
            expect(tester.takeException(), isNull, reason: 'more menu');
            await tester.tap(find.text('Share or export'));
            await tester.pump();
            expect(find.text('Share drawing'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'share panel');
            await tester.tap(find.byTooltip('Close').first);
            await tester.pump();
            // Dispose the page (and the engine) before the test ends.
            await tester.pumpWidget(const SizedBox());
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
          },
        );
      }
    }
  }
}
