import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/print_preview.dart';
import 'package:mpaint_studio/src/sheets.dart';
import 'package:mpaint_studio/src/theme.dart';

final _skip = Platform.environment['MPAINT_FFI_LIB'] == null ? 'needs MPAINT_FFI_LIB' : null;

void main() {
  test('changed areas get stripes over a grey copy', () {
    final px = Uint8List.fromList([0, 255, 0, 255, 100, 100, 100, 255]);
    final m = markOutside(px, Uint8List.fromList([255, 0]), 2);
    expect(m.sublist(0, 4), [255, 0, 200, 255]);
    expect(m.sublist(4, 8), [100, 100, 100, 255]);
  });

  testWidgets('the print preview says how much prints duller and saves CMYK', skip: _skip != null, (tester) async {
    const w = 60, h = 40;
    final px = Uint8List(w * h * 4);
    for (var i = 0; i < w * h; i++) {
      px.setAll(i * 4, i % w < 30 ? [0, 255, 64, 255] : [200, 190, 170, 255]);
    }
    final dir = Directory.systemTemp.createTempSync('print');
    addTearDown(() => dir.deleteSync(recursive: true));
    Uint8List? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: PrintPreviewPage(
          rgba: px,
          width: w,
          height: h,
          profiles: PrintProfiles(File('${dir.path}/p.icc')),
          color: const Color(0xFF00FF00),
          onSave: (t) async => saved = t,
        ),
      ),
    );
    for (var i = 0; i < 60 && find.textContaining('will print duller').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.textContaining('50%'), findsOneWidget);
    expect(find.textContaining('prints duller'), findsOneWidget);
    await tester.tap(find.text('What changes'));
    await tester.pump();
    expect(find.byType(RawImage), findsOneWidget);
    await tester.tap(find.text('Save for print'));
    for (var i = 0; i < 40 && saved == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(saved?.sublist(0, 4), [0x49, 0x49, 0x2A, 0]);
    // A profile that isn't for a printer is turned down and nothing is kept.
    Object? error;
    await tester.runAsync(() async {
      try {
        await PrintProfiles(File('${dir.path}/p.icc')).use(Uint8List.fromList([1, 2]));
      } on Object catch (e) {
        error = e;
      }
    });
    expect(error, isA<MPaintException>());
    expect(File('${dir.path}/p.icc').existsSync(), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Share offers sharp SVG and PDF and CMYK TIFF under more formats', (tester) async {
    ShareFormat? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ShareSheet(title: 'A', subtitle: 'B', advanced: true, onShare: (f) => picked = f),
          ),
        ),
      ),
    );
    for (final t in ['SVG with sharp lines', 'PDF with sharp lines', 'CMYK TIFF for print shops']) {
      expect(find.text(t), findsOneWidget);
    }
    await tester.ensureVisible(find.text('SVG with sharp lines'));
    await tester.tap(find.text('SVG with sharp lines'));
    await tester.pump();
    await tester.ensureVisible(find.text('Share'));
    await tester.tap(find.text('Share'));
    expect(picked, ShareFormat.svg);
  });
}
