// Pictures of the drawing screen for checking the design by eye:
//   SCREENSHOTS=1 MPAINT_FFI_LIB=... flutter test test/screens_test.dart --update-goldens
// They land in test/screens/ (not committed). Skipped otherwise.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/drawing_store.dart';
import 'package:mpaint_studio/src/gallery_page.dart';
import 'package:mpaint_studio/src/onboarding_page.dart';
import 'package:mpaint_studio/src/settings.dart';
import 'package:mpaint_studio/src/settings_page.dart';
import 'package:mpaint_studio/src/studio_page.dart';
import 'package:mpaint_studio/src/theme.dart';

final _skip = Platform.environment['SCREENSHOTS'] == null || Platform.environment['MPAINT_FFI_LIB'] == null;

Future<void> _fonts() async {
  for (final (family, file) in [('Inter', 'Inter.ttf'), ('Space Grotesk', 'SpaceGrotesk.ttf')]) {
    final data = File('assets/fonts/$file').readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(data)))).load();
  }
}

void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.mpaint/mpaint'),
      (call) async => call.method == 'disposeView' ? null : 1,
    );
  });

  for (final (name, size) in [('phone', Size(390, 844)), ('landscape', Size(844, 390)), ('tablet', Size(1194, 834))]) {
    for (final b in Brightness.values) {
      for (final panel in ['none', 'Colour', 'Layers', 'brushes', 'lasso', 'move', 'More']) {
        testWidgets('$name ${b.name} $panel', skip: _skip, (tester) async {
          await tester.runAsync(_fonts);
          tester.view.physicalSize = size * 2;
          tester.view.devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          final s = AppSettings.memory()..showTiming = panel == 'none';
          await tester.pumpWidget(
            MaterialApp(
              theme: studioTheme(b),
              home: StudioPage(settings: s),
            ),
          );
          for (var i = 0; i < 20 && find.byTooltip('Layers').evaluate().isEmpty; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
            await tester.pump();
          }
          // Tests have no app folder; drop the note that says so.
          tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
          await tester.pump(const Duration(seconds: 1));
          switch (panel) {
            case 'Colour' || 'Layers' || 'More':
              await tester.tap(find.byTooltip(panel));
            case 'brushes':
              await tester.tap(find.byTooltip('Pencil. Tap again for brushes'));
            case 'lasso':
              await tester.tap(find.byTooltip('Select with a lasso'));
            case 'move':
              await tester.tap(find.byTooltip('Move, turn or resize'));
          }
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          await expectLater(find.byType(StudioPage), matchesGoldenFile('screens/$name-${b.name}-$panel.png'));
          await tester.pumpWidget(const SizedBox());
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        });
      }
    }
  }

  for (final b in Brightness.values) {
    for (final what in ['none', 'lasso', 'brush settings']) {
      testWidgets('laptop ${b.name} $what', skip: _skip, (tester) async {
        await tester.runAsync(_fonts);
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        tester.view.physicalSize = const Size(1440, 900) * 2;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final s = AppSettings.memory()..showTiming = what == 'none';
        await tester.pumpWidget(
          MaterialApp(
            theme: studioTheme(b),
            home: StudioPage(settings: s),
          ),
        );
        for (var i = 0; i < 20 && find.byTooltip('Add a layer').evaluate().isEmpty; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump();
        }
        tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
        await tester.pump(const Duration(seconds: 1));
        if (what == 'lasso') await tester.tap(find.byTooltip('Select with a lasso (L)'));
        if (what == 'brush settings') await tester.tap(find.byTooltip('Pencil settings'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await expectLater(find.byType(StudioPage), matchesGoldenFile('screens/laptop-${b.name}-$what.png'));
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }

  for (final b in Brightness.values) {
    testWidgets('other screens ${b.name}', skip: _skip, (tester) async {
      await tester.runAsync(_fonts);
      tester.view.physicalSize = const Size(390, 844) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final s = AppSettings.memory();
      final dir = await tester.runAsync(() async {
        final d = await Directory.systemTemp.createTemp('mpaint-gallery');
        await Directory('${d.path}/Drawings').create();
        for (final n in ['Plant study', 'Hills', 'Chai']) {
          await File('${d.path}/Drawings/$n.mpaint').writeAsString('x');
        }
        return d;
      });
      final store = DrawingStore(dir!);
      Future<void> shot(Widget w, String name) async {
        await tester.pumpWidget(MaterialApp(theme: studioTheme(b), home: w));
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
          await tester.pump();
        }
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('screens/$name-${b.name}.png'));
      }

      await shot(GalleryPage(store: store, current: null, onSettings: () {}), 'gallery');
      await tester.tap(find.text('New drawing'));
      await tester.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('screens/new-${b.name}.png'));
      await shot(SettingsPage(settings: s), 'settings');
      await shot(OnboardingPage(settings: s, onDone: () {}), 'welcome');
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('screens/welcome2-${b.name}.png'));
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('screens/welcome3-${b.name}.png'));
    });
  }
}
