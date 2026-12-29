import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mpaint/mpaint.dart';
import 'package:mpaint_studio/src/preset_previews.dart';
import 'package:mpaint_studio/src/settings.dart';
import 'package:mpaint_studio/src/toolbars.dart';

void main() {
  test('every brush has a preview picture and a description', () {
    for (final p in BrushPreset.values) {
      expect(File(presetPreview(p)).existsSync(), isTrue, reason: presetPreview(p));
      expect(presetDescriptions[p.name], isNotNull, reason: p.name);
    }
  });

  test('watercolour and wash paint wet out of the box; any brush can', () {
    final s = AppSettings.memory();
    expect(s.wetFor('watercolour'), 0.8);
    expect(s.wetFor('wash'), 0.9);
    expect(s.wetFor('ink'), isNull);
    s.setWet('ink', 0.5);
    s.setWet('watercolour', null);
    expect(s.wetFor('ink'), 0.5);
    expect(s.wetFor('watercolour'), isNull);
    expect(s.toJson()['wet'], {'wash': 0.9, 'ink': 0.5});
    for (final p in BrushPreset.values) {
      final name = p.name.toLowerCase();
      if (AppSettings.defaultWet.containsKey(name)) expect(p.category, BrushCategory.painting);
    }
  });
}
