import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Where each frame goes on a sprite sheet: a grid as close to square as
/// the frames allow, left to right, then down.
({int cols, int rows}) spriteGrid(int frames) {
  if (frames <= 0) return (cols: 0, rows: 0);
  final cols = math.sqrt(frames).ceil();
  return (cols: cols, rows: (frames / cols).ceil());
}

/// The sheet's frame list in the JSON layout game tools read (an array of
/// frames with their box and time, as TexturePacker and Aseprite write).
String spriteJson({
  required String image,
  required int frames,
  required int width,
  required int height,
  required double fps,
}) {
  final g = spriteGrid(frames);
  final ms = (1000 / fps).round();
  return const JsonEncoder.withIndent('  ').convert({
    'frames': [
      for (var i = 0; i < frames; i++)
        {
          'filename': 'frame_$i',
          'frame': {'x': (i % g.cols) * width, 'y': (i ~/ g.cols) * height, 'w': width, 'h': height},
          'rotated': false,
          'trimmed': false,
          'spriteSourceSize': {'x': 0, 'y': 0, 'w': width, 'h': height},
          'sourceSize': {'w': width, 'h': height},
          'duration': ms,
        },
    ],
    'meta': {
      'app': 'MPaint Studio',
      'image': image,
      'format': 'RGBA8888',
      'size': {'w': g.cols * width, 'h': g.rows * height},
      'scale': '1',
    },
  });
}

/// Puts the frames (encoded pictures, all the same size) side by side on
/// one see-through PNG, pixel for pixel.
Future<Uint8List> composeSpriteSheet(List<Uint8List> frames) async {
  final images = <ui.Image>[];
  try {
    for (final f in frames) {
      final codec = await ui.instantiateImageCodec(f);
      images.add((await codec.getNextFrame()).image);
    }
    if (images.isEmpty) throw StateError('no frames');
    final (w, h) = (images.first.width, images.first.height);
    final g = spriteGrid(images.length);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    final paint = ui.Paint()..filterQuality = ui.FilterQuality.none;
    for (final (i, img) in images.indexed) {
      canvas.drawImage(img, ui.Offset(((i % g.cols) * w).toDouble(), ((i ~/ g.cols) * h).toDouble()), paint);
    }
    final sheet = await rec.endRecording().toImage(g.cols * w, g.rows * h);
    final png = await sheet.toByteData(format: ui.ImageByteFormat.png);
    sheet.dispose();
    return png!.buffer.asUint8List();
  } finally {
    for (final i in images) {
      i.dispose();
    }
  }
}
