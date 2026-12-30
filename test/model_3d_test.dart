import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mpaint_studio/src/model_3d.dart';

void main() {
  test('every shape is closed and faces outwards', () {
    for (final s in ModelShape.values) {
      final m = s.mesh;
      expect(m.triangles.length % 3, 0);
      // Normals point away from the middle on average.
      var out = 0.0;
      for (var i = 0; i < m.points.length; i++) {
        out += m.smoothNormals[i].dot(m.points[i]);
      }
      expect(out, greaterThan(0), reason: s.label);
    }
  });

  testWidgets('the model renders lit from the light side', (tester) async {
    final r = (await tester.runAsync(
      () => renderModel(
        const ModelView(
          shape: ModelShape.sphere,
          look: ModelLook.smooth,
          yaw: 0,
          pitch: 0,
          lightTurn: -1.2,
          lightHeight: 0.2,
          shadow: false,
        ),
        200,
      ),
    ))!;
    int bright(int x, int y) => r.rgba[(y * 200 + x) * 4];
    // Light from the left: the left side is brighter than the right.
    expect(bright(60, 104), greaterThan(bright(140, 104) + 40));
    // Corners stay see-through.
    expect(r.rgba[3], 0);
    final out = Platform.environment['MPAINT_KEEP_MODELS'];
    if (out != null) {
      for (final s in ModelShape.values) {
        for (final l in ModelLook.values) {
          final m = (await tester.runAsync(() => renderModel(ModelView(shape: s, look: l), 240)))!;
          final img = (await tester.runAsync(() async {
            final c = await decodeImageFromPixelsAsync(m.rgba, 240, 240);
            final png = await c.toByteData(format: ImageByteFormat.png);
            return png!.buffer.asUint8List();
          }))!;
          File('$out/${s.name}-${l.name}.png').writeAsBytesSync(img);
        }
      }
    }
  });
}

Future<Image> decodeImageFromPixelsAsync(List<int> rgba, int w, int h) {
  final done = Completer<Image>();
  decodeImageFromPixels(Uint8List.fromList(rgba), w, h, PixelFormat.rgba8888, done.complete);
  return done.future;
}
