import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/paper_sheet.dart';
import 'package:mpaint_studio/src/shape_tool.dart';
import 'package:mpaint_studio/src/storyboard.dart';
import 'package:mpaint_studio/src/theme.dart';
import 'package:mpaint_studio/src/warp_tool.dart';

void main() {
  test('storyboard notes keep shot notes and times, and make an animatic', () {
    final s = StoryNotes.parse({
      '3': {'note': 'Wide: the street', 'sec': 1.5},
      '7': {'note': '', 'sec': 'x'},
      'bad': {'note': 'no'},
    });
    expect(s[3].note, 'Wide: the street');
    expect(s[3].seconds, 1.5);
    expect(s[7].seconds, ShotNote.defaultSeconds);
    expect(s[99].note, '');
    expect(s.total([3, 7]), 3.5);
    expect(StoryNotes().toJson(), isNull, reason: 'nothing written, nothing kept');
    expect(StoryNotes.parse(s.toJson())[3].seconds, 1.5);
    // Each panel held for its time at four pictures a second.
    expect(animaticFrames(['a', 'b', 'c'], [1.5, 0.25, 0.1]), ['a', 'a', 'a', 'a', 'a', 'a', 'b', 'c']);
    expect(clock(65), '1:05');
  });

  test('shapes: a box, a star and a pen curve', () {
    final box = ShapeState(ShapeKind.rect)
      ..down(const Offset(10, 20), 8)
      ..move(const Offset(110, 80));
    expect(box.up(), isTrue);
    final (pts, closed) = box.outlines().single;
    expect(closed, isTrue);
    expect(pts.first, const Offset(10, 20));
    expect(pts[2], const Offset(110, 80));

    final star = ShapeState(ShapeKind.star)
      ..points = 6
      ..down(Offset.zero, 8)
      ..move(const Offset(100, 100))
      ..up();
    expect(star.outlines().single.$1.length, 13, reason: '12 corners and back to the start');
    star.polygon = true;
    expect(star.outlines().single.$1.length, 7);

    final tiny = ShapeState(ShapeKind.ellipse)
      ..down(Offset.zero, 8)
      ..move(const Offset(1, 1));
    expect(tiny.up(), isFalse, reason: 'too small to keep');

    final pen = ShapeState(ShapeKind.pen)
      ..down(const Offset(0, 0), 8)
      ..up()
      // A drag out of the second point bends the line into a curve.
      ..down(const Offset(100, 0), 8)
      ..move(const Offset(100, 60))
      ..up();
    expect(pen.anchors.length, 2);
    final curve = pen.outlines().single.$1;
    expect(curve.length, greaterThan(8));
    expect(curve.map((p) => p.dy).reduce((a, b) => a < b ? a : b), lessThan(-5), reason: 'the curve bows');
    pen
      ..down(const Offset(50, 100), 8)
      ..up()
      ..down(const Offset(1, 1), 8)
      ..up();
    expect(pen.closed, isTrue, reason: 'back on the first point closes the path');
    pen.undoPoint();
    expect(pen.closed, isFalse);
  });

  test('perspective keeps the corners where they are pinned', () {
    final w = WarpState(WarpKind.perspective, const Rect.fromLTWH(0, 0, 100, 100));
    expect(w.changed, isFalse);
    w.down(const Offset(100, 0), 10);
    w.move(const Offset(80, 20));
    w.up();
    expect(w.changed, isTrue);
    expect(w.perspectivePoint(1, 0).dx, closeTo(80, 1e-6));
    expect(w.perspectivePoint(1, 0).dy, closeTo(20, 1e-6));
    expect(w.perspectivePoint(0, 1), const Offset(0, 100));
    // The far side is squeezed: the middle isn't halfway any more.
    expect(w.perspectivePoint(0.5, 0.5).dx, isNot(closeTo(45, 0.5)));
  });

  test('paper is kept with the drawing, plain keeps nothing', () {
    expect(const PaperChoice.plain().toNotes(), isNull);
    final c = PaperChoice.fromNotes({'kind': 'canvas', 'strength': 0.7});
    expect(c.paper, MPaintPaper.canvas);
    expect(c.strength, 0.7);
    expect(PaperChoice.fromNotes(c.toNotes()).paper, MPaintPaper.canvas);
    expect(PaperChoice.fromNotes({'kind': 'nope', 'strength': 1}).isPlain, isTrue);
  });

  testWidgets('paper sheet picks a paper, the storyboard sheet edits shots', (tester) async {
    PaperChoice? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: Scaffold(
          body: PaperSheet(choice: const PaperChoice.plain(), onChanged: (c) => picked = c),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('paper 4')));
    expect(picked?.paper, MPaintPaper.canvas);
    expect(picked?.strength, 0.5);

    var notes = StoryNotes();
    var added = 0;
    Future<void> show() => tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(Brightness.light),
        home: Scaffold(
          body: StoryboardSheet(
            panels: const [(1, 'Shot 1'), (2, 'Shot 2')],
            notes: notes,
            current: 1,
            onPick: (_) {},
            onNote: (id, n) => notes = StoryNotes({...notes.shots, id: n}),
            onAdd: () => added++,
            onVideo: () {},
            onBoard: () {},
          ),
        ),
      ),
    );
    await show();
    expect(find.text('2 panels · 0:04'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('shot note 2')), 'Close up: she smiles');
    await tester.tap(find.byKey(const Key('longer 2')));
    await show();
    expect(notes[2].note, 'Close up: she smiles');
    expect(notes[2].seconds, 2.5);
    expect(find.text('2.5s'), findsOneWidget);
    await tester.tap(find.byKey(const Key('add panel')));
    expect(added, 1);
  });

  testWidgets('the storyboard page has every panel on it', (tester) async {
    await tester.runAsync(() async {
      Future<Uint8List> picture(Color color) async {
        final rec = ui.PictureRecorder();
        Canvas(rec).drawColor(color, BlendMode.src);
        final img = await rec.endRecording().toImage(160, 90);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        img.dispose();
        return png!.buffer.asUint8List();
      }

      final png = await composeBoard(
        title: 'Chase',
        pictures: [
          for (final c in [Colors.red, Colors.green, Colors.blue, Colors.black]) await picture(c),
        ],
        notes: const [
          ShotNote(note: 'Wide'),
          ShotNote(seconds: 1),
          ShotNote(),
          ShotNote(note: 'End', seconds: 3),
        ],
      );
      final codec = await ui.instantiateImageCodec(png);
      final img = (await codec.getNextFrame()).image;
      // Three across and two rows.
      expect(img.width, 48 * 2 + 3 * 480 + 2 * 32);
      expect(img.height, greaterThan(2 * 270));
      img.dispose();
    });
  });
}
