import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/settings.dart';
import 'package:mpaint_studio/src/settings_page.dart';
import 'package:mpaint_studio/src/studio_page.dart';
import 'package:mpaint_studio/src/theme.dart';

final _skip = Platform.environment['MPAINT_FFI_LIB'] == null;

Future<void> _checkGuidelines(WidgetTester tester, String where) async {
  final handle = tester.ensureSemantics();
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: '$where: every button has a name');
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline), reason: '$where: 48 px tap targets');
  await expectLater(tester, meetsGuideline(textContrastGuideline), reason: '$where: text contrast');
  handle.dispose();
}

void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.mpaint/mpaint'),
      (call) async => call.method == 'disposeView' ? null : 1,
    );
  });

  for (final b in Brightness.values) {
    testWidgets('settings meet accessibility guidelines (${b.name})', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: studioTheme(b),
          home: SettingsPage(settings: AppSettings.memory()),
        ),
      );
      await _checkGuidelines(tester, 'settings');
    });

    for (final (name, size) in [
      ('phone', Size(411, 914)),
      ('landscape', Size(844, 390)),
      ('tablet', Size(1194, 834)),
    ]) {
      testWidgets('the drawing screen meets accessibility guidelines ($name, ${b.name})', skip: _skip, (tester) async {
        tester.view.physicalSize = size * 2;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: studioTheme(b),
            home: StudioPage(settings: AppSettings.memory()),
          ),
        );
        for (var i = 0; i < 20 && find.byTooltip('Layers').evaluate().isEmpty; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump();
        }
        await _checkGuidelines(tester, '$name drawing');
        for (final panel in ['Layers', 'Colour', 'More']) {
          await tester.tap(find.byTooltip(panel));
          await tester.pump();
          await _checkGuidelines(tester, '$name $panel');
          await tester.tap(find.byTooltip(panel == 'More' ? 'More' : 'Close').first);
          await tester.pump();
        }
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      });
    }
  }

  testWidgets('large text fits on the drawing screen and in settings', skip: _skip, (tester) async {
    tester.view.physicalSize = const Size(411, 914) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    Widget big(Widget home) => MaterialApp(
      theme: studioTheme(Brightness.light),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.5)),
        child: child!,
      ),
      home: home,
    );
    await tester.pumpWidget(big(SettingsPage(settings: AppSettings.memory())));
    expect(tester.takeException(), isNull, reason: 'settings');
    await tester.pumpWidget(big(StudioPage(settings: AppSettings.memory())));
    for (var i = 0; i < 20 && find.byTooltip('Layers').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(tester.takeException(), isNull, reason: 'drawing screen');
    for (final panel in ['Layers', 'Colour']) {
      await tester.tap(find.byTooltip(panel));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: panel);
      await tester.tap(find.byTooltip('Close').first);
      await tester.pump();
    }
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
  });
}
