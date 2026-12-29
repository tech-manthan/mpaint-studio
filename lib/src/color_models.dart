import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// Colour models, harmonies, names and palette files for the colour panel.

/// CIE L*a*b* (D65): lightness 0 to 100, a and b about -128 to 127.
typedef Lab = ({double l, double a, double b});

double _lin(double c) => c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
double _gam(double c) => c <= 0.0031308 ? 12.92 * c : 1.055 * math.pow(c, 1 / 2.4) - 0.055;

const _xn = 0.95047, _yn = 1.0, _zn = 1.08883;

double _f(double t) => t > 216 / 24389 ? math.pow(t, 1 / 3).toDouble() : (24389 / 27 * t + 16) / 116;
double _fi(double t) => t * t * t > 216 / 24389 ? t * t * t : (116 * t - 16) / (24389 / 27);

Lab toLab(Color c) {
  final r = _lin(c.r), g = _lin(c.g), b = _lin(c.b);
  final x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / _xn;
  final y = (0.2126 * r + 0.7152 * g + 0.0722 * b) / _yn;
  final z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / _zn;
  final fx = _f(x), fy = _f(y), fz = _f(z);
  return (l: 116 * fy - 16, a: 500 * (fx - fy), b: 200 * (fy - fz));
}

Color fromLab(Lab lab, {double alpha = 1}) {
  final fy = (lab.l + 16) / 116, fx = fy + lab.a / 500, fz = fy - lab.b / 200;
  final x = _fi(fx) * _xn, y = _fi(fy) * _yn, z = _fi(fz) * _zn;
  double ch(double v) => _gam(v).clamp(0.0, 1.0);
  return Color.from(
    alpha: alpha,
    red: ch(3.2406 * x - 1.5372 * y - 0.4986 * z),
    green: ch(-0.9689 * x + 1.8758 * y + 0.0415 * z),
    blue: ch(0.0557 * x - 0.2040 * y + 1.0570 * z),
  );
}

/// Cyan, magenta, yellow and key (black), each 0 to 1, the simple screen
/// formula (no printer profile).
typedef Cmyk = ({double c, double m, double y, double k});

Cmyk toCmyk(Color col) {
  final k = 1 - [col.r, col.g, col.b].reduce(math.max);
  if (k >= 1) return (c: 0, m: 0, y: 0, k: 1);
  return (c: (1 - col.r - k) / (1 - k), m: (1 - col.g - k) / (1 - k), y: (1 - col.b - k) / (1 - k), k: k);
}

Color fromCmyk(Cmyk v, {double alpha = 1}) => Color.from(
  alpha: alpha,
  red: ((1 - v.c) * (1 - v.k)).clamp(0.0, 1.0),
  green: ((1 - v.m) * (1 - v.k)).clamp(0.0, 1.0),
  blue: ((1 - v.y) * (1 - v.k)).clamp(0.0, 1.0),
);

/// How light a colour looks, 0 (black) to 1 (white): its L* over 100.
double valueOf(Color c) => (toLab(c).l / 100).clamp(0.0, 1.0);

/// Colour harmonies: colours that go together, found by turning the hue.
enum Harmony {
  complementary('Opposite', [180]),
  analogous('Neighbours', [-30, 30]),
  triad('Triad', [120, 240]),
  split('Split opposite', [150, 210]),
  square('Square', [90, 180, 270]),
  shades('Shades', []);

  const Harmony(this.label, this.turns);
  final String label;
  final List<double> turns;

  /// The colours of this harmony around [base], [base] first.
  List<Color> of(Color base) {
    final h = HSVColor.fromColor(base);
    if (this == Harmony.shades) {
      return [
        for (final v in [1.0, 0.8, 0.6, 0.4, 0.25]) h.withValue((h.value * v).clamp(0.0, 1.0)).toColor(),
      ];
    }
    return [base, for (final t in turns) h.withHue((h.hue + t) % 360).toColor()];
  }
}

/// About 140 colour names (the CSS list), for screen readers and people
/// who can't tell some colours apart.
const Map<String, int> _names = {
  'black': 0x000000,
  'navy': 0x000080,
  'dark blue': 0x00008B,
  'blue': 0x0000FF,
  'dark green': 0x006400,
  'green': 0x008000,
  'teal': 0x008080,
  'dark cyan': 0x008B8B,
  'deep sky blue': 0x00BFFF,
  'dark turquoise': 0x00CED1,
  'spring green': 0x00FF7F,
  'lime': 0x00FF00,
  'cyan': 0x00FFFF,
  'midnight blue': 0x191970,
  'dodger blue': 0x1E90FF,
  'light sea green': 0x20B2AA,
  'forest green': 0x228B22,
  'sea green': 0x2E8B57,
  'dark slate grey': 0x2F4F4F,
  'lime green': 0x32CD32,
  'turquoise': 0x40E0D0,
  'royal blue': 0x4169E1,
  'steel blue': 0x4682B4,
  'dark slate blue': 0x483D8B,
  'medium turquoise': 0x48D1CC,
  'indigo': 0x4B0082,
  'dark olive green': 0x556B2F,
  'cadet blue': 0x5F9EA0,
  'cornflower blue': 0x6495ED,
  'dim grey': 0x696969,
  'slate blue': 0x6A5ACD,
  'olive drab': 0x6B8E23,
  'slate grey': 0x708090,
  'medium slate blue': 0x7B68EE,
  'lawn green': 0x7CFC00,
  'aquamarine': 0x7FFFD4,
  'maroon': 0x800000,
  'purple': 0x800080,
  'olive': 0x808000,
  'grey': 0x808080,
  'sky blue': 0x87CEEB,
  'blue violet': 0x8A2BE2,
  'dark red': 0x8B0000,
  'dark magenta': 0x8B008B,
  'saddle brown': 0x8B4513,
  'dark sea green': 0x8FBC8F,
  'light green': 0x90EE90,
  'medium purple': 0x9370DB,
  'dark violet': 0x9400D3,
  'pale green': 0x98FB98,
  'dark orchid': 0x9932CC,
  'yellow green': 0x9ACD32,
  'sienna': 0xA0522D,
  'brown': 0xA52A2A,
  'dark grey': 0xA9A9A9,
  'light blue': 0xADD8E6,
  'green yellow': 0xADFF2F,
  'pale turquoise': 0xAFEEEE,
  'light steel blue': 0xB0C4DE,
  'powder blue': 0xB0E0E6,
  'firebrick': 0xB22222,
  'dark goldenrod': 0xB8860B,
  'medium orchid': 0xBA55D3,
  'rosy brown': 0xBC8F8F,
  'dark khaki': 0xBDB76B,
  'silver': 0xC0C0C0,
  'medium violet red': 0xC71585,
  'indian red': 0xCD5C5C,
  'peru': 0xCD853F,
  'chocolate': 0xD2691E,
  'tan': 0xD2B48C,
  'light grey': 0xD3D3D3,
  'thistle': 0xD8BFD8,
  'orchid': 0xDA70D6,
  'goldenrod': 0xDAA520,
  'pale violet red': 0xDB7093,
  'crimson': 0xDC143C,
  'gainsboro': 0xDCDCDC,
  'plum': 0xDDA0DD,
  'burlywood': 0xDEB887,
  'light cyan': 0xE0FFFF,
  'lavender': 0xE6E6FA,
  'dark salmon': 0xE9967A,
  'violet': 0xEE82EE,
  'pale goldenrod': 0xEEE8AA,
  'light coral': 0xF08080,
  'khaki': 0xF0E68C,
  'alice blue': 0xF0F8FF,
  'honeydew': 0xF0FFF0,
  'azure': 0xF0FFFF,
  'sandy brown': 0xF4A460,
  'wheat': 0xF5DEB3,
  'beige': 0xF5F5DC,
  'white smoke': 0xF5F5F5,
  'mint cream': 0xF5FFFA,
  'ghost white': 0xF8F8FF,
  'salmon': 0xFA8072,
  'antique white': 0xFAEBD7,
  'linen': 0xFAF0E6,
  'old lace': 0xFDF5E6,
  'red': 0xFF0000,
  'magenta': 0xFF00FF,
  'deep pink': 0xFF1493,
  'orange red': 0xFF4500,
  'tomato': 0xFF6347,
  'hot pink': 0xFF69B4,
  'coral': 0xFF7F50,
  'dark orange': 0xFF8C00,
  'light salmon': 0xFFA07A,
  'orange': 0xFFA500,
  'light pink': 0xFFB6C1,
  'pink': 0xFFC0CB,
  'gold': 0xFFD700,
  'peach puff': 0xFFDAB9,
  'navajo white': 0xFFDEAD,
  'moccasin': 0xFFE4B5,
  'bisque': 0xFFE4C4,
  'misty rose': 0xFFE4E1,
  'blanched almond': 0xFFEBCD,
  'papaya whip': 0xFFEFD5,
  'lavender blush': 0xFFF0F5,
  'seashell': 0xFFF5EE,
  'cornsilk': 0xFFF8DC,
  'lemon chiffon': 0xFFFACD,
  'floral white': 0xFFFAF0,
  'snow': 0xFFFAFA,
  'yellow': 0xFFFF00,
  'light yellow': 0xFFFFE0,
  'ivory': 0xFFFFF0,
  'white': 0xFFFFFF,
  'saffron': 0xF4C430,
  'mustard': 0xE1AD01,
};

/// The nearest colour name, judged by how far apart the colours look (Lab).
String colorName(Color c) {
  final lab = toLab(c);
  var best = '', dist = double.infinity;
  for (final MapEntry(:key, :value) in _names.entries) {
    final o = toLab(Color(0xFF000000 | value));
    final d = math.pow(lab.l - o.l, 2) + math.pow(lab.a - o.a, 2) + math.pow(lab.b - o.b, 2);
    if (d < dist) {
      dist = d.toDouble();
      best = key;
    }
  }
  return best;
}

/// A named list of colours read from or written to a palette file.
class PaletteFile {
  const PaletteFile(this.name, this.colors);
  final String name;
  final List<Color> colors;

  /// Picks the [count] main colours of a picture, given as RGBA bytes, by
  /// median cut, so a photo or a painting you like becomes a palette.
  /// Near-identical colours are merged and see-through pixels ignored.
  /// The colours come darkest first. Returns null for a picture with no
  /// solid pixels.
  static PaletteFile? fromPixels(Uint8List rgba, {String name = 'From a picture', int count = 12}) {
    final n = rgba.length ~/ 4;
    if (n == 0) return null;
    final step = math.max(1, n ~/ 60000);
    final px = <int>[];
    for (var i = 0; i < n; i += step) {
      final o = i * 4;
      if (rgba[o + 3] < 128) continue;
      px.add((rgba[o] << 16) | (rgba[o + 1] << 8) | rgba[o + 2]);
    }
    if (px.isEmpty) return null;
    int ch(int v, int c) => (v >> (16 - 8 * c)) & 0xFF;
    // Each box: a slice of px. Split the box with the widest colour range,
    // weighted by how many pixels it holds, at its median.
    final boxes = <List<int>>[px];
    (int, int) range(List<int> box) {
      var best = 0, bestCh = 0;
      for (var c = 0; c < 3; c++) {
        var lo = 255, hi = 0;
        for (final v in box) {
          final x = ch(v, c);
          if (x < lo) lo = x;
          if (x > hi) hi = x;
        }
        if (hi - lo > best) {
          best = hi - lo;
          bestCh = c;
        }
      }
      return (best, bestCh);
    }

    final wanted = (count * 2).clamp(1, 64);
    while (boxes.length < wanted) {
      var pick = -1, score = 0.0, pickCh = 0;
      for (var i = 0; i < boxes.length; i++) {
        if (boxes[i].length < 2) continue;
        final (r, c) = range(boxes[i]);
        final sc = r * math.sqrt(boxes[i].length);
        if (r > 0 && sc > score) {
          score = sc;
          pick = i;
          pickCh = c;
        }
      }
      if (pick < 0) break;
      final box = boxes.removeAt(pick)..sort((x, y) => ch(x, pickCh) - ch(y, pickCh));
      final mid = box.length ~/ 2;
      boxes
        ..add(box.sublist(0, mid))
        ..add(box.sublist(mid));
    }
    final found = <(Color, int)>[];
    for (final box in boxes) {
      if (box.isEmpty) continue;
      var r = 0, g = 0, bl = 0;
      for (final v in box) {
        r += ch(v, 0);
        g += ch(v, 1);
        bl += ch(v, 2);
      }
      found.add((Color.fromARGB(255, r ~/ box.length, g ~/ box.length, bl ~/ box.length), box.length));
    }
    found.sort((x, y) => y.$2 - x.$2);
    final colors = <Color>[];
    final labs = <Lab>[];
    for (final (c, _) in found) {
      final l = toLab(c);
      if (labs.any((o) => math.pow(l.l - o.l, 2) + math.pow(l.a - o.a, 2) + math.pow(l.b - o.b, 2) < 64)) continue;
      colors.add(c);
      labs.add(l);
      if (colors.length >= count) break;
    }
    colors.sort((x, y) => toLab(x).l.compareTo(toLab(y).l));
    return PaletteFile(name, colors);
  }

  /// Reads a GIMP or Krita `.gpl`, Adobe `.ase` or Photoshop `.aco` palette.
  /// Returns null when the bytes are none of these or hold no colours.
  static PaletteFile? read(Uint8List bytes, {String fallbackName = 'Palette'}) {
    if (bytes.length >= 4 && bytes[0] == 0x41 && bytes[1] == 0x53 && bytes[2] == 0x45 && bytes[3] == 0x46) {
      return _readAse(bytes, fallbackName);
    }
    if (bytes.length >= 4 && bytes[0] == 0 && (bytes[1] == 1 || bytes[1] == 2)) return _readAco(bytes, fallbackName);
    final text = utf8.decode(bytes, allowMalformed: true);
    if (text.trimLeft().startsWith('GIMP Palette')) return _readGpl(text, fallbackName);
    return null;
  }

  static PaletteFile? _readGpl(String text, String fallback) {
    var name = fallback;
    final colors = <Color>[];
    for (final line in const LineSplitter().convert(text).skip(1)) {
      final t = line.trim();
      if (t.startsWith('Name:')) {
        name = t.substring(5).trim();
        continue;
      }
      if (t.isEmpty || t.startsWith('#') || t.startsWith('Columns:')) continue;
      final parts = t.split(RegExp(r'\s+'));
      if (parts.length < 3) continue;
      final rgb = parts.take(3).map(int.tryParse).toList();
      if (rgb.any((v) => v == null || v < 0 || v > 255)) continue;
      colors.add(Color.fromARGB(255, rgb[0]!, rgb[1]!, rgb[2]!));
    }
    return colors.isEmpty ? null : PaletteFile(name, colors.take(256).toList());
  }

  static PaletteFile? _readAse(Uint8List b, String fallback) {
    final d = ByteData.sublistView(b);
    if (b.length < 12) return null;
    final count = d.getUint32(8);
    var at = 12;
    String? group;
    final colors = <Color>[];
    for (var i = 0; i < count && at + 6 <= b.length && colors.length < 256; i++) {
      final type = d.getUint16(at), len = d.getUint32(at + 2);
      final start = at + 6, end = start + len;
      if (end > b.length) break;
      if (type == 0xC001 && len >= 2) {
        final n = d.getUint16(start);
        if (start + 2 + n * 2 <= end) {
          group ??= String.fromCharCodes([
            for (var k = 0; k < n; k++) d.getUint16(start + 2 + k * 2),
          ]).replaceAll('\u0000', '');
        }
      } else if (type == 0x0001 && len >= 2) {
        final n = d.getUint16(start);
        var p = start + 2 + n * 2;
        if (p + 4 <= end) {
          final model = String.fromCharCodes(b.sublist(p, p + 4));
          p += 4;
          double f(int k) => p + k * 4 + 4 <= end ? d.getFloat32(p + k * 4) : 0;
          final c = switch (model) {
            'RGB ' => Color.from(alpha: 1, red: f(0).clamp(0, 1), green: f(1).clamp(0, 1), blue: f(2).clamp(0, 1)),
            'CMYK' => fromCmyk((c: f(0), m: f(1), y: f(2), k: f(3))),
            'Gray' => Color.from(alpha: 1, red: f(0).clamp(0, 1), green: f(0).clamp(0, 1), blue: f(0).clamp(0, 1)),
            'LAB ' => fromLab((l: f(0) * 100, a: f(1), b: f(2))),
            _ => null,
          };
          if (c != null) colors.add(c);
        }
      }
      at = end;
    }
    return colors.isEmpty ? null : PaletteFile(group?.isNotEmpty == true ? group! : fallback, colors);
  }

  static PaletteFile? _readAco(Uint8List b, String fallback) {
    final d = ByteData.sublistView(b);
    final count = d.getUint16(2);
    final colors = <Color>[];
    for (var i = 0; i < count && 4 + i * 10 + 10 <= b.length && colors.length < 256; i++) {
      final p = 4 + i * 10;
      final space = d.getUint16(p);
      double w(int k) => d.getUint16(p + 2 + k * 2) / 65535;
      final c = switch (space) {
        0 => Color.from(alpha: 1, red: w(0), green: w(1), blue: w(2)),
        1 => HSVColor.fromAHSV(1, w(0) * 360, w(1), w(2)).toColor(),
        2 => fromCmyk((c: 1 - w(0), m: 1 - w(1), y: 1 - w(2), k: 1 - w(3))),
        8 => Color.from(
          alpha: 1,
          red: d.getUint16(p + 2) / 10000,
          green: d.getUint16(p + 2) / 10000,
          blue: d.getUint16(p + 2) / 10000,
        ),
        _ => null,
      };
      if (c != null) colors.add(c);
    }
    return colors.isEmpty ? null : PaletteFile(fallback, colors);
  }

  int _byte(double v) => (v * 255).round().clamp(0, 255);

  /// A GIMP palette, which Krita, Inkscape, Aseprite and many others open.
  String toGpl() {
    final out = StringBuffer('GIMP Palette\nName: ${name.replaceAll('\n', ' ')}\nColumns: 8\n#\n');
    for (final c in colors) {
      final h = (c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
      out.writeln(
        '${_byte(c.r).toString().padLeft(3)} ${_byte(c.g).toString().padLeft(3)} ${_byte(c.b).toString().padLeft(3)}\t#$h',
      );
    }
    return out.toString();
  }

  /// An Adobe Swatch Exchange file, which Photoshop, Illustrator and
  /// Procreate open.
  Uint8List toAse() {
    final out = BytesBuilder();
    void u16(int v) => out.add([v >> 8 & 0xFF, v & 0xFF]);
    void u32(int v) => out.add([v >> 24 & 0xFF, v >> 16 & 0xFF, v >> 8 & 0xFF, v & 0xFF]);
    void f32(double v) => out.add(Uint8List(4)..buffer.asByteData().setFloat32(0, v));
    List<int> str(String s) {
      final b = BytesBuilder();
      final units = [...s.codeUnits, 0];
      b.add([units.length >> 8 & 0xFF, units.length & 0xFF]);
      for (final u in units) {
        b.add([u >> 8 & 0xFF, u & 0xFF]);
      }
      return b.toBytes();
    }

    out.add('ASEF'.codeUnits);
    u16(1);
    u16(0);
    u32(colors.length + 2);
    final g = str(name);
    u16(0xC001);
    u32(g.length);
    out.add(g);
    for (final (i, c) in colors.indexed) {
      final n = str('#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')} ${i + 1}');
      u16(0x0001);
      u32(n.length + 4 + 12 + 2);
      out.add(n);
      out.add('RGB '.codeUnits);
      f32(c.r);
      f32(c.g);
      f32(c.b);
      u16(2);
    }
    u16(0xC002);
    u32(0);
    return out.toBytes();
  }
}
