import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/preset_previews.dart';
import 'package:mpaint_studio/src/toolbars.dart';

void main() {
  test('every brush has a preview picture and a description', () {
    for (final p in BrushPreset.values) {
      expect(File(presetPreview(p)).existsSync(), isTrue, reason: presetPreview(p));
      expect(presetDescriptions[p.name], isNotNull, reason: p.name);
    }
  });
}
