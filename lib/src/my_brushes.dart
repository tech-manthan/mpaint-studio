import 'dart:convert';

import 'package:mpaint/mpaint.dart';

/// A brush the person saved or imported: one of the built-in brushes with
/// their own values and name.
class MyBrush {
  const MyBrush(this.name, this.preset, this.settings, {this.tip});
  final String name;

  /// A picture tip, or null for the preset's round tip.
  final MPaintBrushTip? tip;

  /// The built-in brush it starts from, which sets its tip and preview.
  final BrushPreset preset;
  final BrushSettings settings;

  Map<String, Object> toJson() => {
    'name': name,
    'base': preset.name,
    'settings': settings.toJson(),
    if (tip != null) 'tip': tip!.toJson(),
  };

  static MyBrush? fromJson(Object? j) {
    if (j is! Map) return null;
    final name = j['name'], base = j['base'], settings = j['settings'];
    if (name is! String || settings is! Map) return null;
    final preset = BrushPreset.values.where((p) => p.name == base).firstOrNull ?? BrushPreset.pencil;
    final clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    return MyBrush(
      clean.isEmpty ? 'Brush' : (clean.length > 40 ? clean.substring(0, 40) : clean),
      preset,
      BrushSettings.fromJson(settings.cast<String, Object?>()),
      tip: MPaintBrushTip.fromJson(j['tip']),
    );
  }
}

/// The `.mpbrush` file: a small JSON list of brushes that another copy of
/// MPaint Studio can import.
abstract final class MyBrushFile {
  static String encode(List<MyBrush> brushes) => const JsonEncoder.withIndent('  ').convert({
    'format': 'mpaint-brushes',
    'version': 1,
    'brushes': [for (final b in brushes) b.toJson()],
  });

  /// The brushes in [text], or null when it isn't a brush file.
  static List<MyBrush>? decode(String text) {
    try {
      final j = jsonDecode(text);
      if (j is! Map || j['format'] != 'mpaint-brushes' || j['brushes'] is! List) return null;
      return [for (final b in (j['brushes'] as List).take(200)) ?MyBrush.fromJson(b)];
    } on FormatException {
      return null;
    }
  }
}
