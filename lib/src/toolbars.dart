import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

/// The tools along the top: brushes, eraser, smudge, selection, move and
/// fill, then undo, redo, layers and the menu.
class StudioToolBar extends StatelessWidget {
  const StudioToolBar({
    super.key,
    this.twoRows = false,
    required this.preset,
    required this.eraser,
    required this.smudge,
    required this.fill,
    required this.onFill,
    required this.transforming,
    required this.onTransform,
    required this.selecting,
    required this.onSelect,
    this.canUndoAnyway = false,
    required this.onPreset,
    required this.onEraser,
    required this.onSmudge,
    required this.canUndo,
    required this.canRedo,
    required this.onUndo,
    required this.onRedo,
    required this.onLayers,
    required this.onMenu,
    required this.penOnly,
    required this.showStats,
  });

  /// Brushes and actions on one row, the other tools on a second (portrait).
  final bool twoRows;
  final BrushPreset preset;
  final bool eraser, smudge, fill, transforming, selecting, canUndoAnyway;
  final ValueChanged<BrushPreset> onPreset;
  final VoidCallback onEraser, onSmudge, onFill, onTransform, onSelect;
  final bool canUndo, canRedo, penOnly, showStats;
  final VoidCallback onUndo, onRedo, onLayers;
  final ValueChanged<String> onMenu;

  static const _icons = {
    BrushPreset.pencil: Icons.edit_outlined,
    BrushPreset.ink: Icons.brush_outlined,
    BrushPreset.airbrush: Icons.blur_on,
    BrushPreset.charcoal: Icons.gesture,
  };

  Widget _pill(List<Widget> children) => Material(
    color: Colors.black.withValues(alpha: 0.55),
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(visualDensity: twoRows ? VisualDensity.compact : VisualDensity.standard),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    ),
  );

  List<Widget> _brushes() => [
    for (final p in BrushPreset.values)
      IconButton(
        tooltip: p == preset && !eraser && !smudge && !fill ? '${p.name}: tap again for settings' : p.name,
        isSelected: !eraser && !smudge && !fill && !selecting && p == preset,
        onPressed: () => onPreset(p),
        icon: Icon(_icons[p]),
      ),
  ];

  List<Widget> _tools() => [
    IconButton(tooltip: 'Eraser', isSelected: eraser, onPressed: onEraser, icon: const Icon(Icons.auto_fix_normal)),
    IconButton(tooltip: 'Smudge', isSelected: smudge, onPressed: onSmudge, icon: const Icon(Icons.back_hand_outlined)),
    IconButton(
      tooltip: 'Select with a lasso',
      isSelected: selecting,
      onPressed: onSelect,
      icon: const Icon(Icons.highlight_alt),
    ),
    IconButton(
      tooltip: 'Move, turn or resize the layer or selection',
      isSelected: transforming,
      onPressed: onTransform,
      icon: const Icon(Icons.open_with),
    ),
    IconButton(tooltip: 'Fill', isSelected: fill, onPressed: onFill, icon: const Icon(Icons.format_color_fill)),
  ];

  Widget _layersButton() => IconButton(tooltip: 'Layers', onPressed: onLayers, icon: const Icon(Icons.layers_outlined));

  List<Widget> _actions() => [
    IconButton(tooltip: 'Undo', onPressed: canUndo || canUndoAnyway ? onUndo : null, icon: const Icon(Icons.undo)),
    IconButton(tooltip: 'Redo', onPressed: canRedo ? onRedo : null, icon: const Icon(Icons.redo)),
    if (!twoRows) _layersButton(),
    PopupMenuButton<String>(
      onSelected: onMenu,
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'fit', child: Text('Fit canvas')),
        CheckedPopupMenuItem(value: 'pen', checked: penOnly, child: const Text('Draw with pen only')),
        CheckedPopupMenuItem(value: 'stats', checked: showStats, child: const Text('Show timing')),
        const PopupMenuItem(value: 'clear', child: Text('Clear layer')),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'new', child: Text('New drawing')),
        const PopupMenuItem(value: 'drawings', child: Text('My drawings')),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'png', child: Text('Share as PNG')),
        const PopupMenuItem(value: 'png-clear', child: Text('Share as PNG, no background')),
        const PopupMenuItem(value: 'jpg', child: Text('Share as JPEG')),
        const PopupMenuItem(value: 'ora', child: Text('Share with layers (OpenRaster)')),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    if (twoRows) {
      // Narrow phones: every tool in view, no sideways scrolling.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [_pill(_brushes()), const Spacer(), _pill(_actions())]),
          const SizedBox(height: 6),
          Row(
            children: [
              _pill(_tools()),
              const Spacer(),
              _pill([_layersButton()]),
            ],
          ),
        ],
      );
    }
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Row(
          children: [
            // Wide screens: the tools scroll sideways if they must; undo,
            // redo, layers and the menu always stay in view.
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [..._brushes(), ..._tools()]),
              ),
            ),
            ..._actions(),
          ],
        ),
      ),
    );
  }
}

/// What can be done with a selection, and how a new lasso combines.
class SelectionBar extends StatelessWidget {
  const SelectionBar({
    super.key,
    required this.selecting,
    required this.mode,
    required this.hasSelection,
    required this.onMode,
    required this.onAll,
    required this.onInvert,
    required this.onClear,
    required this.onDeselect,
    required this.onDone,
  });

  final bool selecting, hasSelection;
  final SelectMode mode;
  final ValueChanged<SelectMode> onMode;
  final VoidCallback onAll, onInvert, onClear, onDeselect, onDone;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.black.withValues(alpha: 0.75),
    borderRadius: BorderRadius.circular(24),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: IconButtonTheme(
          data: IconButtonThemeData(style: IconButton.styleFrom(visualDensity: VisualDensity.compact)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selecting) ...[
                for (final (m, icon, tip) in [
                  (SelectMode.replace, Icons.crop_square, 'New selection'),
                  (SelectMode.add, Icons.add_box_outlined, 'Add to the selection'),
                  (SelectMode.subtract, Icons.indeterminate_check_box_outlined, 'Take away from the selection'),
                ])
                  IconButton(tooltip: tip, isSelected: mode == m, onPressed: () => onMode(m), icon: Icon(icon)),
                IconButton(tooltip: 'Select all', onPressed: onAll, icon: const Icon(Icons.select_all)),
              ],
              if (hasSelection) ...[
                IconButton(tooltip: 'Invert', onPressed: onInvert, icon: const Icon(Icons.flip)),
                IconButton(
                  tooltip: 'Clear what is selected',
                  onPressed: onClear,
                  icon: const Icon(Icons.delete_outline),
                ),
                IconButton(tooltip: 'Deselect', onPressed: onDeselect, icon: const Icon(Icons.deselect)),
              ],
              if (selecting)
                IconButton.filled(tooltip: 'Done selecting', onPressed: onDone, icon: const Icon(Icons.check)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The colour swatches and the + that opens the full picker.
class ColorPalette extends StatelessWidget {
  const ColorPalette({
    super.key,
    required this.colors,
    required this.selected,
    required this.onPick,
    required this.onMore,
    this.vertical = false,
  });
  final bool vertical;
  final List<Color> colors;
  final Color selected;
  final ValueChanged<Color> onPick;

  /// Opens the full colour picker.
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Every swatch and the + on one row (or column), shrunk to fit.
      const gap = 8.0;
      final room = (vertical ? box.maxHeight : box.maxWidth) - 20;
      final n = colors.length + 1;
      final side = room.isFinite ? ((room - gap * (n - 1)) / n).clamp(20.0, 32.0) : 32.0;
      return _build(side, gap);
    },
  );

  Widget _build(double side, double gap) => Center(
    child: Material(
      color: Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Flex(
          direction: vertical ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: [
            for (final c in colors)
              GestureDetector(
                onTap: () => onPick(c),
                child: Container(
                  width: side,
                  height: side,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: c == selected ? Colors.white : Colors.white24,
                      width: c == selected ? 3 : 1,
                    ),
                  ),
                ),
              ),
            // Any other colour: shows the current one if it isn't above.
            Tooltip(
              message: 'More colours',
              child: GestureDetector(
                onTap: onMore,
                child: Container(
                  width: side,
                  height: side,
                  decoration: BoxDecoration(
                    color: colors.contains(selected) ? null : selected,
                    gradient: colors.contains(selected)
                        ? const SweepGradient(
                            colors: [
                              Colors.red,
                              Colors.yellow,
                              Colors.green,
                              Colors.cyan,
                              Colors.blue,
                              Colors.purple,
                              Colors.red,
                            ],
                          )
                        : null,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.contains(selected) ? Colors.white24 : Colors.white,
                      width: colors.contains(selected) ? 1 : 3,
                    ),
                  ),
                  child: Icon(Icons.add, size: side * 0.56, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
