import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart' show ViewTransform;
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

  testWidgets('balloons go round the text, white with an outline, tails on either side', (tester) async {
    await tester.runAsync(() async {
      final plain = (await renderText(
        const TextSpec(text: 'Hi!', font: 'Inter', size: 40, color: Color(0xFF000000)),
        maxWidth: 2000,
      ))!;
      for (final b in Balloon.values.skip(1)) {
        final px = (await renderText(
          TextSpec(text: 'Hi!', font: 'Inter', size: 40, color: const Color(0xFF000000), balloon: b),
          maxWidth: 2000,
        ))!;
        expect(px.width, greaterThan(plain.width), reason: b.name);
        expect(px.height, greaterThan(plain.height), reason: b.name);
        var white = 0, black = 0;
        for (var i = 0; i < px.rgba.length; i += 4) {
          if (px.rgba[i + 3] == 255 && px.rgba[i] > 250) white++;
          if (px.rgba[i + 3] == 255 && px.rgba[i] < 10) black++;
        }
        expect(white, greaterThan(black), reason: '${b.name} is mostly white inside');
        expect(black, greaterThan(0), reason: '${b.name} has an outline and text');
      }
      // The speech tail sticks out at the bottom on the side asked for.
      Future<int> bottomLeftInk(bool right) async {
        final px = (await renderText(
          TextSpec(
            text: 'Hello',
            font: 'Inter',
            size: 40,
            color: const Color(0xFF000000),
            balloon: Balloon.speech,
            tailRight: right,
          ),
          maxWidth: 2000,
        ))!;
        var n = 0;
        for (var y = px.height - 20; y < px.height; y++) {
          for (var x = 0; x < px.width ~/ 2; x++) {
            if (px.rgba[(y * px.width + x) * 4 + 3] > 0) n++;
          }
        }
        return n;
      }

      expect(await bottomLeftInk(false), greaterThan(await bottomLeftInk(true)));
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

  test('fonts for every script are in the app with their licence', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final f in [...scriptFonts.map((f) => f.family), ...scriptFallback]) {
      expect(pubspec, contains('family: $f'), reason: f);
    }
    expect(File('assets/fonts/noto/Noto-OFL.txt').readAsStringSync(), contains('SIL Open Font License, Version 1.1'));
    expect(pubspec, contains('assets/fonts/noto/Noto-OFL.txt'));
  });

  test('Arabic, Hebrew and Urdu run right to left, the rest left to right', () {
    expect(readsRightToLeft('سلام'), isTrue);
    expect(readsRightToLeft('שלום'), isTrue);
    expect(readsRightToLeft('  اردو hello'), isTrue);
    expect(readsRightToLeft('hello اردو'), isFalse);
    expect(readsRightToLeft('নমস্কার'), isFalse);
    expect(readsRightToLeft('123'), isFalse);
    const spec = TextSpec(text: 'مرحبا', font: 'Inter', size: 40, color: Color(0xFF112233), bold: true);
    expect(spec.direction, TextDirection.rtl);
    final back = TextSpec.fromJson(spec.toJson())!;
    expect(
      (back.text, back.font, back.size, back.color, back.bold),
      (spec.text, spec.font, spec.size, spec.color, true),
    );
    expect(TextSpec.fromJson({'nope': 1}), isNull);
  });

  testWidgets('Indian and Arabic scripts are shaped with their own fonts', (tester) async {
    await tester.runAsync(() async {
      for (final (family, file) in [
        ('Noto Sans Tamil', 'NotoSansTamil-Regular.ttf'),
        ('Noto Sans Arabic', 'NotoSansArabic-Regular.ttf'),
      ]) {
        final bytes = File('assets/fonts/noto/$file').readAsBytesSync();
        await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      }
      // Tamil "kṣa" is one joined letter; Arabic letters join, so the word
      // is narrower than its letters set apart.
      Future<double> width(String text, String font) async {
        final p = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(fontFamily: font, fontSize: 40),
          ),
          textDirection: readsRightToLeft(text) ? TextDirection.rtl : TextDirection.ltr,
        )..layout();
        final w = p.width;
        p.dispose();
        return w;
      }

      final joined = await width('سلام', 'Noto Sans Arabic');
      final apart = await width('س ل ا م', 'Noto Sans Arabic') - 3 * await width(' ', 'Noto Sans Arabic');
      expect(joined, lessThan(apart));
      final px = await renderText(
        const TextSpec(text: 'வணக்கம்', font: 'Noto Sans Tamil', size: 40, color: Color(0xFF000000)),
        maxWidth: 2000,
      );
      expect(px!.rgba.where((v) => v == 255).length, greaterThan(50));
    });
  });

  testWidgets('moved text is drawn fresh where it went', (tester) async {
    await tester.runAsync(() async {
      const spec = TextSpec(text: 'Hi', font: 'Inter', size: 40, color: Color(0xFF000000));
      final plain = (await renderText(spec, maxWidth: 2000))!;
      final placed = (await renderTextPlaced(
        spec,
        maxWidth: 2000,
        place: ViewTransform.from(scale: 2, tx: 100, ty: 50),
      ))!;
      expect(placed.at, const Offset(100, 50));
      expect(placed.px.width, plain.width * 2);
      expect(placed.px.height, plain.height * 2);
      final turned = (await renderTextPlaced(spec, maxWidth: 2000, place: ViewTransform.from(rotation: 1.5707963)))!;
      expect((turned.px.width - plain.height).abs(), lessThanOrEqualTo(2));
    });
  });
}
