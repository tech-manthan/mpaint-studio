import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/drawing_store.dart';
import 'package:mpaint_studio/src/gallery_page.dart';
import 'package:mpaint_studio/src/theme.dart';

void main() {
  testWidgets('My drawings: rename, copy, delete and put back', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('mpaint-gallery')))!;
    final store = DrawingStore(root);
    store.drawings.createSync(recursive: true);
    final cat = File('${store.drawings.path}/Cat.mpaint')..writeAsStringSync('x');
    File? moved = cat;
    var told = 0;

    Future<void> settle() async {
      for (var i = 0; i < 25; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: GalleryPage(
          store: store,
          current: cat,
          onSettings: () {},
          onCurrentMoved: (f) {
            moved = f;
            told++;
          },
        ),
      ),
    );
    await settle();
    expect(find.text('Cat'), findsOneWidget);

    // Rename the open drawing: the screen is told where it went.
    await tester.tap(find.byTooltip('More for this drawing'));
    await settle();
    await tester.tap(find.text('Rename'));
    await settle();
    await tester.enterText(find.byType(TextField), 'Tiger');
    await tester.tap(find.widgetWithText(TextButton, 'Rename'));
    await settle();
    expect(find.text('Tiger'), findsOneWidget);
    expect(told, 1);
    expect(moved?.path, endsWith('Tiger.mpaint'));

    // A copy, then delete the open drawing.
    await tester.tap(find.byTooltip('More for this drawing').first);
    await settle();
    await tester.tap(find.text('Make a copy'));
    await settle();
    expect(find.text('Tiger copy'), findsOneWidget);
    final tiger = find.ancestor(of: find.text('Tiger'), matching: find.byType(InkWell)).first;
    await tester.longPress(tiger);
    await settle();
    await tester.tap(find.text('Delete'));
    await settle();
    expect(find.text('Tiger'), findsNothing);
    expect(told, 2);
    expect(moved, isNull);
    expect(find.byTooltip('Recently deleted'), findsOneWidget);

    // Recently deleted puts it back.
    await tester.tap(find.byTooltip('Recently deleted'));
    await settle();
    expect(find.text('Tiger'), findsOneWidget);
    expect(find.textContaining('days left'), findsOneWidget);
    await tester.tap(find.byTooltip('Put back'));
    await settle();
    expect(find.text('Nothing here'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to My drawings'));
    await settle();
    expect(find.text('Tiger'), findsOneWidget);
    expect(find.byTooltip('Recently deleted'), findsNothing);
    await tester.runAsync(() => root.delete(recursive: true));
  });

  testWidgets('My drawings: export every drawing in one go', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('mpaint-gallery')))!;
    final store = DrawingStore(root);
    store.drawings.createSync(recursive: true);
    for (final n in ['Cat', 'Dog', 'Owl']) {
      File('${store.drawings.path}/$n.mpaint').writeAsStringSync('x');
    }
    List<File>? got;
    String? ext;
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: GalleryPage(
          store: store,
          current: null,
          onSettings: () {},
          onExportAll: (files, e) async {
            got = files;
            ext = e;
          },
        ),
      ),
    );
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byTooltip('Export every drawing'));
    await tester.pumpAndSettle();
    expect(find.text('Export every drawing (3)'), findsOneWidget);
    await tester.tap(find.text('Photoshop files, with layers'));
    await tester.pumpAndSettle();
    expect(got?.map((f) => f.uri.pathSegments.last).toSet(), {'Cat.mpaint', 'Dog.mpaint', 'Owl.mpaint'});
    expect(ext, 'psd');
  });
}
