import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mpaint_studio/src/sprite_sheet.dart';
import 'package:mpaint_studio/src/warp_tool.dart';

void main() {
  test('frames go on a near-square grid with a JSON list game tools read', () {
    expect(spriteGrid(1), (cols: 1, rows: 1));
    expect(spriteGrid(5), (cols: 3, rows: 2));
    expect(spriteGrid(9), (cols: 3, rows: 3));
    final j = jsonDecode(spriteJson(image: 'a.png', frames: 5, width: 16, height: 24, fps: 10)) as Map;
    final frames = j['frames'] as List;
    expect(frames.length, 5);
    expect((frames[4] as Map)['frame'], {'x': 16, 'y': 24, 'w': 16, 'h': 24});
    expect((frames[0] as Map)['duration'], 100);
    expect((j['meta'] as Map)['size'], {'w': 48, 'h': 48});
  });

  testWidgets('the sheet keeps every pixel sharp', (tester) async {
    Future<List<int>> frame(int r, int g, int b) async {
      final rec = ui.PictureRecorder();
      ui.Canvas(rec).drawRect(const ui.Rect.fromLTWH(0, 0, 4, 4), ui.Paint()..color = ui.Color.fromARGB(255, r, g, b));
      final img = await rec.endRecording().toImage(4, 4);
      return (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    }

    final sheet = (await tester.runAsync(() async {
      final f = [await frame(255, 0, 0), await frame(0, 255, 0), await frame(0, 0, 255)];
      final png = await composeSpriteSheet([for (final x in f) Uint8List.fromList(x)]);
      final codec = await ui.instantiateImageCodec(png);
      final img = (await codec.getNextFrame()).image;
      final px = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
      return (img.width, img.height, px);
    }))!;
    expect((sheet.$1, sheet.$2), (8, 8));
    // Top-left red, top-right green, bottom-left blue, bottom-right empty.
    expect(sheet.$3.sublist(0, 4), [255, 0, 0, 255]);
    expect(sheet.$3.sublist((0 * 8 + 4) * 4, (0 * 8 + 4) * 4 + 4), [0, 255, 0, 255]);
    expect(sheet.$3.sublist((4 * 8 + 0) * 4, (4 * 8 + 0) * 4 + 4), [0, 0, 255, 255]);
    expect(sheet.$3[(4 * 8 + 4) * 4 + 3], 0);
  });

  test('warp handles: mesh points drag, pins are added, moved and taken away', () {
    final w = WarpState(WarpKind.mesh, const ui.Rect.fromLTWH(0, 0, 100, 100));
    expect(w.mesh.length, 9);
    expect(w.changed, isFalse);
    w.down(const ui.Offset(51, 49), 5);
    expect(w.move(const ui.Offset(70, 60)), isTrue);
    w.up();
    expect(w.mesh[4], const ui.Offset(70, 60));
    expect(w.changed, isTrue);
    w.resize(4);
    expect(w.mesh.length, 16);
    expect(w.changed, isFalse);
    w.kind = WarpKind.pins;
    w.down(const ui.Offset(20, 20), 5);
    w.move(const ui.Offset(30, 20));
    w.up();
    expect(w.pinsFrom, [const ui.Offset(20, 20)]);
    expect(w.pinsTo, [const ui.Offset(30, 20)]);
    // A tap on the pin without moving takes it away.
    w.down(const ui.Offset(30, 20), 5);
    expect(w.up(), isTrue);
    expect(w.pinsTo, isEmpty);
  });
}
