import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint_studio/src/color_models.dart';
import 'package:mpaint_studio/src/view_check.dart';

void main() {
  const colors = [Color(0xFFC8102E), Color(0xFF1E90FF), Color(0xFF2E8B57), Color(0xFFFFFFFF), Color(0xFF000000)];

  test('Lab and CMYK round trip', () {
    for (final c in colors) {
      final back = fromLab(toLab(c));
      expect((back.r - c.r).abs(), lessThan(0.01), reason: '$c lab');
      expect((back.g - c.g).abs(), lessThan(0.01));
      expect((back.b - c.b).abs(), lessThan(0.01));
      final k = fromCmyk(toCmyk(c));
      expect((k.r - c.r).abs(), lessThan(0.01), reason: '$c cmyk');
    }
    expect(toLab(const Color(0xFFFFFFFF)).l, closeTo(100, 0.5));
    expect(valueOf(const Color(0xFF000000)), 0);
  });

  test('harmonies turn the hue', () {
    final red = const Color(0xFFFF0000);
    final opp = Harmony.complementary.of(red);
    expect(opp, hasLength(2));
    expect(HSVColor.fromColor(opp[1]).hue, closeTo(180, 1));
    expect(Harmony.triad.of(red), hasLength(3));
    expect(Harmony.square.of(red), hasLength(4));
    expect(Harmony.shades.of(red), hasLength(5));
  });

  test('colour names', () {
    expect(colorName(const Color(0xFFFF0000)), 'red');
    expect(colorName(const Color(0xFF010101)), 'black');
    expect(colorName(const Color(0xFF1E8FFE)), 'dodger blue');
  });

  test('palettes write and read back as ASE and GPL', () {
    final pal = PaletteFile('Sunset', colors);
    final ase = PaletteFile.read(pal.toAse())!;
    expect(ase.name, 'Sunset');
    expect(ase.colors.map((c) => c.toARGB32()), colors.map((c) => c.toARGB32()));
    final gpl = PaletteFile.read(Uint8List.fromList(pal.toGpl().codeUnits))!;
    expect(gpl.name, 'Sunset');
    expect(gpl.colors.map((c) => c.toARGB32()), colors.map((c) => c.toARGB32()));
    expect(PaletteFile.read(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test('reads a Photoshop ACO palette', () {
    // Version 1, two RGB colours: red and blue.
    final b = ByteData(4 + 20);
    b.setUint16(0, 1);
    b.setUint16(2, 2);
    for (final (i, rgb) in [
      [65535, 0, 0],
      [0, 0, 65535],
    ].indexed) {
      final p = 4 + i * 10;
      b.setUint16(p, 0);
      for (var k = 0; k < 3; k++) {
        b.setUint16(p + 2 + k * 2, rgb[k]);
      }
    }
    final pal = PaletteFile.read(b.buffer.asUint8List(), fallbackName: 'swatches')!;
    expect(pal.colors.map((c) => c.toARGB32()), [0xFFFF0000, 0xFF0000FF]);
    expect(pal.name, 'swatches');
  });

  test('colour checks: grey keeps lightness, colour-blind views merge red and green', () {
    expect(ViewCheck.none.apply(const Color(0xFFFF0000)), const Color(0xFFFF0000));
    final g = ViewCheck.grey.apply(const Color(0xFF00FF00));
    expect(g.r, closeTo(0.7152, 1e-3));
    expect(g.r, g.g);
    final red = ViewCheck.deutan.apply(const Color(0xFFCC3333));
    final green = ViewCheck.deutan.apply(const Color(0xFF55AA22));
    // Strong red and green get much closer to each other.
    double gap(Color a, Color b) => (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();
    expect(gap(red, green), lessThan(gap(const Color(0xFFCC3333), const Color(0xFF55AA22)) / 2));
    for (final v in ViewCheck.values.skip(1)) {
      expect(v.matrix, hasLength(20));
      // White stays about white.
      final w = v.apply(const Color(0xFFFFFFFF));
      expect(w.r + w.g + w.b, greaterThan(2.9));
    }
  });

  test('a palette from a picture finds its main colours, darkest first', () {
    // Half red, a quarter navy, a quarter cream, with a see-through strip.
    const w = 64, h = 64;
    final px = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final o = (y * w + x) * 4;
        final (r, g, b, a) = y < 4
            ? (0, 255, 0, 0)
            : x < 32
            ? (200 + (x % 3), 30, 40, 255)
            : y < 34
            ? (20, 30, 90, 255)
            : (240, 230, 200, 255);
        px.setAll(o, [r, g, b, a]);
      }
    }
    final pal = PaletteFile.fromPixels(px, count: 6)!;
    expect(pal.colors.length, 3, reason: 'near-identical reds merge');
    expect(pal.colors.first.b * 255, closeTo(90, 3), reason: 'navy is darkest');
    expect(pal.colors.last.r * 255, closeTo(240, 3), reason: 'cream is lightest');
    expect(pal.colors.any((c) => (c.g * 255).round() == 255), isFalse, reason: 'see-through pixels ignored');
    expect(PaletteFile.fromPixels(Uint8List(16)), isNull);
  });
}
