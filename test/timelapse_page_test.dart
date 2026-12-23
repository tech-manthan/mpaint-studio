import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/theme.dart';
import 'package:mpaint_studio/src/timelapse_page.dart';

void main() {
  testWidgets('plays frames and scrubs', (tester) async {
    final dir = Directory.systemTemp.createTempSync('studio-tl');
    final frames = [
      for (final (i, name) in ['pencil', 'ink', 'charcoal'].indexed)
        File('assets/brushes/$name.png').copySync('${dir.path}/frame_00000$i.jpg'),
    ];
    var shared = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: TimelapsePage(title: 'Drawing 1', frames: frames, onShareVideo: () => shared++),
      ),
    );
    await tester.pump();
    expect(find.text('1 / 3'), findsOneWidget);
    // Plays on its own to the end.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.byTooltip('Play'), findsOneWidget);
    await tester.drag(find.byType(Slider), const Offset(-600, 0));
    await tester.pump();
    expect(find.text('1 / 3'), findsOneWidget);
    await tester.tap(find.byTooltip('Share as a video'));
    expect(shared, 1);
    expect(tester.takeException(), isNull);
    dir.deleteSync(recursive: true);
  });

  testWidgets('says so when there are no frames', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.dark),
        home: const TimelapsePage(title: 'Drawing 1', frames: []),
      ),
    );
    expect(find.textContaining('No timelapse yet'), findsOneWidget);
  });
}
