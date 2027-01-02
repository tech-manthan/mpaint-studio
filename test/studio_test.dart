// The drawing screen with the real engine. Runs when MPAINT_FFI_LIB points
// at a desktop build of the engine (see docs/TESTING.md); skipped otherwise.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpaint_studio/src/model_3d.dart';
import 'package:mpaint_studio/src/pad_link.dart';
import 'package:mpaint_studio/src/text_sheet.dart';
import 'package:mpaint_studio/src/warp_tool.dart';
import 'package:mpaint_studio/src/practice.dart';
import 'package:mpaint_studio/src/shortcuts.dart';
import 'package:mpaint_studio/src/together.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/timelapse_page.dart';
import 'package:mpaint_studio/src/search_sheet.dart';
import 'package:mpaint_studio/src/l10n.dart';
import 'package:mpaint_studio/src/settings.dart';
import 'package:mpaint_studio/src/studio_page.dart';
import 'package:mpaint_studio/src/theme.dart';
import 'package:mpaint_studio/src/ui.dart';
import 'package:mpaint_studio/src/toolbars.dart';
import 'package:mpaint_studio/src/storyboard.dart';
import 'package:mpaint_studio/src/paper_sheet.dart';
import 'package:mpaint_studio/src/shape_tool.dart';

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
            // Buttons to zoom and turn without pinching fit beside the bars.
            s.viewButtons = true;
            await tester.pump();
            expect(tester.takeException(), isNull, reason: 'view buttons fit');
            final pad = [
              'Move the drawing with one finger',
              'Zoom in',
              'Zoom out',
              'Turn left',
              'Turn right',
              'Fit to screen',
            ];
            final others = [
              for (final t in ['Undo', 'Redo', 'Smudge', 'Eraser', 'Layers', 'More', 'Colour'])
                tester.getRect(find.byTooltip(t).first),
            ];
            for (final t in pad) {
              final r = tester.getRect(find.byTooltip(t).first);
              expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight), isTrue, reason: '$t at $r');
              for (final o in others) {
                expect(r.overlaps(o.deflate(2)), isFalse, reason: '$t at $r covers a button at $o');
              }
            }
            await tester.tap(find.byTooltip('Move the drawing with one finger'));
            await tester.pump();
            expect(tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).panOnly, isTrue);
            // With the hand on, a one-finger drag moves the drawing and paints nothing.
            await tester.dragFrom(tester.getCenter(find.byType(MPaintCanvasView)), const Offset(40, 30));
            for (var i = 0; i < 4; i++) {
              await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
              await tester.pump(const Duration(milliseconds: 100));
            }
            final undo = find.byWidgetPredicate((w) => w is ToolButton && w.label == 'Undo');
            expect(tester.widget<ToolButton>(undo.first).onPressed, isNull, reason: 'nothing was painted');
            // (Tests can't save drawings, and say so at the bottom.)
            tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).removeCurrentSnackBar();
            await tester.pump(const Duration(milliseconds: 300));
            await tester.tap(find.byTooltip('Draw again'));
            await tester.pump();
            expect(tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).panOnly, isFalse);
            s.viewButtons = false;
            await tester.pump();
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
                // Alpha lock shows on the layer's row.
                final lock = find.text('Paint only on what is there');
                await tester.ensureVisible(lock);
                await tester.pump();
                await tester.tap(lock);
                for (var i = 0; i < 10 && find.textContaining('Locked').evaluate().isEmpty; i++) {
                  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
                  await tester.pump(const Duration(milliseconds: 300));
                }
                expect(find.textContaining('Locked'), findsOneWidget, reason: 'alpha lock');
                Future<void> settle(Finder until) async {
                  for (var i = 0; i < 12 && until.evaluate().isEmpty; i++) {
                    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
                    await tester.pump(const Duration(milliseconds: 300));
                  }
                }

                // A layer mask: added, edited, then back to the layer.
                await tester.ensureVisible(find.byTooltip('Add a mask'));
                await tester.pump();
                await tester.tap(find.byTooltip('Add a mask'));
                await settle(find.text('Layer mask'));
                expect(find.text('Layer mask'), findsOneWidget, reason: 'mask settings');
                expect(tester.takeException(), isNull, reason: 'mask settings');
                await tester.ensureVisible(find.text('Back to the layer'));
                await tester.pump();
                await tester.tap(find.text('Back to the layer'));
                await settle(find.byTooltip('Edit the mask'));
                expect(find.bySemanticsLabel('Edit the mask'), findsWidgets);
                // A group from the layer.
                await tester.ensureVisible(find.byTooltip('Put in a new group'));
                await tester.pump();
                await tester.tap(find.byTooltip('Put in a new group'));
                await settle(find.text('Group 1'));
                expect(find.text('Group 1'), findsOneWidget, reason: 'group row');
                expect(find.byTooltip('Take out of the group'), findsOneWidget);
                expect(tester.takeException(), isNull, reason: 'group row');
              }
              await tester.ensureVisible(find.byTooltip('Close').first);
              await tester.pump();
              await tester.tap(find.byTooltip('Close').first);
              await tester.pump();
            }
            // The brush list, then a brush's settings.
            await tester.tap(find.byTooltip('Pencil. Tap again for brushes'));
            await tester.pump();
            expect(find.text('Brushes'), findsOneWidget);
            expect(find.text('TEXTURE'), findsOneWidget);
            await tester.ensureVisible(find.byTooltip('Ink pen settings'));
            await tester.pump();
            await tester.tap(find.byTooltip('Ink pen settings'));
            await tester.pump();
            expect(tester.takeException(), isNull, reason: 'brush settings');
            await tester.ensureVisible(find.text('More settings'));
            await tester.pump();
            await tester.tap(find.text('More settings'));
            await tester.pump();
            await tester.ensureVisible(find.text('Random'));
            await tester.pump();
            await tester.tap(find.text('Random'));
            await tester.pump();
            expect(find.text('Scatter'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'random tab');
            await tester.ensureVisible(find.byTooltip('Close').first);
            await tester.pump();
            await tester.tap(find.byTooltip('Close').first);
            await tester.pump();
            // Lasso and move modes swap the dock for their bars.
            await tester.tap(find.byTooltip('Select with a lasso'));
            await tester.pump();
            expect(find.text('Done'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'lasso bar');
            // The magic wand changes what a tap does.
            await tester.tap(find.byTooltip('Magic wand: tap a colour'));
            await tester.pump();
            expect(find.byTooltip('Soften the edge'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'wand bar');
            await tester.tap(find.text('Done'));
            await tester.pump();
            // The fill tool offers gradients.
            final fillTool = find.byTooltip('Fill');
            if (fillTool.evaluate().isNotEmpty) {
              await tester.ensureVisible(fillTool.first);
              await tester.pump();
              await tester.tap(fillTool.first);
              await tester.pump();
              await tester.tap(find.byTooltip('Straight gradient: drag across'));
              await tester.pump();
              expect(find.textContaining('gradient'), findsWidgets);
              expect(tester.takeException(), isNull, reason: 'fill bar');
              await tester.tap(find.byTooltip('Fill an area: tap it'));
              await tester.pump();
            }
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
            await tester.ensureVisible(find.text('Share or export'));
            await tester.pump();
            await tester.tap(find.text('Share or export'));
            await tester.pump();
            expect(find.text('Share drawing'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'share panel');
            await tester.tap(find.byTooltip('Close').first);
            await tester.pump();
            // Symmetry: pick four ways; the menu then says it is on.
            await tester.tap(find.byTooltip('More'));
            await tester.pump();
            await tester.ensureVisible(find.text('Symmetry'));
            await tester.pump();
            await tester.tap(find.text('Symmetry'));
            await tester.pump();
            await tester.tap(find.text('Four ways'));
            await tester.pump();
            expect(tester.takeException(), isNull, reason: 'symmetry panel');
            await tester.tap(find.byTooltip('Close').first);
            await tester.pump();
            await tester.tap(find.byTooltip('More'));
            await tester.pump();
            expect(find.text('Symmetry (on)'), findsOneWidget);
            // Drawing guides: two-point perspective with snapping.
            await tester.ensureVisible(find.text('Drawing guides'));
            await tester.pump();
            await tester.tap(find.text('Drawing guides'));
            await tester.pump();
            await tester.ensureVisible(find.text('Two-point perspective'));
            await tester.pump();
            await tester.tap(find.text('Two-point perspective'));
            await tester.pump();
            expect(find.text('Snap strokes to the guides'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'guides panel');
            await tester.ensureVisible(find.byTooltip('Close').first);
            await tester.pump();
            await tester.tap(find.byTooltip('Close').first);
            await tester.pump();
            await tester.tap(find.byTooltip('More'));
            await tester.pump();
            expect(find.text('Drawing guides (on)'), findsOneWidget);
            // Animation: frames are layers; add one, play, stop.
            await tester.ensureVisible(find.text('Animation'));
            await tester.pump();
            await tester.tap(find.text('Animation'));
            await tester.pump();
            expect(find.byTooltip('Add a frame'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'animation bar');
            final framesBefore = find.bySemanticsLabel(RegExp(r'^Frame \d+$')).evaluate().length;
            await tester.tap(find.byTooltip('Add a frame'));
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
            await tester.pump(const Duration(milliseconds: 300));
            expect(find.bySemanticsLabel(RegExp(r'^Frame \d+$')).evaluate().length, framesBefore + 1);
            await tester.tap(find.byTooltip('Play the animation'));
            await tester.pump(const Duration(milliseconds: 300));
            expect(find.byTooltip('Pause'), findsOneWidget);
            await tester.tap(find.byTooltip('Pause'));
            await tester.pump();
            await tester.tap(find.byTooltip('Stop animating'));
            await tester.pump();
            expect(find.byTooltip('Add a frame'), findsNothing);
            await tester.tap(find.byTooltip('More'));
            await tester.pump();
            // Liquify: the bar fits, a drag warps, Done keeps it.
            await tester.ensureVisible(find.text('Liquify'));
            await tester.pump();
            await tester.tap(find.text('Liquify'));
            await tester.pump();
            expect(find.byTooltip('Twirl right'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'liquify bar');
            final undoBefore = tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).canvas.stats.undoSteps;
            await tester.dragFrom(tester.getCenter(find.byType(MPaintCanvasView)), const Offset(60, 10));
            await tester.pump();
            await tester.tap(find.text('Done'));
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
            await tester.pump(const Duration(milliseconds: 300));
            expect(find.byTooltip('Twirl right'), findsNothing);
            expect(
              tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).canvas.stats.undoSteps,
              greaterThanOrEqualTo(undoBefore),
            );
            // The reference window opens and closes.
            await tester.tap(find.byTooltip('More'));
            await tester.pump();
            await tester.ensureVisible(find.text('Reference'));
            await tester.pump();
            await tester.tap(find.text('Reference'));
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
            await tester.pump();
            expect(find.byTooltip('Close the reference'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'reference window');
            await tester.tap(find.byTooltip('Close the reference'));
            await tester.pump();
            expect(find.byTooltip('Close the reference'), findsNothing);
            // A ruler from the guides panel.
            await tester.tap(find.byTooltip('More'));
            await tester.pump();
            await tester.ensureVisible(find.text('Drawing guides (on)'));
            await tester.pump();
            await tester.tap(find.text('Drawing guides (on)'));
            await tester.pump();
            await tester.ensureVisible(find.text('Ruler'));
            await tester.pump();
            await tester.tap(find.text('Ruler'));
            await tester.pump();
            expect(find.textContaining('place the ruler'), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'ruler');
            await tester.ensureVisible(find.byTooltip('Close').first);
            await tester.pump();
            await tester.tap(find.byTooltip('Close').first);
            await tester.pump();
            await tester.tap(find.byTooltip('More'));
            await tester.pump();
            // Text goes on a new layer, ready to move.
            await tester.ensureVisible(find.text('Add text or a balloon'));
            await tester.pump();
            await tester.tap(find.text('Add text or a balloon'));
            await tester.pump();
            expect(tester.takeException(), isNull, reason: 'text panel');
            await tester.enterText(find.byType(TextField), 'Hi');
            await tester.pump();
            await tester.ensureVisible(find.text('Add to the drawing'));
            await tester.pump();
            await tester.tap(find.text('Add to the drawing'));
            for (var i = 0; i < 10 && find.text('Apply').evaluate().isEmpty; i++) {
              await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
              await tester.pump();
            }
            expect(find.text('Apply'), findsOneWidget, reason: 'moving the text');
            await tester.tap(find.text('Apply'));
            await tester.pump();
            await tester.tap(find.byTooltip('More'));
            await tester.pump();
            // Adjustments open from the same menu.
            await tester.ensureVisible(find.text('Adjust colours and filters'));
            await tester.pump();
            await tester.tap(find.text('Adjust colours and filters'));
            await tester.pump();
            expect(find.text('Hue and saturation'), findsOneWidget);
            await tester.ensureVisible(find.text('Invert'));
            await tester.pump();
            await tester.tap(find.text('Invert'));
            await tester.pump();
            expect(tester.takeException(), isNull, reason: 'adjust panel');
            await tester.tap(find.text('Apply'));
            await tester.pump();
            await tester.ensureVisible(find.byTooltip('Close').first);
            await tester.pump();
            await tester.tap(find.byTooltip('Close').first);
            await tester.pump();
            await tester.tap(find.byTooltip('More'));
            await tester.pump();
            // The timelapse player opens from the same menu.
            await tester.ensureVisible(find.text('Watch timelapse'));
            await tester.pump();
            await tester.tap(find.text('Watch timelapse'));
            await tester.pumpAndSettle();
            expect(find.byType(TimelapsePage), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'timelapse page');
            await tester.pageBack();
            await tester.pumpAndSettle();
            // Dispose the page (and the engine) before the test ends.
            await tester.pumpWidget(const SizedBox());
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
          },
        );
      }
    }
  }

  for (final b in Brightness.values) {
    for (final leftHanded in [false, true]) {
      testWidgets(
        'laptop, ${b.name}, ${leftHanded ? 'left' : 'right'}-handed: menus, dock, keys and mouse',
        skip: _skip != null,
        (tester) async {
          debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
          tester.view.physicalSize = const Size(1440, 900) * 2;
          tester.view.devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          final s = AppSettings.memory()..leftHanded = leftHanded;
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
          // Menus, the always-open dock and the status bar are all there.
          for (final t in ['File', 'Edit', 'Layer', 'Select', 'View', 'Help', 'Brushes', 'Colour', 'Layers']) {
            expect(find.text(t), findsWidgets, reason: t);
          }
          expect(find.byTooltip('Eraser (E)'), findsOneWidget);
          expect(tester.takeException(), isNull, reason: 'no overflow');
          String zoom() => (find.textContaining('Zoom ').evaluate().single.widget as Text).data!;

          // Keys pick tools.
          await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
          await tester.pump();
          expect(find.text('Eraser · E'), findsOneWidget);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
          await tester.pump();
          expect(find.text('Pencil · B'), findsOneWidget);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
          await tester.pump();
          expect(find.text('Done'), findsOneWidget);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          expect(find.text('Done'), findsNothing);

          // The magic wand selects by a click; soften then works.
          await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
          await tester.pump();
          expect(find.text('Magic wand · W'), findsOneWidget);
          final soften = find.ancestor(of: find.byTooltip('Soften the edge'), matching: find.byType(ToolButton));
          expect(tester.widget<ToolButton>(soften).onPressed, isNull);
          final mouse = await tester.startGesture(
            tester.getCenter(find.byType(MPaintCanvasView)),
            kind: PointerDeviceKind.mouse,
          );
          await mouse.up();
          await tester.pump();
          expect(tester.widget<ToolButton>(soften).onPressed, isNotNull, reason: 'wand selected');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();

          // Ctrl and scroll zooms, a plain scroll and space-drag move.
          final before = zoom();
          final middle = tester.getCenter(find.byType(MPaintCanvasView));
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendEventToBinding(PointerScrollEvent(position: middle, scrollDelta: const Offset(0, -300)));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump();
          expect(zoom(), isNot(before), reason: 'zoomed');
          await tester.sendEventToBinding(PointerScrollEvent(position: middle, scrollDelta: const Offset(40, 0)));
          await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
          final drag = await tester.startGesture(middle, kind: PointerDeviceKind.mouse);
          await drag.moveBy(const Offset(60, 30));
          await drag.up();
          await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
          await tester.pump();
          expect(tester.takeException(), isNull);

          // Undo with the keyboard, the shortcuts list, and a menu.
          await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.slash);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pumpAndSettle();
          expect(find.text('Keyboard shortcuts'), findsOneWidget);
          await tester.tap(find.byTooltip('Close').last);
          await tester.pumpAndSettle();
          await tester.tap(find.text('File'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Share or export…'));
          await tester.pumpAndSettle();
          expect(find.text('Share drawing'), findsOneWidget);
          expect(tester.takeException(), isNull, reason: 'share dialog fits');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          expect(find.text('Share drawing'), findsNothing);
          // Tab hides every bar, and brings them back.
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(find.text('File'), findsNothing);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(find.text('File'), findsOneWidget);
          debugDefaultTargetPlatformOverride = null;
        },
      );
    }
  }

  testWidgets('search finds a filter and opens it; a tip shows the first time a tool is used', skip: _skip != null, (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    tester.view.physicalSize = const Size(1440, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final s = AppSettings.memory(tips: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: StudioPage(settings: s),
      ),
    );
    for (var i = 0; i < 20 && find.byTooltip('Add a layer').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
    await tester.pump(const Duration(seconds: 1));
    // The eraser's tip shows once.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump();
    expect(find.textContaining('The eraser uses the tip'), findsOneWidget);
    expect(s.tipSeen('eraser'), isTrue);
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
    await tester.pump(const Duration(seconds: 1));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump();
    expect(find.textContaining('The eraser uses the tip'), findsNothing);
    // Command K opens search; typing and Enter open the filter.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(find.text('Find a tool, brush or setting'), findsOneWidget);
    await tester.enterText(find.descendant(of: find.byType(ToolSearch), matching: find.byType(TextField)), 'halfto');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.go);
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Dot spacing'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    // The navigator opens from search; its lock stops the view moving.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    await tester.enterText(find.descendant(of: find.byType(ToolSearch), matching: find.byType(TextField)), 'navig');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.go);
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byTooltip('Lock the view'), findsOneWidget);
    await tester.tap(find.byTooltip('Lock the view'));
    await tester.pump();
    expect(tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).viewLocked, isTrue);
    await tester.tap(find.byTooltip('Close the navigator'));
    await tester.pump();
    expect(find.byTooltip('Unlock the view'), findsNothing);
    // Greyscale and colour-blind views change only the screen.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    await tester.enterText(find.descendant(of: find.byType(ToolSearch), matching: find.byType(TextField)), 'deuter');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.go);
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.ancestor(of: find.byType(MPaintCanvasView), matching: find.byType(ColorFiltered)), findsOneWidget);
    expect(find.textContaining('only the screen changes'), findsOneWidget);
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check the colours…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Normal colours'));
    await tester.pump();
    expect(find.byType(ColorFiltered), findsNothing);
    await tester.tap(find.byTooltip('Close').first);
    await tester.pump();
    // A layer comp brings back which layers show.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: find.byType(ToolSearch), matching: find.byType(TextField)),
      'layer comps',
    );
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save the layers as a new comp'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(find.text('Version 1'), findsOneWidget);
    final mc = tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).canvas;
    final first = mc.layers.first;
    Future<void> waitFor(bool Function() ok) async {
      for (var i = 0; i < 20 && !ok(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump();
      }
    }

    mc.setLayerProps(first.id, opacity: first.opacity, visible: false, blend: first.blend);
    await waitFor(() => !mc.layers.first.visible);
    expect(mc.layers.first.visible, isFalse);
    await tester.tap(find.text('Version 1'));
    await waitFor(() => mc.layers.first.visible);
    expect(mc.layers.first.visible, isTrue);
    expect(mc.appNotes, contains('Version 1'));
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).removeCurrentSnackBar();
    await tester.tap(find.byTooltip('Close').first);
    await tester.pump();
    // A comic page adds panels on top and an art layer under them.
    final layersBefore = mc.layers.length;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    await tester.enterText(find.descendant(of: find.byType(ToolSearch), matching: find.byType(TextField)), 'manga');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(find.text('Add the panels'), findsOneWidget);
    await tester.tap(find.byTooltip('Six'));
    await tester.pump();
    await tester.ensureVisible(find.text('Add the panels'));
    await tester.tap(find.text('Add the panels'));
    await waitFor(() => mc.layers.length == layersBefore + 2);
    expect(mc.layers.last.name, 'Panels');
    expect(mc.layers[mc.layers.length - 2].name, 'Art');
    // A kolam start: dots on a faint layer at the bottom, symmetry on.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    await tester.enterText(find.descendant(of: find.byType(ToolSearch), matching: find.byType(TextField)), 'kolam');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kolam dots'));
    await tester.pump();
    await tester.ensureVisible(find.text('Start the pattern'));
    await tester.tap(find.text('Start the pattern'));
    final count = mc.layers.length;
    await waitFor(() => mc.layers.length > count);
    expect(mc.layers.first.name, 'Kolam dots');
    expect(mc.symmetry.kind, MPaintSymmetryKind.quadrant);
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).removeCurrentSnackBar();
    await tester.pump();
    // The history slider steps back and forward.
    final layerId = mc.layers.last.id;
    await waitFor(() => false);
    final start = mc.stats.undoSteps;
    for (var k = 0; k < 3; k++) {
      mc.beginStroke(layer: layerId);
      mc.pushSamples(
        Float32List.fromList([
          for (var i = 0; i < 10; i++) ...[100.0 + i * 5, 100.0 + k * 20, 1, 0, 0, i * 4.0, 0],
        ]),
      );
      mc.endStroke();
    }
    await waitFor(() => mc.stats.undoSteps == start + 3);
    final before = mc.stats.undoSteps;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
    var bar = tester.widget<HistoryBar>(find.byType(HistoryBar));
    expect((bar.at, bar.total), (before, before));
    bar.onChanged(before - 2);
    await waitFor(() => mc.stats.undoSteps == before - 2);
    expect(mc.stats.redoSteps, 2);
    bar = tester.widget<HistoryBar>(find.byType(HistoryBar));
    bar.onChanged(before);
    await waitFor(() => mc.stats.redoSteps == 0);
    expect(mc.stats.undoSteps, before);
    await tester.tap(find.byTooltip('Done with history'));
    await tester.pump();
    expect(find.byType(HistoryBar), findsNothing);
    // Animation: in-between frames from a moved end frame.
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Animation'));
    await tester.pumpAndSettle();
    final framesBefore = mc.layers.where((l) => !l.mask).length;
    await tester.tap(find.byTooltip('Make in-between frames'));
    await waitFor(() => mc.layers.where((l) => !l.mask).length == framesBefore + 1);
    await tester.pump();
    expect(find.byType(TweenBar), findsOneWidget);
    tester
        .state<MPaintCanvasViewState>(find.byType(MPaintCanvasView))
        .setLayerTransform(ViewTransform.from(tx: 300, ty: 0));
    await tester.pump();
    await tester.tap(find.byTooltip('Fewer in-between frames'));
    await tester.pump();
    await tester.tap(find.byTooltip('Make the in-betweens'));
    await waitFor(() => mc.layers.where((l) => !l.mask).length == framesBefore + 4);
    expect(mc.layers.where((l) => !l.mask).length, framesBefore + 4, reason: 'end frame and 3 in-betweens');
    expect(find.byType(TweenBar), findsNothing);
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
      ..clearSnackBars()
      ..removeCurrentSnackBar();
    await tester.tap(find.byTooltip('Stop animating'));
    await tester.pump();
    // C picks the clone tool: the first tap sets where to copy from, and
    // strokes after it copy from there.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.pump();
    expect(find.text('Tap where to copy from'), findsOneWidget);
    var view = tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView));
    expect(view.onTapCanvas, isNotNull);
    expect(view.cloneFrom, isNull);
    view.onTapCanvas!(const Offset(100, 100));
    await tester.pump();
    expect(find.text('Paint to copy from the spot you picked'), findsOneWidget);
    view = tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView));
    expect(view.cloneFrom!(const Offset(300, 150)), const Offset(200, 50));
    // The distance stays for the next strokes, until a new spot is picked.
    expect(view.cloneFrom!(const Offset(10, 10)), const Offset(200, 50));
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).removeCurrentSnackBar();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Pick where to copy from'));
    await tester.pump();
    expect(tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).cloneFrom, isNull);
    await tester.tap(find.byTooltip('Done'));
    await tester.pump();
    expect(find.text('Tap where to copy from'), findsNothing);
    // Wrap-around turns on from the View menu.
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wrap-around tiles'));
    await tester.pumpAndSettle();
    expect(find.textContaining('comes back in at the other'), findsOneWidget);
    expect(tester.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a stroke layer keeps lines that can be picked, moved and deleted', skip: _skip != null, (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    tester.view.physicalSize = const Size(1440, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: StudioPage(settings: AppSettings.memory()),
      ),
    );
    for (var i = 0; i < 20 && find.byTooltip('Add a layer').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    void clearToasts() => tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
    clearToasts();
    // Edit lines on a plain layer adds a stroke layer to draw on.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await settle();
    expect(find.textContaining('Added a stroke layer'), findsOneWidget);
    clearToasts();
    await tester.pump(const Duration(seconds: 1));
    final view = tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView));
    final layer = view.layer!;
    expect(view.canvas.layers.firstWhere((l) => l.id == layer).strokes, isTrue);
    final mid = tester.getCenter(find.byType(MPaintCanvasView));
    await tester.dragFrom(mid - const Offset(80, 0), const Offset(160, 0));
    await settle();
    expect(view.canvas.strokeOutlines(layer).length, 1);
    // Pick it with a tap, move it, then delete it.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await settle();
    expect(find.byType(LinesBar), findsOneWidget);
    expect(find.text('Tap a line to pick it, or draw round several'), findsOneWidget);
    await tester.tapAt(mid);
    await settle();
    expect(find.text('Drag a picked line to move it'), findsOneWidget);
    final before = view.canvas.strokeOutlines(layer).single.bounds;
    await tester.dragFrom(mid, const Offset(0, 60));
    await settle();
    final after = view.canvas.strokeOutlines(layer).single.bounds;
    expect(after.center.dy, greaterThan(before.center.dy + 20));
    await tester.tap(find.byTooltip('Delete the picked lines'));
    await settle();
    expect(view.canvas.strokeOutlines(layer), isEmpty);
    // Undo brings it back.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await settle();
    expect(view.canvas.strokeOutlines(layer).length, 1);
    expect(tester.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('M mirrors the view; a palette comes from the drawing; fill can close gaps', skip: _skip != null, (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1440, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final s = AppSettings.memory();
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: StudioPage(settings: s),
      ),
    );
    for (var i = 0; i < 20 && find.byTooltip('Add a layer').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    final viewState = tester.state<MPaintCanvasViewState>(find.byType(MPaintCanvasView));
    final canvas = tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).canvas;
    final before = viewState.view;
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
    await tester.pump(const Duration(seconds: 1));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(viewState.flipped, isTrue);
    expect(viewState.view.determinant, lessThan(0));
    expect(find.textContaining('Mirrored view'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pump();
    expect(viewState.flipped, isFalse);
    expect(viewState.view.a, closeTo(before.a, 1e-6));
    expect(viewState.view.tx, closeTo(before.tx, 1e-3));
    // A stroke, then a palette from the drawing.
    final mid = tester.getCenter(find.byType(MPaintCanvasView));
    await tester.dragFrom(mid - const Offset(80, 0), const Offset(160, 0));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 300));
    }
    final page = tester.state(find.byType(StudioPage));
    (page as dynamic).debugPaletteFromDrawing();
    expect(s.myPalette, isNotEmpty);
    expect(s.myPalette.length, lessThanOrEqualTo(12));
    // Close gaps is a fill setting that reaches the engine.
    s.closeGaps = true;
    (page as dynamic).debugApplyFillGap();
    expect(canvas.fillGap, greaterThan(0));
  });

  testWidgets('a phone linked as a drawing pad draws on the open drawing', skip: _skip != null, (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1440, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: StudioPage(settings: AppSettings.memory()),
      ),
    );
    for (var i = 0; i < 20 && find.byTooltip('Add a layer').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    final page = tester.state(find.byType(StudioPage)) as dynamic;
    final canvas = tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).canvas;
    final host = (await tester.runAsync(() => page.debugStartPad() as Future<PadHost?>))!;
    await tester.pump();
    expect(find.byKey(const Key('pad link pill')), findsOneWidget);
    final pad = (await tester.runAsync(
      () => PadClient.connect(PadHostInfo('127.0.0.1', host.boundPort, 'here'), host.code, name: 'Phone'),
    ))!;
    // A line across the middle, sent from the pad in 0 to 1.
    pad.stroke(0, [
      for (var i = 0; i < 20; i++) ...[0.2 + i * 0.03, 0.5, 1, 0, 0, i * 8.0, 0],
    ]);
    pad.stroke(2, const []);
    var dark = 0;
    for (var i = 0; i < 40 && dark == 0; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      final px = canvas.snapshot();
      final y = canvas.height ~/ 2;
      for (var x = canvas.width ~/ 4; x < canvas.width * 3 ~/ 4; x++) {
        if (px[(y * canvas.width + x) * 4] < 128) dark++;
      }
    }
    expect(dark, greaterThan(20), reason: 'the pad drew a line');
    expect(find.text('Drawing from Phone'), findsOneWidget);
    await tester.runAsync(() async {
      await pad.close();
      await host.stop();
    });
    await tester.pump();
  });

  testWidgets('the 3D reference turns, moves its light and goes on the drawing', skip: _skip != null, (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1440, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: StudioPage(settings: AppSettings.memory()),
      ),
    );
    for (var i = 0; i < 20 && find.byTooltip('Add a layer').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    final page = tester.state(find.byType(StudioPage)) as dynamic;
    page.debugToggleModel();
    await tester.pump();
    expect(find.byType(Model3DWindow), findsOneWidget);
    final window = tester.state<Model3DWindowState>(find.byType(Model3DWindow));
    final before = window.view;
    await tester.drag(find.byKey(const Key('model view')), const Offset(60, 0));
    await tester.pump();
    expect(window.view.yaw, isNot(before.yaw));
    await tester.tap(find.byTooltip('Move the light'));
    await tester.pump();
    await tester.drag(find.byKey(const Key('model view')), const Offset(0, -40));
    await tester.pump();
    expect(window.view.lightHeight, greaterThan(before.lightHeight));
    await tester.tap(find.text('Cube'));
    await tester.pump();
    expect(window.view.shape, ModelShape.cube);
    final canvas = tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).canvas;
    final layers = canvas.layers.length;
    await tester.tap(find.byTooltip('Place on the drawing'));
    for (var i = 0; i < 40 && canvas.layers.length == layers; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(canvas.layers.length, layers + 1);
    expect(canvas.layers.last.name, contains('Cube'));
  });

  testWidgets('warp bends a layer with pins, and pixel art paints whole pixels', skip: _skip != null, (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.physicalSize = const Size(1440, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: StudioPage(settings: AppSettings.memory()),
      ),
    );
    for (var i = 0; i < 20 && find.byTooltip('Add a layer').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    final page = tester.state(find.byType(StudioPage)) as dynamic;
    final canvas = tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).canvas;
    final layer = canvas.layers.first.id;
    final red = Uint8List(40 * 40 * 4);
    for (var i = 0; i < red.length; i += 4) {
      red.setAll(i, [220, 0, 0, 255]);
    }
    canvas.pasteRgba(red, 40, 40, at: const Offset(200, 200), layer: layer);
    page.debugStartWarp(WarpKind.pins);
    await tester.pump();
    expect(find.byType(WarpBar), findsOneWidget);
    final warp = page.debugWarp as WarpState;
    warp.down(const Offset(220, 220), 10);
    warp.move(const Offset(620, 220));
    warp.up();
    canvas.liquifyPins(warp.pinsFrom, warp.pinsTo);
    await tester.tap(find.byTooltip('Done'));
    await tester.pump();
    expect(find.byType(WarpBar), findsNothing);
    expect((canvas.pickColor(const Offset(620, 220))!.r * 255).round(), greaterThan(200));
    expect((canvas.pickColor(const Offset(220, 220))!.g * 255).round(), greaterThan(200));

    // Pixel art mode: sharp pixels on screen and a whole-pixel brush.
    page.debugSearch('Pixel art mode');
    await tester.pump();
    expect(canvas.pixelView, isTrue);
    canvas.beginStroke(layer: layer);
    canvas.pushSamples(
      Float32List.fromList([
        for (var i = 0; i < 30; i++) ...[100.0 + i * 1.7, 600.0 + i * 0.9, 1, 0, 0, i * 4.0, 0],
      ]),
    );
    canvas.endStroke();
    final px = canvas.snapshot();
    final shades = <int>{};
    for (var y = 590; y < 640; y++) {
      for (var x = 90; x < 160; x++) {
        shades.add(px[(y * canvas.width + x) * 4 + 1]);
      }
    }
    // Only paper and ink: no soft edges in between.
    expect(shades.length, 2, reason: '$shades');
  });

  testWidgets('text stays editable after it is moved', skip: _skip != null, (tester) async {
    tester.view.physicalSize = const Size(1440, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: StudioPage(settings: AppSettings.memory()),
      ),
    );
    for (var i = 0; i < 20 && find.byTooltip('Add a layer').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    final page = tester.state(find.byType(StudioPage)) as dynamic;
    final canvas = tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).canvas;
    const spec = TextSpec(text: 'AAAA', font: 'Inter', size: 120, color: Color(0xFF0000FF));
    await tester.runAsync(() => page.debugAddText(spec) as Future<void>);
    await tester.pump();
    final layer = canvas.layers.last.id;
    expect(page.debugTextOn(layer), isNotNull);
    page.debugMove(const ViewTransform(1, 0, 0, 1, 0, 600));
    await tester.pump();
    int ink(Rect r) {
      final px = canvas.snapshot();
      var n = 0;
      for (var y = r.top.toInt(); y < r.bottom; y++) {
        for (var x = r.left.toInt(); x < r.right; x++) {
          final i = (y * canvas.width + x) * 4;
          if (px[i + 2] > 200 && px[i] < 80) n++;
        }
      }
      return n;
    }

    final h = canvas.height.toDouble(), w = canvas.width.toDouble();
    final below = Rect.fromLTWH(0, h / 2 + 400, w, h / 2 - 400);
    expect(ink(below), greaterThan(0), reason: 'moved down');
    await tester.runAsync(
      () =>
          page.debugChangeText(TextSpec(text: 'BB', font: spec.font, size: spec.size, color: spec.color))
              as Future<void>,
    );
    await tester.pump();
    expect((page.debugTextOn(layer) as TextSpec).text, 'BB');
    expect(ink(below), greaterThan(0), reason: 'still where it was moved to');
    expect(ink(Rect.fromLTWH(0, h / 2 - 200, w, 400)), 0, reason: 'nothing left in the middle');
  });

  Future<(dynamic, MPaintCanvas)> openStudio(WidgetTester tester, AppSettings settings) async {
    tester.view.physicalSize = const Size(1440, 900) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: StudioPage(settings: settings),
      ),
    );
    for (var i = 0; i < 20 && find.byTooltip('Add a layer').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    final page = tester.state(find.byType(StudioPage)) as dynamic;
    return (page, tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).canvas);
  }

  testWidgets('pen and shapes, paper, perspective and the storyboard', skip: _skip != null, (tester) async {
    final (page, canvas) = await openStudio(tester, AppSettings.memory());
    final layers = canvas.layers.length;
    // A box dragged out goes on a new stroke layer as sharp lines.
    page.debugStartShapes(ShapeKind.rect);
    await tester.pump();
    expect(find.byType(ShapeBar), findsOneWidget);
    final view = tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView));
    view.onCanvasDrag!(const Offset(200, 200), Offset.zero, MPaintDragPhase.start);
    view.onCanvasDrag!(const Offset(500, 400), Offset.zero, MPaintDragPhase.move);
    view.onCanvasDrag!(const Offset(500, 400), Offset.zero, MPaintDragPhase.end);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(canvas.layers.length, layers + 1);
    final shapes = canvas.layers.last;
    expect(shapes.strokes, isTrue);
    expect(canvas.strokeOutlines(shapes.id).length, 1);
    final px = canvas.snapshot();
    int ink(int x, int y) =>
        765 - px[(y * canvas.width + x) * 4] - px[(y * canvas.width + x) * 4 + 1] - px[(y * canvas.width + x) * 4 + 2];
    expect(ink(350, 200), greaterThan(ink(40, 40) + 200), reason: 'the top edge');
    expect(ink(350, 300), lessThan(ink(40, 40) + 10), reason: 'empty inside');
    // The pen: three points, closed, then Done.
    final s = page.debugShape as ShapeState;
    s.kind = ShapeKind.pen;
    for (final p in const [Offset(700, 200), Offset(900, 200), Offset(800, 380), Offset(700, 200)]) {
      s
        ..down(p, 10)
        ..up();
    }
    expect(s.closed, isTrue);
    await tester.runAsync(() => page.debugEndShapes() as Future<void>);
    await tester.pump();
    expect(find.byType(ShapeBar), findsNothing);
    expect(canvas.strokeOutlines(shapes.id).length, 2);

    // Paper: kept with the drawing and sent to the engine.
    page.debugSearch('Paper');
    await tester.pump();
    expect(find.byType(PaperSheet), findsOneWidget);
    await tester.tap(find.byKey(const Key('paper 5')));
    await tester.pump();
    expect(canvas.paper, MPaintPaper.sanded);
    expect(canvas.paperStrength, greaterThan(0));
    expect(canvas.appNotes, contains('sanded'));

    // Perspective from the warp bar.
    page.debugStartWarp(WarpKind.perspective);
    await tester.pump();
    expect(find.text('Perspective'), findsWidgets);
    final warp = page.debugWarp as WarpState;
    expect(warp.corners.length, 4);
    await tester.tap(find.byTooltip('Cancel the warp'));
    await tester.pump();

    // The storyboard: panels, a shot note and a time.
    page.debugSearch('Storyboard');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    expect(find.byType(StoryboardSheet), findsOneWidget);
    final panels = canvas.layers.length;
    await tester.tap(find.byKey(const Key('add panel')));
    await tester.pump();
    expect(canvas.layers.length, panels + 1);
    await tester.enterText(find.byKey(Key('shot note ${panels + 1}')), 'The door opens');
    await tester.tap(find.byKey(Key('longer ${panels + 1}')));
    await tester.pump();
    expect(canvas.appNotes, contains('The door opens'));
    expect(canvas.appNotes, contains('2.5'));
  });

  testWidgets('a palm on the screen leaves no marks', skip: _skip != null, (tester) async {
    final (_, canvas) = await openStudio(tester, AppSettings.memory());
    final before = canvas.snapshot();
    final centre = tester.getCenter(find.byType(MPaintCanvasView));
    // A wide touch is a palm.
    final palm = await tester.createGesture(kind: PointerDeviceKind.touch, pointer: 11);
    await palm.downWithCustomEvent(
      centre,
      PointerDownEvent(pointer: 11, position: centre, kind: PointerDeviceKind.touch, radiusMajor: 40, radiusMinor: 30),
    );
    await palm.moveBy(const Offset(120, 30));
    await palm.up();
    await tester.pump();
    expect(listEquals(before, canvas.snapshot()), isTrue, reason: 'the palm drew nothing');
    // A finger still draws.
    final finger = await tester.createGesture(kind: PointerDeviceKind.touch, pointer: 12);
    await finger.down(centre);
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(20, 6));
    }
    await finger.up();
    await tester.pump();
    expect(listEquals(before, canvas.snapshot()), isFalse, reason: 'a finger still draws');
    // While the pen is down, and just after, touches are palms.
    final state = tester.state<MPaintCanvasViewState>(find.byType(MPaintCanvasView));
    const touch = PointerDownEvent(pointer: 20, kind: PointerDeviceKind.touch);
    expect(state.isPalm(touch), isFalse);
    final pen = await tester.createGesture(kind: PointerDeviceKind.stylus, pointer: 13);
    await pen.down(centre + const Offset(0, 200));
    expect(state.isPalm(touch), isTrue);
    await pen.up();
    await tester.pump();
    // Pen only and the palm switch are in More.
    expect(tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).palmRejection, isTrue);
  });

  testWidgets('practice: drills are scored stroke by stroke, poses come one after another', skip: _skip != null, (
    tester,
  ) async {
    final (page, canvas) = await openStudio(tester, AppSettings.memory());
    final layers = canvas.layers.length;
    page.debugStartPractice(PracticeKind.lines);
    await tester.pump();
    expect(find.byType(PracticeBar), findsOneWidget);
    expect(canvas.layers.length, layers + 1);
    final drills = page.debugDrills as List<DrillTarget>;
    for (var n = 0; n < 10; n++) {
      final t = drills[n] as LineTarget;
      page.debugDrillDrag(t.a, MPaintDragPhase.start);
      for (var i = 1; i <= 20; i++) {
        page.debugDrillDrag(Offset.lerp(t.a, t.b, i / 20)!, MPaintDragPhase.move);
      }
      page.debugDrillDrag(t.b, MPaintDragPhase.end);
      await tester.pump();
    }
    expect((page.debugDrillScores as List<int>).every((s) => s > 90), isTrue, reason: '${page.debugDrillScores}');
    // Ten done ends the practice, and the lines are on the layer.
    expect(find.byType(PracticeBar), findsNothing);
    final line = drills.first as LineTarget;
    final mid = Offset.lerp(line.a, line.b, 0.5)!;
    final px = canvas.snapshot();
    final at = (mid.dy.round() * canvas.width + mid.dx.round()) * 4;
    expect(px[at] + px[at + 1] + px[at + 2], lessThan(600), reason: 'ink on the paper');

    await tester.runAsync(() async {
      page.debugStartPractice(PracticeKind.gesture, seconds: 30);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    expect(canvas.layers.length, layers + 2);
    expect(find.textContaining('0:30'), findsOneWidget);
    await tester.tap(find.byTooltip('Next pose'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    expect(canvas.layers.length, layers + 3);
    page.debugStopPractice();
    await tester.pump();
    expect(find.byType(PracticeBar), findsNothing);
  });

  testWidgets('shortcuts: your own key, finger tap and pen button', skip: _skip != null, (tester) async {
    final settings = AppSettings.memory();
    settings.shortcuts = settings.shortcuts
        .set(KeyTrigger(LogicalKeyboardKey.keyQ), StudioAction.eraser)
        .set(OtherTrigger.tap2, StudioAction.hideBars)
        .set(OtherTrigger.penButton, StudioAction.pixelArt);
    final (page, canvas) = await openStudio(tester, settings);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyQ);
    await tester.pump();
    expect(tester.widget<MPaintCanvasView>(find.byType(MPaintCanvasView)).eraser, isTrue);
    // A pen touch with the side button held turns on pixel art and draws nothing.
    final before = canvas.snapshot();
    final centre = tester.getCenter(find.byType(MPaintCanvasView));
    final pen = await tester.createGesture(kind: PointerDeviceKind.stylus, buttons: kPrimaryStylusButton);
    await pen.down(centre);
    await pen.moveBy(const Offset(80, 40));
    await pen.up();
    await tester.pump();
    expect(canvas.pixelView, isTrue);
    expect(listEquals(before, canvas.snapshot()), isTrue);
    // Two fingers tapping now hides the bars instead of undoing.
    final a = await tester.createGesture(kind: PointerDeviceKind.touch);
    final b = await tester.createGesture(kind: PointerDeviceKind.touch, pointer: 9);
    await a.down(centre);
    await b.down(centre + const Offset(60, 0));
    await a.up();
    await b.up();
    await tester.pump();
    expect(find.byTooltip('Add a layer'), findsNothing);
  });

  testWidgets('drawing together: strokes from the other side appear here, and ours go there', skip: _skip != null, (
    tester,
  ) async {
    final (page, canvas) = await openStudio(tester, AppSettings.memory());
    final host = (await tester.runAsync(() => page.debugHostTogether() as Future<TogetherHost?>))!;
    final got = <TogetherOp>[];
    final guest = (await tester.runAsync(() async {
      final g = await TogetherGuest.join(PadHostInfo('127.0.0.1', host.boundPort, 'here'), host.code, name: 'Ravi');
      g.onOp = got.add;
      for (var i = 0; i < 60 && g.takeEarlyFiles().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        if (i == 59) fail('no drawing came');
      }
      return g;
    }))!;
    await tester.pump();
    expect(find.text('Drawing with Ravi'), findsOneWidget);
    final layers = canvas.layers.length;
    await tester.runAsync(() async {
      guest.send(
        StrokeOp(
          layer: 0,
          brush: BrushSettings.preset(BrushPreset.ink).copyWith(radius: 10),
          color: const Color(0xFF00AA00),
          samples: Float32List.fromList([
            for (var i = 0; i < 30; i++) ...[300.0 + i * 10, 300, 1, 0, 0, i * 8.0, 0],
          ]),
        ),
      );
      guest.send(const LayerOp(1 << 30));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    expect(canvas.layers.length, layers + 1);
    final px = canvas.snapshot();
    final at = (300 * canvas.width + 450) * 4;
    expect(px[at + 1], greaterThan(120), reason: 'their green line is here');
    expect(px[at], lessThan(80));
    // A stroke made here goes to them, and the brush here is ours again.
    canvas.beginStroke(layer: canvas.layers.first.id);
    canvas.pushSamples(
      Float32List.fromList([
        for (var i = 0; i < 10; i++) ...[100.0 + i * 10, 100, 1, 0, 0, i * 8.0, 0],
      ]),
    );
    canvas.endStroke();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    final stroke = got.whereType<StrokeOp>().single;
    expect(stroke.color, isNot(const Color(0xFF00AA00)));
    expect(stroke.samples.length, 70);
    await tester.runAsync(() async {
      await guest.stop();
      await page.debugStopTogether();
    });
    await tester.pump();
    expect(find.text('Drawing with Ravi'), findsNothing);
  });

  for (final form in [const Size(390, 844), const Size(1440, 900)]) {
    testWidgets(
      'the drawing screen lays out right to left in Arabic (${form.width.toInt()} wide)',
      skip: _skip != null,
      (tester) async {
        L10n.use(AppLanguage.arabic);
        addTearDown(() => L10n.use(AppLanguage.english));
        tester.view.physicalSize = form * 2;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: studioTheme(Brightness.light),
            locale: const Locale('ar'),
            supportedLocales: L10n.locales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: StudioPage(settings: AppSettings.memory()),
          ),
        );
        for (var i = 0; i < 20 && find.byType(MPaintCanvasView).evaluate().isEmpty; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 300));
        expect(Directionality.of(tester.element(find.byType(MPaintCanvasView))), TextDirection.rtl);
        expect(tester.takeException(), isNull);
        // The toolbars are in Arabic: layers is a button with its tooltip.
        expect(find.text('الطبقات').evaluate().length + find.byTooltip('الطبقات').evaluate().length, greaterThan(0));
      },
    );
  }
}
