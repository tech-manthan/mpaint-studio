import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'layers_panel.dart';
import 'stats_overlay.dart';

/// The drawing screen: canvas, brushes, colours, eraser, undo and layers.
class StudioPage extends StatefulWidget {
  const StudioPage({super.key});

  @override
  State<StudioPage> createState() => _StudioPageState();
}

class _StudioPageState extends State<StudioPage> {
  MPaintEngine? _engine;
  MPaintCanvas? _canvas;
  String? _error;
  final _viewKey = GlobalKey<MPaintCanvasViewState>();

  BrushPreset _preset = BrushPreset.pencil;
  final Map<BrushPreset, double> _sizes = {for (final p in BrushPreset.values) p: BrushSettings.preset(p).radius};
  Color _color = const Color(0xFF1D1D21);
  bool _eraser = false;
  bool _penOnly = false;
  bool _showStats = true;
  bool _showLayers = false;
  int? _layer;
  List<MPaintLayer> _layers = const [];
  int _layersRevision = -1;
  MPaintStats? _stats;
  Timer? _poll;

  static const palette = [
    Color(0xFF1D1D21),
    Color(0xFF6B6B70),
    Color(0xFFFFFFFF),
    Color(0xFFD62839),
    Color(0xFFF4A259),
    Color(0xFFF6D743),
    Color(0xFF2A9D5C),
    Color(0xFF1E6FD9),
    Color(0xFF7B4FD6),
  ];

  @override
  void initState() {
    super.initState();
    try {
      final engine = MPaintEngine.init();
      final canvas = engine.newCanvas(width: 2048, height: 2048, background: const Color(0xFFFBF8F1));
      _engine = engine;
      _canvas = canvas;
      _applyBrush();
      canvas.color = _color;
      _refreshLayers();
      _layer = _layers.isEmpty ? null : _layers.first.id;
      _poll = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    } on Object catch (e) {
      _error = e.toString();
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _canvas?.dispose();
    _engine?.dispose();
    super.dispose();
  }

  void _tick() {
    final c = _canvas;
    if (c == null || !mounted) return;
    final s = c.stats;
    setState(() => _stats = s);
    if (s.layersRevision != _layersRevision) {
      _layersRevision = s.layersRevision;
      _refreshLayers();
    }
  }

  void _refreshLayers() {
    final c = _canvas;
    if (c == null) return;
    final layers = c.layers;
    setState(() {
      _layers = layers;
      if (_layer == null || !layers.any((l) => l.id == _layer)) {
        _layer = layers.isEmpty ? null : layers.last.id;
      }
    });
  }

  void _applyBrush() {
    final size = _sizes[_preset] ?? 4;
    _canvas?.setBrush(BrushSettings.preset(_preset).copyWith(radius: size));
  }

  void _pickPreset(BrushPreset p) {
    setState(() {
      _preset = p;
      _eraser = false;
    });
    _applyBrush();
  }

  @override
  Widget build(BuildContext context) {
    final canvas = _canvas;
    if (canvas == null) {
      return Scaffold(
        body: Center(
          child: Padding(padding: const EdgeInsets.all(24), child: Text('MPaint could not start.\n${_error ?? ''}')),
        ),
      );
    }
    final pad = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    // In landscape the colours go down the right side, to leave the most
    // height for the canvas.
    final wide = size.width > size.height;
    // Keep the fitted canvas clear of the toolbars, so strokes can start
    // anywhere on it.
    final fitPadding = EdgeInsets.fromLTRB(
      pad.left + 64,
      pad.top + 64,
      pad.right + (wide ? 64 : 12),
      pad.bottom + (wide ? 12 : 64),
    );
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: MPaintCanvasView(
              key: _viewKey,
              canvas: canvas,
              layer: _layer,
              penOnly: _penOnly,
              eraser: _eraser,
              deskColor: const Color(0xFF26262B),
              fitPadding: fitPadding,
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            top: pad.top + 8,
            child: _TopBar(
              preset: _preset,
              eraser: _eraser,
              onPreset: _pickPreset,
              onEraser: () => setState(() => _eraser = !_eraser),
              canUndo: _stats?.canUndo ?? false,
              canRedo: _stats?.canRedo ?? false,
              onUndo: canvas.undo,
              onRedo: canvas.redo,
              onLayers: () => setState(() => _showLayers = !_showLayers),
              onMenu: (v) => setState(() {
                switch (v) {
                  case 'fit':
                    _viewKey.currentState?.fit();
                  case 'pen':
                    _penOnly = !_penOnly;
                  case 'stats':
                    _showStats = !_showStats;
                  case 'clear':
                    if (_layer != null) canvas.clearLayer(_layer);
                }
              }),
              penOnly: _penOnly,
              showStats: _showStats,
            ),
          ),
          Positioned(
            left: pad.left + 12,
            top: pad.top + 76,
            bottom: pad.bottom + (wide ? 12 : 90),
            child: _SizeSlider(
              value: _sizes[_preset] ?? 4,
              max: _preset == BrushPreset.airbrush ? 300 : 80,
              onChanged: (v) {
                setState(() => _sizes[_preset] = v);
                _applyBrush();
              },
            ),
          ),
          Positioned(
            left: wide ? null : 12,
            right: pad.right + 12,
            top: wide ? pad.top + 76 : null,
            bottom: pad.bottom + 12,
            child: _Palette(
              vertical: wide,
              colors: palette,
              selected: _color,
              onPick: (c) {
                setState(() {
                  _color = c;
                  _eraser = false;
                });
                canvas.color = c;
              },
            ),
          ),
          if (_showLayers)
            Positioned(
              right: 12,
              top: pad.top + 76,
              child: LayersPanel(
                canvas: canvas,
                layers: _layers,
                selected: _layer,
                onSelect: (id) => setState(() => _layer = id),
              ),
            ),
          if (_showStats && _stats != null)
            Positioned(
              right: pad.right + (wide ? 64 : 12),
              bottom: pad.bottom + (wide ? 12 : 80),
              child: StatsOverlay(stats: _stats!, adapter: _engine?.adapterName ?? ''),
            ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.preset,
    required this.eraser,
    required this.onPreset,
    required this.onEraser,
    required this.canUndo,
    required this.canRedo,
    required this.onUndo,
    required this.onRedo,
    required this.onLayers,
    required this.onMenu,
    required this.penOnly,
    required this.showStats,
  });

  final BrushPreset preset;
  final bool eraser;
  final ValueChanged<BrushPreset> onPreset;
  final VoidCallback onEraser;
  final bool canUndo, canRedo, penOnly, showStats;
  final VoidCallback onUndo, onRedo, onLayers;
  final ValueChanged<String> onMenu;

  static const _icons = {
    BrushPreset.pencil: Icons.edit_outlined,
    BrushPreset.ink: Icons.brush_outlined,
    BrushPreset.airbrush: Icons.blur_on,
  };

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.black.withValues(alpha: 0.55),
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Row(
        children: [
          for (final p in BrushPreset.values)
            IconButton(
              tooltip: p.name,
              isSelected: !eraser && p == preset,
              onPressed: () => onPreset(p),
              icon: Icon(_icons[p]),
            ),
          IconButton(
            tooltip: 'Eraser',
            isSelected: eraser,
            onPressed: onEraser,
            icon: const Icon(Icons.auto_fix_normal),
          ),
          const Spacer(),
          IconButton(tooltip: 'Undo', onPressed: canUndo ? onUndo : null, icon: const Icon(Icons.undo)),
          IconButton(tooltip: 'Redo', onPressed: canRedo ? onRedo : null, icon: const Icon(Icons.redo)),
          IconButton(tooltip: 'Layers', onPressed: onLayers, icon: const Icon(Icons.layers_outlined)),
          PopupMenuButton<String>(
            onSelected: onMenu,
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'fit', child: Text('Fit canvas')),
              CheckedPopupMenuItem(value: 'pen', checked: penOnly, child: const Text('Draw with pen only')),
              CheckedPopupMenuItem(value: 'stats', checked: showStats, child: const Text('Show timing')),
              const PopupMenuItem(value: 'clear', child: Text('Clear layer')),
            ],
          ),
        ],
      ),
    ),
  );
}

class _SizeSlider extends StatelessWidget {
  const _SizeSlider({required this.value, required this.max, required this.onChanged});
  final double value, max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.black.withValues(alpha: 0.55),
    borderRadius: BorderRadius.circular(16),
    child: SizedBox(
      width: 44,
      child: Column(
        children: [
          const SizedBox(height: 8),
          Text(value.round().toString(), style: const TextStyle(fontSize: 11)),
          Expanded(
            child: RotatedBox(
              quarterTurns: 3,
              child: Slider(value: value.clamp(1, max), min: 1, max: max, onChanged: onChanged),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Palette extends StatelessWidget {
  const _Palette({required this.colors, required this.selected, required this.onPick, this.vertical = false});
  final bool vertical;
  final List<Color> colors;
  final Color selected;
  final ValueChanged<Color> onPick;

  @override
  Widget build(BuildContext context) => Center(
    child: Material(
      color: Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Wrap(
          direction: vertical ? Axis.vertical : Axis.horizontal,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in colors)
              GestureDetector(
                onTap: () => onPick(c),
                child: Container(
                  width: 32,
                  height: 32,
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
          ],
        ),
      ),
    ),
  );
}
