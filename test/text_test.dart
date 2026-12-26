import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/text_sheet.dart';
import 'package:mpaint_studio/src/theme.dart';

void main() {
  test('every built-in font is in the app with a licence', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final f in builtInFonts) {
      expect(pubspec, contains('family: ${f.family}'), reason: f.family);
    }
    for (final name in ['NotoSansDevanagari', 'NotoSerif', 'Caveat', 'JetBrainsMono', 'Baloo2']) {
      final licence = File('assets/fonts/$name-OFL.txt').readAsStringSync();
      expect(licence, contains('SIL Open Font License, Version 1.1'), reason: name);
      expect(pubspec, contains('assets/fonts/$name-OFL.txt'), reason: name);
    }
  });

  testWidgets('text turns into pixels in the colour asked for', (tester) async {
    await tester.runAsync(() async {
      final px = await renderText(
        const TextSpec(text: 'Hello नमस्ते', font: 'Inter', size: 48, color: Color(0xFFFF0000)),
        maxWidth: 2000,
      );
      expect(px, isNotNull);
      expect(px!.rgba.length, px.width * px.height * 4);
      expect(px.width, greaterThan(100));
      // Some solid red pixels and some clear ones.
      var red = 0, clear = 0;
      for (var i = 0; i < px.rgba.length; i += 4) {
        if (px.rgba[i + 3] == 255 && px.rgba[i] > 200 && px.rgba[i + 1] < 50) red++;
        if (px.rgba[i + 3] == 0) clear++;
      }
      expect(red, greaterThan(0));
      expect(clear, greaterThan(0));
      // Narrow space wraps it onto more lines.
      final narrow = await renderText(
        const TextSpec(text: 'one two three four', font: 'Inter', size: 40, color: Color(0xFF000000)),
        maxWidth: 120,
      );
      expect(narrow!.height, greaterThan(px.height));
      expect(
        await renderText(const TextSpec(text: '  ', font: 'Inter', size: 40, color: Color(0xFF000000)), maxWidth: 99),
        isNull,
      );
    });
  });

  testWidgets('pictures decode and shrink to fit', (tester) async {
    await tester.runAsync(() async {
      // A 400 x 200 picture, drawn and encoded as PNG.
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 400, 200), Paint()..color = const Color(0xFF0000FF));
      final image = await recorder.endRecording().toImage(400, 200);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      final same = await decodePicture(png, maxWidth: 1000, maxHeight: 1000);
      expect((same!.width, same.height), (400, 200));
      expect(same.rgba.sublist(0, 4), [0, 0, 255, 255]);
      final small = await decodePicture(png, maxWidth: 100, maxHeight: 100);
      expect((small!.width, small.height), (100, 50));
      expect(await decodePicture(Uint8List.fromList([1, 2, 3]), maxWidth: 10, maxHeight: 10), isNull);
    });
  });

  testWidgets('the text panel adds what was typed', (tester) async {
    TextSpec? added;
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: TextSheet(color: const Color(0xFF123456), onAdd: (s) => added = s),
          ),
        ),
      ),
    );
    expect(find.text('Add to the drawing'), findsOneWidget);
    await tester.tap(find.text('Add to the drawing'));
    expect(added, isNull, reason: 'nothing typed yet');
    await tester.enterText(find.byType(TextField), 'शुभ दिन');
    await tester.pump();
    await tester.tap(find.textContaining('Baloo 2'));
    await tester.pump();
    await tester.tap(find.text('Centre'));
    await tester.pump();
    await tester.ensureVisible(find.text('Add to the drawing'));
    await tester.tap(find.text('Add to the drawing'));
    expect(added!.text, 'शुभ दिन');
    expect(added!.font, 'Baloo 2');
    expect(added!.align, TextAlign.center);
    expect(added!.color, const Color(0xFF123456));
    expect(tester.takeException(), isNull);
  });
}
