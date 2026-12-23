import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

/// A small layer list, top layer first: select, show or hide, change opacity
/// and blend mode, add, move and delete. Every change is undoable.
class LayersPanel extends StatelessWidget {
  const LayersPanel({
    super.key,
    required this.canvas,
    required this.layers,
    required this.selected,
    required this.onSelect,
    this.onRename,
  });

  final MPaintCanvas canvas;
  final List<MPaintLayer> layers;
  final int? selected;
  final ValueChanged<int> onSelect;

  /// Called with a layer's id and new name after the person renames it.
  final void Function(int id, String name)? onRename;

  Future<void> _rename(BuildContext context, MPaintLayer layer) async {
    final controller = TextEditingController(text: layer.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename layer'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 100,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Rename')),
        ],
      ),
    );
    controller.dispose();
    final trimmed = name?.trim() ?? '';
    if (trimmed.isNotEmpty) onRename?.call(layer.id, trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final top = layers.reversed.toList();
    final current = layers.where((l) => l.id == selected).firstOrNull;
    return Material(
      color: Colors.black.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 260,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Text('Layers', style: TextStyle(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Add layer',
                    icon: const Icon(Icons.add),
                    onPressed: () {
                      final index = current == null ? layers.length : layers.indexOf(current) + 1;
                      onSelect(canvas.addLayer(index: index));
                    },
                  ),
                ],
              ),
              for (final (i, l) in top.indexed)
                ListTile(
                  dense: true,
                  selected: l.id == selected,
                  onTap: () => onSelect(l.id),
                  onLongPress: onRename == null ? null : () => _rename(context, l),
                  title: Text(l.name.isEmpty ? 'Layer ${layers.length - i}' : l.name, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${(l.opacity * 100).round()}% · ${l.blend.name}'),
                  leading: IconButton(
                    icon: Icon(l.visible ? Icons.visibility : Icons.visibility_off),
                    onPressed: () =>
                        canvas.setLayerProps(l.id, opacity: l.opacity, visible: !l.visible, blend: l.blend),
                  ),
                ),
              if (current != null) ...[
                const Divider(),
                Row(
                  children: [
                    const Text('Opacity'),
                    Expanded(
                      child: Slider(
                        value: current.opacity,
                        onChanged: (v) => canvas.setLayerProps(
                          current.id,
                          opacity: v,
                          visible: current.visible,
                          blend: current.blend,
                          record: false,
                        ),
                        onChangeEnd: (_) => canvas.recordLayerProps(current.id, current),
                      ),
                    ),
                  ],
                ),
                DropdownButton<MPaintBlendMode>(
                  value: current.blend,
                  isExpanded: true,
                  items: [for (final m in MPaintBlendMode.values) DropdownMenuItem(value: m, child: Text(m.name))],
                  onChanged: (m) {
                    if (m != null) {
                      canvas.setLayerProps(current.id, opacity: current.opacity, visible: current.visible, blend: m);
                    }
                  },
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      tooltip: 'Move up',
                      icon: const Icon(Icons.arrow_upward),
                      onPressed: () => canvas.moveLayer(current.id, layers.indexOf(current) + 1),
                    ),
                    IconButton(
                      tooltip: 'Move down',
                      icon: const Icon(Icons.arrow_downward),
                      onPressed: () => canvas.moveLayer(current.id, (layers.indexOf(current) - 1).clamp(0, 1 << 20)),
                    ),
                    IconButton(
                      tooltip: 'Delete layer',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: layers.length > 1 ? () => canvas.removeLayer(current.id) : null,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
