import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:share_plus/share_plus.dart';

import 'brush_panel.dart';
import 'color_panel.dart';
import 'drawing_store.dart';
import 'layers_panel.dart';
import 'stats_overlay.dart';

/// The drawing screen: canvas, brushes, colours, eraser, undo and layers.
class StudioPage extends StatefulWidget {
  const StudioPage({super.key});

  @override
  State<StudioPage> createState() => _StudioPageState();
}

class _StudioPageState extends State<StudioPage> with WidgetsBindingObserver {
  MPaintEngine? _engine;
  MPaintCanvas? _canvas;
  String? _error;
  var _viewKey = GlobalKey<MPaintCanvasViewState>();

  /// Where drawings are kept; null if the app's folder can't be used.
  DrawingStore? _store;

  /// The file the open drawing saves to.
  File? _file;
  String _savedState = '';
  Future<void>? _saving;
  Timer? _autosave;

  static const _newSize = 2048;
  static const _paper = Color(0xFFFBF8F1);

  BrushPreset _preset = BrushPreset.pencil;

  /// Each brush as the person has set it up.
  final Map<BrushPreset, BrushSettings> _brushes = {for (final p in BrushPreset.values) p: BrushSettings.preset(p)};
  bool _showBrush = false;

  BrushSettings get _brush => _brushes[_preset] ?? BrushSettings.preset(_preset);
  Color _color = const Color(0xFF1D1D21);
  bool _eraser = false;
  bool _smudge = false;
  bool _fill = false;

  /// Moving, turning or resizing the selected layer.
  bool _transforming = false;

  /// Drawing lassos to select.
  bool _selecting = false;
  SelectMode _selectMode = SelectMode.replace;

  /// Outlines of what is selected, in canvas pixels, shown dashed.
  List<List<Offset>> _outlines = const [];

  /// The move in progress, so the outlines can follow it.
  ViewTransform _moveXf = ViewTransform.identity;
  bool _showColor = false;

  /// Picking a colour from the canvas instead of painting.
  bool _picking = false;
  final List<Color> _recent = [];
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
      _engine = MPaintEngine.init();
    } on Object catch (e) {
      _error = e.toString();
      return;
    }
    WidgetsBinding.instance.addObserver(this);
    unawaited(_start());
  }

  /// Opens the drawing from last time, or starts a new one.
  Future<void> _start() async {
    final engine = _engine!;
    try {
      _store = await DrawingStore.open();
    } on Object catch (e) {
      _toast('Drawings can\'t be saved on this device: $e');
    }
    final last = await _store?.lastDrawing();
    MPaintCanvas? canvas;
    if (last != null) {
      try {
        canvas = await engine.openCanvas(last.path);
      } on MPaintException catch (e) {
        _toast('Couldn\'t open ${last.uri.pathSegments.last}: ${e.message}');
      }
    }
    if (!mounted) {
      canvas?.dispose();
      return;
    }
    if (canvas != null) {
      _useCanvas(canvas, last);
    } else {
      _useCanvas(engine.newCanvas(width: _newSize, height: _newSize, background: _paper), _store?.newDrawing());
    }
    _poll = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    _autosave = Timer.periodic(const Duration(seconds: 15), (_) => unawaited(_save()));
  }

  /// Shows [canvas], saving to [file], and frees the canvas shown before.
  void _useCanvas(MPaintCanvas canvas, File? file) {
    final old = _canvas;
    setState(() {
      _canvas = canvas;
      _file = file;
      _viewKey = GlobalKey<MPaintCanvasViewState>();
      _layer = null;
      _transforming = false;
      _selecting = false;
      _outlines = const [];
      _layersRevision = -1;
      _stats = null;
    });
    _savedState = _stateOf(canvas);
    _applyBrush();
    canvas.color = _color;
    _refreshLayers();
    if (file != null) unawaited(_store?.rememberLast(file));
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await MPaintCanvasView.whenReleased(old);
        old.dispose();
      });
    }
  }

  /// Changes whenever there is something new to save.
  String _stateOf(MPaintCanvas c) {
    final s = c.stats;
    return '${s.dabs}/${s.undoSteps}/${s.redoSteps}/${s.layersRevision}';
  }

  /// Saves the open drawing if it changed. Runs one save at a time.
  Future<void> _save({bool force = false}) async {
    while (_saving != null) {
      await _saving;
    }
    final c = _canvas, f = _file;
    if (c == null || f == null || c.isStroking) return;
    final state = _stateOf(c);
    if (!force && state == _savedState) return;
    final done = Completer<void>();
    _saving = done.future;
    try {
      await c.save(f.path);
      _savedState = state;
    } on MPaintException catch (e) {
      _toast('Couldn\'t save: ${e.message}');
    } finally {
      _saving = null;
      done.complete();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      unawaited(_save());
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _newDrawing() async {
    final engine = _engine;
    if (engine == null) return;
    await _save();
    if (!mounted) return;
    _useCanvas(engine.newCanvas(width: _newSize, height: _newSize, background: _paper), _store?.newDrawing());
  }

  Future<void> _openDrawing(File file) async {
    final engine = _engine;
    if (engine == null || file.path == _file?.path) return;
    await _save();
    try {
      final c = await engine.openCanvas(file.path);
      if (!mounted) {
        c.dispose();
        return;
      }
      _useCanvas(c, file);
    } on MPaintException catch (e) {
      _toast('Couldn\'t open ${file.uri.pathSegments.last}: ${e.message}');
    }
  }

  Future<void> _showDrawings() async {
    final store = _store;
    if (store == null) return;
    await _save();
    final list = await store.list();
    if (!mounted) return;
    final picked = await showModalBottomSheet<File>(
      context: context,
      showDragHandle: true,
      builder: (context) => _DrawingsSheet(entries: list, open: _file),
    );
    if (picked != null) await _openDrawing(picked);
  }

  /// Saves a copy as [extension] in the Exports folder and opens the share
  /// sheet, so the person can send it or save it where they like.
  Future<void> _export(String extension, {bool transparent = false}) async {
    final c = _canvas, store = _store, f = _file;
    if (c == null || store == null || f == null) return;
    final out = store.exportFile(f, extension);
    try {
      await c.save(out.path, transparent: transparent);
    } on MPaintException catch (e) {
      _toast('Couldn\'t export: ${e.message}');
      return;
    }
    try {
      await SharePlus.instance.share(ShareParams(files: [XFile(out.path)]));
    } on Object {
      _toast('Saved to ${out.path}');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _autosave?.cancel();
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
    final brush = _brush;
    // Smudging uses the brush's shape with a soft edge and a steady pull,
    // whatever the brush's own flow is.
    _canvas?.setBrush(_smudge ? brush.copyWith(flow: 0.75, hardness: 0.3, grain: 0) : brush);
  }

  void _pickPreset(BrushPreset p) {
    _endTransform(apply: true);
    setState(() {
      _selecting = false;
      // Tapping the brush already in use opens its settings.
      _showBrush = p == _preset && !_eraser && !_smudge && !_fill ? !_showBrush : false;
      _preset = p;
      _eraser = false;
      _smudge = false;
      _fill = false;
    });
    _applyBrush();
  }

  void _setColor(Color c) {
    setState(() {
      _color = c;
      // A new colour is for painting or filling, not erasing or smudging.
      _eraser = false;
      _smudge = false;
    });
    _canvas?.color = c;
    _applyBrush();
  }

  /// Remembers a colour once it has been used in a stroke.
  void _rememberColor() {
    if (_eraser || _smudge || _recent.firstOrNull == _color) return;
    setState(() {
      _recent.remove(_color);
      _recent.insert(0, _color);
      if (_recent.length > 16) _recent.removeLast();
    });
  }

  void _toggleSmudge() {
    _endTransform(apply: true);
    setState(() {
      _selecting = false;
      _smudge = !_smudge;
      _eraser = false;
      _fill = false;
    });
    _applyBrush();
  }

  void _startTransform() {
    final c = _canvas;
    if (c == null || _transforming) return;
    c.beginTransform(layer: _layer);
    setState(() {
      _transforming = true;
      _selecting = false;
      _moveXf = ViewTransform.identity;
      _showBrush = false;
      _showColor = false;
      _showLayers = false;
      _picking = false;
    });
  }

  void _endTransform({required bool apply}) {
    if (!_transforming) return;
    _canvas?.endTransform(apply: apply);
    setState(() {
      _transforming = false;
      // A moved selection stays selected where it went.
      if (apply) _outlines = _movedOutlines();
      _moveXf = ViewTransform.identity;
    });
  }

  List<List<Offset>> _movedOutlines() => [
    for (final o in _outlines) [for (final p in o) _moveXf.apply(p)],
  ];

  void _toggleSelecting() {
    _endTransform(apply: true);
    setState(() {
      _selecting = !_selecting;
      _fill = false;
      _picking = false;
      _showBrush = false;
    });
  }

  void _lasso(List<Offset> outline) {
    final c = _canvas;
    if (c == null) return;
    c.selectLasso(outline, mode: _selectMode);
    setState(() {
      _outlines = _selectMode == SelectMode.replace ? [outline] : [..._outlines, outline];
      // After the first lasso, more lassos add to it until changed.
      if (_selectMode == SelectMode.replace) _selectMode = SelectMode.add;
    });
    // Taking everything away leaves nothing selected: drop the outlines.
    if (_selectMode == SelectMode.subtract) {
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 150), () {
          if (mounted && identical(_canvas, c) && c.selectionBounds == null) {
            setState(() => _outlines = const []);
          }
        }),
      );
    }
  }

  void _invertSelection() {
    final c = _canvas;
    if (c == null) return;
    c.invertSelection();
    final (w, h) = (c.width.toDouble(), c.height.toDouble());
    setState(() {
      // The same edges, plus the canvas border around them.
      _outlines = [
        ..._outlines,
        [Offset.zero, Offset(w, 0), Offset(w, h), Offset(0, h)],
      ];
    });
  }

  void _deselect() {
    _canvas?.deselect();
    setState(() {
      _outlines = const [];
      _selectMode = SelectMode.replace;
    });
  }

  void _toggleFill() {
    setState(() {
      _fill = !_fill;
      _eraser = false;
      _smudge = false;
    });
    _applyBrush();
  }

  @override
  Widget build(BuildContext context) {
    final canvas = _canvas;
    if (canvas == null) {
      return Scaffold(
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Padding(padding: const EdgeInsets.all(24), child: Text('MPaint could not start.\n$_error')),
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
              smudge: _smudge,
              onPick: _picking ? _setColor : null,
              onTapCanvas: _fill && !_picking && !_transforming && !_selecting
                  ? (p) => canvas.fill(p, layer: _layer)
                  : null,
              transformLayer: _transforming,
              onLayerTransform: (t) {
                if (_outlines.isNotEmpty) setState(() => _moveXf = t);
              },
              onLasso: _selecting && !_transforming && !_picking ? _lasso : null,
              selectionOutlines: _transforming ? _movedOutlines() : _outlines,
              onPickEnd: () => setState(() => _picking = false),
              onStrokeEnd: _rememberColor,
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
              smudge: _smudge,
              fill: _fill,
              onFill: () {
                _endTransform(apply: true);
                setState(() => _selecting = false);
                _toggleFill();
              },
              selecting: _selecting,
              onSelect: _toggleSelecting,
              transforming: _transforming,
              onTransform: _startTransform,
              onPreset: _pickPreset,
              onEraser: () {
                _endTransform(apply: true);
                setState(() {
                  _selecting = false;
                  _eraser = !_eraser;
                  _smudge = false;
                  _fill = false;
                });
                _applyBrush();
              },
              onSmudge: _toggleSmudge,
              canUndo: _stats?.canUndo ?? false,
              canRedo: _stats?.canRedo ?? false,
              // Undo while moving a layer cancels the move.
              onUndo: () => _transforming ? _endTransform(apply: false) : canvas.undo(),
              canUndoAnyway: _transforming,
              onRedo: canvas.redo,
              onLayers: () {
                _endTransform(apply: true);
                setState(() => _showLayers = !_showLayers);
              },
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
                  case 'new':
                    unawaited(_newDrawing());
                  case 'drawings':
                    unawaited(_showDrawings());
                  case 'png':
                    unawaited(_export('png'));
                  case 'png-clear':
                    unawaited(_export('png', transparent: true));
                  case 'jpg':
                    unawaited(_export('jpg'));
                  case 'ora':
                    unawaited(_export('ora'));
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
              value: _brush.radius,
              max: switch (_preset) {
                BrushPreset.airbrush => 300,
                BrushPreset.charcoal => 120,
                _ => 80,
              },
              onChanged: (v) {
                setState(() => _brushes[_preset] = _brush.copyWith(radius: v));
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
              onPick: _setColor,
              onMore: () => setState(() {
                _showColor = !_showColor;
                _picking = false;
              }),
            ),
          ),
          if (_showColor)
            Positioned(
              right: pad.right + (wide ? 64 : 12),
              bottom: wide ? null : pad.bottom + 100,
              top: wide ? pad.top + 76 : null,
              child: ColorPanel(
                color: _color,
                recent: _recent,
                picking: _picking,
                onChanged: _setColor,
                onEyedropper: () => setState(() => _picking = !_picking),
              ),
            ),
          if (_transforming)
            Positioned(
              left: 0,
              right: 0,
              bottom: pad.bottom + (wide ? 16 : 96),
              child: Center(
                child: Material(
                  color: Colors.black.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Drag to move, pinch to turn and resize'),
                        const SizedBox(width: 12),
                        TextButton(onPressed: () => _endTransform(apply: false), child: const Text('Cancel')),
                        FilledButton(onPressed: () => _endTransform(apply: true), child: const Text('Apply')),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (!_transforming && (_selecting || _outlines.isNotEmpty))
            Positioned(
              left: 0,
              right: 0,
              bottom: pad.bottom + (wide ? 16 : 96),
              child: Center(
                child: _SelectionBar(
                  selecting: _selecting,
                  mode: _selectMode,
                  hasSelection: _outlines.isNotEmpty,
                  onMode: (m) => setState(() => _selectMode = m),
                  onAll: () {
                    canvas.selectAll();
                    final (w, h) = (canvas.width.toDouble(), canvas.height.toDouble());
                    setState(() {
                      _outlines = [
                        [Offset.zero, Offset(w, 0), Offset(w, h), Offset(0, h)],
                      ];
                      _selectMode = SelectMode.add;
                    });
                  },
                  onInvert: _invertSelection,
                  onClear: () => canvas.clearSelected(layer: _layer),
                  onDeselect: _deselect,
                  onDone: () => setState(() => _selecting = false),
                ),
              ),
            ),
          if (_showBrush)
            Positioned(
              left: pad.left + 64,
              top: pad.top + 76,
              child: BrushPanel(
                preset: _preset,
                brush: _brush,
                onChanged: (b) {
                  setState(() => _brushes[_preset] = b);
                  _applyBrush();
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
                onRename: (id, name) => canvas.renameLayer(id, name),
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

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.black.withValues(alpha: 0.55),
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Row(
        children: [
          // The tools scroll sideways on narrow phones; undo, redo, layers
          // and the menu always stay in view.
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final p in BrushPreset.values)
                    IconButton(
                      tooltip: p == preset && !eraser && !smudge && !fill
                          ? '${p.name}: tap again for settings'
                          : p.name,
                      isSelected: !eraser && !smudge && !fill && !selecting && p == preset,
                      onPressed: () => onPreset(p),
                      icon: Icon(_icons[p]),
                    ),
                  IconButton(
                    tooltip: 'Eraser',
                    isSelected: eraser,
                    onPressed: onEraser,
                    icon: const Icon(Icons.auto_fix_normal),
                  ),
                  IconButton(
                    tooltip: 'Smudge',
                    isSelected: smudge,
                    onPressed: onSmudge,
                    icon: const Icon(Icons.back_hand_outlined),
                  ),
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
                  IconButton(
                    tooltip: 'Fill',
                    isSelected: fill,
                    onPressed: onFill,
                    icon: const Icon(Icons.format_color_fill),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Undo',
            onPressed: canUndo || canUndoAnyway ? onUndo : null,
            icon: const Icon(Icons.undo),
          ),
          IconButton(tooltip: 'Redo', onPressed: canRedo ? onRedo : null, icon: const Icon(Icons.redo)),
          IconButton(tooltip: 'Layers', onPressed: onLayers, icon: const Icon(Icons.layers_outlined)),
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
        ],
      ),
    ),
  );
}

/// What can be done with a selection, and how a new lasso combines.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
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
              TextButton(onPressed: onAll, child: const Text('All')),
            ],
            if (hasSelection) ...[
              TextButton(onPressed: onInvert, child: const Text('Invert')),
              TextButton(onPressed: onClear, child: const Text('Clear')),
              TextButton(onPressed: onDeselect, child: const Text('Deselect')),
            ],
            if (selecting) FilledButton(onPressed: onDone, child: const Text('Done')),
          ],
        ),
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
  const _Palette({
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
            // Any other colour: shows the current one if it isn't above.
            Tooltip(
              message: 'More colours',
              child: GestureDetector(
                onTap: onMore,
                child: Container(
                  width: 32,
                  height: 32,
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
                  child: const Icon(Icons.add, size: 18, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DrawingsSheet extends StatelessWidget {
  const _DrawingsSheet({required this.entries, required this.open});
  final List<DrawingEntry> entries;
  final File? open;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const SizedBox(height: 160, child: Center(child: Text('No saved drawings yet.')));
    }
    final loc = MaterialLocalizations.of(context);
    return ListView(
      shrinkWrap: true,
      children: [
        for (final e in entries)
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: Text(e.name),
            subtitle: Text(
              '${loc.formatMediumDate(e.modified)}, ${loc.formatTimeOfDay(TimeOfDay.fromDateTime(e.modified))}',
            ),
            selected: e.file.path == open?.path,
            onTap: () => Navigator.pop(context, e.file),
          ),
      ],
    );
  }
}
