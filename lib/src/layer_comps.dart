import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// One layer as a comp remembers it.
class CompLayer {
  const CompLayer({required this.name, required this.visible, required this.opacity, required this.blend});
  final String name;
  final bool visible;
  final double opacity;
  final MPaintBlendMode blend;

  Map<String, Object> toJson() => {'name': name, 'visible': visible, 'opacity': opacity, 'blend': blend.name};

  static CompLayer? fromJson(Object? j) {
    if (j is! Map) return null;
    final name = j['name'], visible = j['visible'], opacity = j['opacity'];
    if (name is! String || visible is! bool || opacity is! num) return null;
    final blend = MPaintBlendMode.values.where((b) => b.name == j['blend']).firstOrNull ?? MPaintBlendMode.normal;
    return CompLayer(name: name, visible: visible, opacity: opacity.toDouble().clamp(0, 1), blend: blend);
  }
}

/// A layer comp: a named version of the drawing, saved as which layers show,
/// at what opacity and blend. Switching between comps changes only those.
class LayerComp {
  const LayerComp(this.name, this.layers);
  final String name;

  /// Bottom layer first.
  final List<CompLayer> layers;

  /// The layers as they are now.
  factory LayerComp.of(String name, List<MPaintLayer> layers) => LayerComp(name, [
    for (final l in layers) CompLayer(name: l.name, visible: l.visible, opacity: l.opacity, blend: l.blend),
  ]);

  Map<String, Object> toJson() => {
    'name': name,
    'layers': [for (final l in layers) l.toJson()],
  };

  static LayerComp? fromJson(Object? j) {
    if (j is! Map) return null;
    final name = j['name'], layers = j['layers'];
    if (name is! String || layers is! List) return null;
    return LayerComp(name, [for (final l in layers.take(1000)) ?CompLayer.fromJson(l)]);
  }

  /// What each of [now] should become, by layer id. Layers are matched by
  /// name first (in order, so two layers called "Ink" match the comp's two),
  /// then by place for any left. Layers the comp doesn't know stay as they
  /// are.
  Map<int, CompLayer> matchTo(List<MPaintLayer> now) {
    final out = <int, CompLayer>{};
    final used = <int>{};
    for (final l in now) {
      for (var i = 0; i < layers.length; i++) {
        if (!used.contains(i) && layers[i].name == l.name) {
          used.add(i);
          out[l.id] = layers[i];
          break;
        }
      }
    }
    for (var i = 0; i < now.length; i++) {
      final l = now[i];
      if (out.containsKey(l.id) || i >= layers.length || used.contains(i)) continue;
      used.add(i);
      out[l.id] = layers[i];
    }
    return out;
  }

  /// Applies the comp to [canvas]: one undo step per changed layer.
  void applyTo(MPaintCanvas canvas, List<MPaintLayer> now) {
    final match = matchTo(now);
    for (final l in now) {
      final c = match[l.id];
      if (c == null) continue;
      if (c.visible != l.visible || (c.opacity - l.opacity).abs() > 1e-3 || c.blend != l.blend) {
        canvas.setLayerProps(l.id, opacity: c.opacity, visible: c.visible, blend: c.blend);
      }
    }
  }
}

/// The app's notes kept with a drawing. Keys it doesn't know are kept, so a
/// newer app's notes survive an older app.
class DrawingNotes {
  DrawingNotes._(this._json);

  factory DrawingNotes.parse(String text) {
    if (text.trim().isEmpty) return DrawingNotes._({});
    try {
      final j = jsonDecode(text);
      if (j is Map<String, Object?>) return DrawingNotes._(Map.of(j));
    } on FormatException {
      // Notes from something else: start fresh.
    }
    return DrawingNotes._({});
  }

  final Map<String, Object?> _json;

  List<LayerComp> get comps {
    final c = _json['comps'];
    return c is List ? [for (final x in c.take(200)) ?LayerComp.fromJson(x)] : const [];
  }

  set comps(List<LayerComp> v) => _json['comps'] = [for (final c in v) c.toJson()];

  /// Any other note, by key.
  Object? operator [](String key) => _json[key];
  void operator []=(String key, Object? value) => _json[key] = value;

  String encode() => jsonEncode(_json);
}

/// Lists the layer comps: switch to one, save the layers as a new one,
/// update, rename or delete.
class LayerCompsSheet extends StatelessWidget {
  const LayerCompsSheet({
    super.key,
    required this.comps,
    required this.onApply,
    required this.onAdd,
    required this.onUpdate,
    required this.onRename,
    required this.onDelete,
    this.onClose,
  });
  final List<LayerComp> comps;
  final ValueChanged<int> onApply, onUpdate, onRename, onDelete;
  final VoidCallback onAdd;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(tr('Layer comps'), onClose: onClose),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            tr('Save which layers show, then switch between versions of the drawing in one tap.'),
            style: TextStyle(fontSize: 13, color: c.text2),
          ),
        ),
        for (var i = 0; i < comps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(alignment: Alignment.centerLeft, foregroundColor: c.text),
                    onPressed: () => onApply(i),
                    child: Text(comps[i].name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                ToolButton(
                  size: 40,
                  icon: 'check',
                  label: tr('Save the layers as they are now into this comp'),
                  onPressed: () => onUpdate(i),
                ),
                ToolButton(size: 40, icon: 'pencil', label: tr('Rename'), onPressed: () => onRename(i)),
                ToolButton(size: 40, icon: 'close', label: tr('Delete this comp'), onPressed: () => onDelete(i)),
              ],
            ),
          ),
        const SizedBox(height: 6),
        StudioButton(tr('Save the layers as a new comp'), kind: StudioButtonKind.soft, icon: 'plus', onPressed: onAdd),
      ],
    );
  }
}
