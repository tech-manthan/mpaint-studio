import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';
import 'package:share_plus/share_plus.dart';

import 'color_models.dart';
import 'color_panel.dart';
import 'drawing_store.dart';
import 'gallery_page.dart';
import 'settings.dart';
import 'settings_page.dart';
import 'sheets.dart';
import 'package:file_selector/file_selector.dart';

import 'adjust_sheet.dart';
import 'my_brushes.dart';
import 'navigator_window.dart';
import 'reference_window.dart';
import 'sound_strip.dart';
import 'search_sheet.dart';
import 'startup.dart';
import 'text_sheet.dart';
import 'theme.dart';
import 'tips.dart';
import 'view_check.dart';
import 'layer_comps.dart';
import 'comic_page.dart';
import 'page_templates.dart';
import 'pressure_tuner.dart';
import 'model_3d.dart';
import 'practice.dart';
import 'shortcuts.dart';
import 'sprite_sheet.dart';
import 'together.dart';
import 'warp_tool.dart';
import 'shape_tool.dart';
import 'paper_sheet.dart';
import 'storyboard.dart';
import 'pad_link.dart';
import 'pad_page.dart';
import 'pose_figure.dart';
import 'print_preview.dart';
import 'tween.dart';
import 'timelapse_page.dart';
import 'laptop.dart';
import 'toolbars.dart';
import 'ui.dart';
import 'l10n.dart';

/// Which panel is open over the canvas.
enum Panel {
  none,
  brushes,
  brushSettings,
  color,
  layers,
  share,
  symmetry,
  guides,
  adjust,
  text,
  check,
  comps,
  comic,
  templates,
  paper,
  storyboard,
}

/// How the drawing screen is laid out.
enum Form { phone, phoneLandscape, tablet, laptop }

Form formOf(Size size) {
  if (onComputer && size.width >= 1100 && size.height >= 600) return Form.laptop;
  if (size.shortestSide >= 600) return Form.tablet;
  return size.width > size.height ? Form.phoneLandscape : Form.phone;
}

/// The drawing screen.
class StudioPage extends StatefulWidget {
  const StudioPage({super.key, required this.settings});
  final AppSettings settings;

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

  /// Fonts the person added for the text tool.
  UserFonts? _userFonts;

  /// The file the open drawing saves to.
  File? _file;
  String _savedState = '';
  bool _saved = true;
  Future<void>? _saving;
  Timer? _autosave;

  BrushPreset _preset = BrushPreset.pencil;

  /// Each brush as the person has set it up.
  final Map<BrushPreset, BrushSettings> _brushes = {for (final p in BrushPreset.values) p: BrushSettings.preset(p)};
  BrushSettings get _brush => _brushes[_preset] ?? BrushSettings.preset(_preset);

  /// Picture tips given to brushes; a brush missing here is round.
  final Map<BrushPreset, MPaintBrushTip> _tips = {};
  double get _maxSize => switch (_preset) {
    // Scatter brushes throw dots many radii away, so their dots stay small.
    BrushPreset.spray || BrushPreset.stipple || BrushPreset.splatter || BrushPreset.sparkle => 30,
    BrushPreset.grass || BrushPreset.leaves || BrushPreset.sponge => 60,
    BrushPreset.charcoal || BrushPreset.chalk || BrushPreset.pastel => 400,
    _ when _preset.category == BrushCategory.airbrush => 3000,
    _ when _preset.category == BrushCategory.painting => 1500,
    _ => 500,
  };

  Color _color = const Color(0xFF1D1D21);
  final List<Color> _recent = [];

  Tool _tool = Tool.brush;

  /// The tool to go back to after selecting or moving.
  Tool _paintTool = Tool.brush;

  SelectMode _selectMode = SelectMode.replace;

  /// The select tool picks by colour (magic wand) instead of a lasso.
  bool _wand = false;
  FillMode _fillMode = FillMode.bucket;

  // Animation: each layer is a frame, bottom to top.
  bool _animating = false;
  bool _playing = false;
  bool _onion = true;
  int _fps = 8;
  int _playFrame = 0;
  Timer? _playTimer;

  // Liquify.
  bool _liquifying = false;

  /// The wand picks a colour everywhere, not just the joined area.
  bool _everywhere = false;

  // Editing a stroke layer's lines.
  List<MPaintStrokeOutline> _lineOutlines = const [];
  List<int> _pickedLines = const [];
  bool _bendLines = false;
  String _linesKey = '';
  // A drag in progress: where it started and is now, what it does, and
  // the line being bent.
  Offset? _lineFrom, _lineTo;
  _LineDrag _lineDrag = _LineDrag.none;
  int? _bendLine;
  List<Offset> _lineLasso = const [];
  MPaintLiquifyMode _liqMode = MPaintLiquifyMode.push;
  double _liqSize = 80;
  double _liqStrength = 0.5;
  Offset _liqAt = Offset.zero;
  Timer? _liqHold;

  // 3D reference window.
  bool _modelOpen = false;

  @visibleForTesting
  void debugToggleModel() => _toggleModel();

  void _toggleModel() {
    _closeAll();
    setState(() => _modelOpen = !_modelOpen);
  }

  /// Puts the 3D reference's view on a new layer above the current one.
  Future<void> _placeModel(ModelView view) async {
    final c = _canvas;
    if (c == null) return;
    final side = (math.min(c.width, c.height) * 0.7).round().clamp(64, 2048);
    final px = await renderModel(view, side);
    if (!mounted || !identical(_canvas, c)) return;
    _placeOnNewLayer(px, '${tr('3D reference')}: ${tr(view.shape.label)}');
  }

  Widget _modelWindow(Rect area) => Model3DWindow(
    area: area,
    onClose: () => setState(() => _modelOpen = false),
    onPlace: (v) => unawaited(_placeModel(v)),
  );

  // Reference window.
  bool _refOpen = false;
  bool _refIsDrawing = true;
  ui.Image? _refImage;

  // The navigator: a small picture of the whole drawing.
  bool _navOpen = false, _viewLocked = false;
  ui.Image? _navImage;
  Timer? _navTimer;
  Timer? _refTimer;

  // Practice: what, how far along, and the timer for timed poses.
  PracticeKind? _practiceKind;
  int _practiceSeconds = 60, _practiceLeft = 0, _practiceCount = 0;
  bool _practicePaused = false;
  Timer? _practiceTimer;
  List<DrillTarget> _drills = const [];
  final List<int> _drillScores = [];
  List<Offset>? _drillStroke;
  int? _practiceLayer;

  /// Outlines of what is selected, in canvas pixels, shown dashed.
  List<List<Offset>> _outlines = const [];

  /// The move in progress, so the outlines and the readout can follow it.
  ViewTransform _moveXf = ViewTransform.identity;

  /// The text being changed in the text tool, or null for new text.
  TextSpec? _textEditing;

  Panel _panel = Panel.none;
  BrushPreset _settingsPreset = BrushPreset.pencil;
  bool _showMore = false;

  /// Picking a colour from the canvas with the colour panel's eyedropper.
  bool _picking = false;

  /// Hidden with a four-finger tap.
  bool _barsHidden = false;

  /// What the last stroke snapped to, shown for a moment.
  String? _shapeNote;
  Timer? _shapeNoteTimer;

  void _showShape(MPaintShape shape) {
    _shapeNoteTimer?.cancel();
    setState(
      () => _shapeNote = switch (shape) {
        MPaintShape.line => 'Straight line',
        MPaintShape.ellipse => 'Ellipse',
        MPaintShape.box => 'Box',
      },
    );
    _shapeNoteTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _shapeNote = null);
    });
  }

  /// How strokes repeat in this drawing.
  MPaintSymmetry _symmetry = MPaintSymmetry.off;

  /// The app's notes kept in the drawing (layer comps and the like).
  DrawingNotes _notes = DrawingNotes.parse('');

  /// The sound under the animation, if one was added.
  AnimationSound? _sound;
  int _notesRevision = 0;

  void _writeNotes() {
    _canvas?.appNotes = _notes.encode();
    setState(() => _notesRevision++);
  }

  Future<String?> _askText(String title, String start, {String action = 'Save'}) {
    final controller = TextEditingController(text: start);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr(title)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: Text(tr(action))),
        ],
      ),
    );
  }

  Future<void> _addComp() async {
    final comps = _notes.comps;
    final name = (await _askText('Name this comp', '${tr('Version')} ${comps.length + 1}'))?.trim();
    final c = _canvas;
    if (name == null || name.isEmpty || c == null) return;
    _notes.comps = [...comps, LayerComp.of(name, c.layers)];
    _writeNotes();
    _tipFor('comps');
  }

  void _applyComp(int i) {
    final c = _canvas, comps = _notes.comps;
    if (c == null || i >= comps.length) return;
    comps[i].applyTo(c, c.layers);
    _refreshLayers();
    _toast('${tr('Showing')} ${comps[i].name}');
  }

  void _updateComp(int i) {
    final c = _canvas, comps = [..._notes.comps];
    if (c == null || i >= comps.length) return;
    comps[i] = LayerComp.of(comps[i].name, c.layers);
    _notes.comps = comps;
    _writeNotes();
    _toast('${tr('Updated')} ${comps[i].name}');
  }

  Future<void> _renameComp(int i) async {
    final comps = [..._notes.comps];
    if (i >= comps.length) return;
    final name = (await _askText('Rename this comp', comps[i].name, action: 'Rename'))?.trim();
    if (name == null || name.isEmpty) return;
    comps[i] = LayerComp(name, comps[i].layers);
    _notes.comps = comps;
    _writeNotes();
  }

  void _deleteComp(int i) {
    final comps = [..._notes.comps];
    if (i >= comps.length) return;
    comps.removeAt(i);
    _notes.comps = comps;
    _writeNotes();
  }

  /// How the screen shows the drawing: normal, greyscale or as a
  /// colour-blind person would see it.
  ViewCheck _check = ViewCheck.none;

  /// While placing a tween's end frame: the frame it starts from, and how
  /// many frames to make between.
  int? _tweenFrom;
  int _tweenCount = 4;

  /// Copies the frame as an end frame to move, turn or resize; the frames
  /// between are made when that is done.
  void _startTween() {
    final c = _canvas, from = _layer;
    if (c == null || from == null || !_animating) return;
    _stopPlaying();
    if (_tool == Tool.move) _endTransform(apply: true);
    final end = c.duplicateLayer(from);
    setState(() {
      _layer = end;
      _tweenFrom = from;
      _onion = true;
    });
    _startTransform();
    _refreshLayers();
    _tipFor('tween');
  }

  void _cancelTween() {
    final c = _canvas, from = _tweenFrom, end = _layer;
    _endTransform(apply: false);
    if (c != null && end != null && end != from) c.removeLayer(end);
    setState(() {
      _tweenFrom = null;
      _layer = from;
    });
    _refreshLayers();
  }

  /// Applies the end frame where it was put, then fills the frames between
  /// with copies of the start frame moved, turned and sized part of the way.
  void _makeTween() {
    final c = _canvas, from = _tweenFrom, end = _layer;
    if (c == null || from == null || end == null) return;
    final xf = _moveXf;
    final b = c.selectionBounds;
    final centre = b?.center ?? Offset(c.width / 2, c.height / 2);
    _endTransform(apply: true);
    final n = _tweenCount;
    final layers = c.layers;
    final startAt = layers.indexWhere((l) => l.id == from);
    for (var i = 1; i <= n; i++) {
      final copy = c.duplicateLayer(from);
      c.moveLayer(copy, startAt + i);
      c.beginTransform(layer: copy);
      c.layerTransform = tweenStep(xf, centre, i / (n + 1));
      c.endTransform(apply: true);
    }
    setState(() {
      _tweenFrom = null;
      _layer = end;
    });
    _refreshLayers();
    _toast('${tr('Made')} $n ${tr('in-between frames')}');
  }

  /// While the history slider shows: how many steps are done, of how many.
  int? _historyAt;
  int _historyTotal = 0;

  void _openHistory() {
    final s = _canvas?.stats;
    if (s == null) return;
    _closeAll();
    setState(() {
      _panel = Panel.none;
      _historyTotal = s.undoSteps + s.redoSteps;
      _historyAt = s.undoSteps;
    });
    if (_historyTotal == 0) _toast(tr('Nothing to step through yet'));
    _tipFor('history');
  }

  /// Undoes or redoes until [target] steps are done.
  void _historyTo(int target) {
    final c = _canvas, at = _historyAt;
    if (c == null || at == null) return;
    final t = target.clamp(0, _historyTotal);
    for (var i = at; i > t; i--) {
      c.undo();
    }
    for (var i = at; i < t; i++) {
      c.redo();
    }
    setState(() => _historyAt = t);
    _refreshReferenceSoon();
  }

  /// The hand: one finger moves the drawing instead of painting.
  bool _hand = false;

  /// Wrap-around: strokes come back in at the far edge, for seamless tiles.
  bool _wrap = false;

  void _setWrap(bool on) {
    setState(() => _wrap = on);
    _canvas?.wrap = on;
    _closeAll();
    if (on) {
      _tipFor('wrap');
      // Zoomed out, the copies around the drawing show where it repeats.
      _viewKey.currentState?.fit();
    }
  }

  /// The clone tool: where to copy from, and (once the first stroke has
  /// started) how far each stroke is from it. The distance stays the same
  /// until a new source is picked, so strokes line up with each other.
  Offset? _cloneSource;
  Offset? _cloneOffset;

  void _setCloneSource(Offset at) {
    setState(() {
      _cloneSource = at;
      _cloneOffset = null;
    });
  }

  Offset? _cloneFrom(Offset start) {
    final source = _cloneSource;
    if (source == null) return null;
    return _cloneOffset ??= start - source;
  }

  void _pickCloneSourceAgain() => setState(() {
    _cloneSource = null;
    _cloneOffset = null;
  });

  void _setSymmetry(MPaintSymmetry s) {
    setState(() => _symmetry = s);
    _canvas?.symmetry = s;
  }

  /// The drawing guide shown over this drawing.
  MPaintGuides _guides = MPaintGuides.off;

  void _setGuides(MPaintGuides g) {
    setState(() => _guides = g);
    _canvas?.guides = g;
  }

  /// The memory warning was shown for this drawing.
  bool _memoryWarned = false;

  /// Space is held: the mouse moves the canvas.
  bool _spaceHeld = false;
  final _keys = FocusNode(debugLabel: 'studio keys');
  Form _form = Form.phone;

  ViewTransform _view = ViewTransform.identity;

  int? _layer;
  List<MPaintLayer> _layers = const [];
  int _layersRevision = -1;
  MPaintStats? _stats;
  Timer? _poll;

  static const palette = [
    Color(0xFF1D1D21),
    Color(0xFF6B6B70),
    Color(0xFFFFFFFF),
    Color(0xFFC43D24),
    Color(0xFFF4A259),
    Color(0xFFF6D743),
    Color(0xFF2A9D5C),
    Color(0xFF1E6FD9),
    Color(0xFF7B4FD6),
    Color(0xFF8B5A3C),
    Color(0xFFF2B8C6),
    Color(0xFF0F5257),
  ];

  AppSettings get _settings => widget.settings;

  @override
  void initState() {
    super.initState();
    try {
      _engine = MPaintEngine.init();
    } on Object catch (e) {
      _error = e.toString();
      _smokeReport('error: $e', code: 1);
      return;
    }
    WidgetsBinding.instance.addObserver(this);
    _settings.addListener(_onSettings);
    unawaited(_start());
  }

  void _onSettings() {
    _applyPrediction();
    _applyTimelapse();
    if (mounted) setState(() {});
  }

  /// Whether the open drawing is recording a timelapse now.
  bool _recording = false;

  /// Starts or stops the open drawing's timelapse to match the setting.
  void _applyTimelapse() {
    final c = _canvas, store = _store, f = _file;
    final want = _settings.timelapse && c != null && store != null && f != null;
    if (want == _recording) return;
    try {
      if (want) {
        c.startTimelapse(store.timelapseDir(f).path, maxSide: 1080);
      } else {
        c?.stopTimelapse();
      }
      _recording = want;
    } on MPaintException catch (e) {
      debugPrint('timelapse: ${e.message}');
      _recording = false;
    }
  }

  /// The open drawing's timelapse frames, all on disk.
  List<File> _timelapseFrames() {
    final c = _canvas, store = _store, f = _file;
    if (c == null || store == null || f == null) return const [];
    // Stopping waits for frames still being written; then carry on.
    if (_recording) {
      c.stopTimelapse();
      _recording = false;
    }
    final frames = MPaintCanvas.timelapseFrames(store.timelapseDir(f).path);
    _applyTimelapse();
    return frames;
  }

  void _watchTimelapse() {
    _closeAll();
    final frames = _timelapseFrames();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TimelapsePage(
          title: _title,
          frames: frames,
          onShareVideo: MPaintTimelapse.canEncodeVideo && frames.length > 1 ? () => unawaited(_shareVideo()) : null,
        ),
      ),
    );
  }

  /// Makes an MP4 of the timelapse, about 20 seconds long, and shares it.
  Future<void> _shareVideo() async {
    final store = _store, f = _file;
    if (store == null || f == null) return;
    final frames = _timelapseFrames();
    if (frames.length < 2) {
      _toast(tr('The timelapse needs a few strokes first.'));
      return;
    }
    final picked = MPaintTimelapse.pickFrames(frames, seconds: 20);
    final fps = (picked.length / 20).ceil().clamp(8, 30);
    final out = store.exportFile(f, 'mp4');
    _toast(tr('Making the timelapse video…'));
    final ok = await MPaintTimelapse.encodeVideo(
      frames: [for (final p in picked) p.path],
      output: out.path,
      fps: fps,
      holdLast: fps * 2,
    );
    if (!ok) {
      _toast(tr('Couldn\'t make the video on this device.'));
      return;
    }
    try {
      await SharePlus.instance.share(ShareParams(files: [XFile(out.path, mimeType: 'video/mp4')]));
    } on Object {
      _toast(tr('Saved to ${out.path}'));
    }
  }

  void _applyPrediction() {
    final c = _canvas;
    if (c != null) c.predictionMs = _settings.drawAhead ? 12 : 0;
  }

  /// Opens the drawing from last time, or starts a new one.
  Future<void> _start() async {
    final engine = _engine!;
    try {
      _store = await DrawingStore.open();
      final fonts = UserFonts(Directory('${_store!.root.path}/Fonts'));
      _userFonts = fonts;
      unawaited(fonts.load());
    } on Object catch (e) {
      _toast(tr('Drawings can\'t be saved on this device: $e'));
    }
    final last = await _store?.lastDrawing();
    MPaintCanvas? canvas;
    if (last != null) {
      try {
        canvas = await engine.openCanvas(last.path);
      } on MPaintException catch (e) {
        _toast(tr('Couldn\'t open ${last.uri.pathSegments.last}: ${e.message}'));
      }
    }
    if (!mounted) {
      canvas?.dispose();
      return;
    }
    if (canvas != null) {
      _useCanvas(canvas, last);
    } else {
      _useCanvas(_newCanvas(const NewDrawingSpec(2048, 2048, StudioColors.paper)), _store?.newDrawing());
    }
    // For automated checks: MPAINT_SMOKE_GUIDE=ruler starts with a ruler
    // laid diagonally across the drawing, so it can be drawn along.
    if (Platform.environment['MPAINT_SMOKE_GUIDE'] == 'ruler') {
      final c = _canvas!;
      _setGuides(
        MPaintGuides(
          MPaintGuideKind.ruler,
          left: Offset(c.width * 0.2, c.height * 0.25),
          right: Offset(c.width * 0.8, c.height * 0.65),
          assist: true,
        ),
      );
    }
    if (Platform.environment['MPAINT_SMOKE_GUIDE'] == 'ellipse') {
      final c = _canvas!;
      _setGuides(MPaintGuides.forCanvas(MPaintGuideKind.ellipse, Size(c.width.toDouble(), c.height.toDouble())));
    }
    _poll = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    _autosave = Timer.periodic(const Duration(seconds: 15), (_) => unawaited(_save()));
  }

  MPaintCanvas _newCanvas(NewDrawingSpec spec) =>
      _engine!.newCanvas(width: spec.width, height: spec.height, background: spec.paper);

  /// Shows [canvas], saving to [file], and frees the canvas shown before.
  void _useCanvas(MPaintCanvas canvas, File? file) {
    final old = _canvas;
    final together = _together;
    if (together != null) {
      if (_togetherSwap) {
        _recorder = TogetherRecorder(canvas, together.send)..onStrokeDone = _flushRemote;
        canvas.editListener = _recorder;
      } else {
        // Another drawing: the shared one stays as it is.
        unawaited(_stopTogether());
        _toast(tr('Drawing together ended, because another drawing was opened'));
      }
    }
    _playTimer?.cancel();
    _playTimer = null;
    _liqHold?.cancel();
    setState(() {
      _liquifying = false;
      _animating = false;
      _playing = false;
      _canvas = canvas;
      _file = file;
      _viewKey = GlobalKey<MPaintCanvasViewState>();
      _layer = null;
      _tool = _paintTool;
      _outlines = const [];
      _panel = Panel.none;
      _showMore = false;
      _layersRevision = -1;
      _stats = null;
    });
    _savedState = _stateOf(canvas);
    _saved = true;
    _applyBrush();
    _applyPrediction();
    // The old canvas stops recording when it is freed.
    _recording = false;
    _applyTimelapse();
    _memoryWarned = false;
    _symmetry = MPaintSymmetry.off;
    _guides = MPaintGuides.off;
    _wrap = false;
    _cloneSource = null;
    _cloneOffset = null;
    _notes = DrawingNotes.parse(canvas.appNotes);
    canvas.pixelView = _pixelArt;
    _paper.applyTo(canvas);
    _applyBrush();
    canvas.fillGap = _settings.closeGaps ? (math.max(canvas.width, canvas.height) / 256).round().clamp(4, 24) : 0;
    _sound = null;
    unawaited(_loadSound());
    // Phones get less room for layers and undo than tablets and computers.
    final shortest = MediaQuery.maybeSizeOf(context)?.shortestSide ?? 400;
    canvas.memoryBudget = shortest < 600 ? 512 << 20 : 1024 << 20;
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
    return '${s.dabs}/${s.undoSteps}/${s.redoSteps}/${s.layersRevision}/${c.background.toARGB32()}/$_notesRevision';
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
      // Keeps an earlier version every ten minutes or so, for Version history.
      if (f.path == _file?.path) await _store?.saveVersion(f);
    } on MPaintException catch (e) {
      _toast(tr('Couldn\'t save: ${e.message}'));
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
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr(message))));
  }

  /// The first time a tool or panel is used, a short tip about it.
  void _tipFor(String id) {
    final text = firstUseTips[id];
    if (text == null || !mounted || !_settings.showTips || _settings.tipSeen(id)) return;
    _settings.markTip(id);
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(tr(text)),
          duration: const Duration(seconds: 7),
          action: SnackBarAction(label: tr('Got it'), onPressed: () {}),
        ),
      );
  }

  Future<void> _startNew(NewDrawingSpec spec) async {
    if (_engine == null) return;
    await _save();
    if (!mounted) return;
    _useCanvas(_newCanvas(spec), _store?.newDrawing());
  }

  Future<void> _newDrawing() async {
    _closeAll();
    final spec = await showModalBottomSheet<NewDrawingSpec>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StudioColors.of(context).sheet,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (_) => const NewDrawingSheet(),
    );
    if (spec != null) await _startNew(spec);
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
      _toast(tr('Couldn\'t open ${file.uri.pathSegments.last}: ${e.message}'));
    }
  }

  Future<void> _showGallery() async {
    final store = _store;
    if (store == null) return;
    _closeAll();
    _endTransform(apply: true);
    await _save();
    if (!mounted) return;
    final result = await Navigator.push<GalleryResult>(
      context,
      MaterialPageRoute(
        builder: (_) => GalleryPage(
          store: store,
          current: _file,
          onSettings: _showSettings,
          onCurrentMoved: _currentMoved,
          onExportAll: _exportAll,
        ),
      ),
    );
    switch (result) {
      case OpenDrawing(:final file):
        await _openDrawing(file);
      case StartDrawing(:final spec):
        await _startNew(spec);
      case ImportDrawing(:final path, :final name):
        await _importDrawing(path, name);
      case null:
        // The open drawing was deleted: show the newest one, or a fresh page.
        final c = _canvas;
        if (_file == null && c != null && mounted) {
          final left = await store.list();
          if (left.isNotEmpty) {
            await _openDrawing(left.first.file);
          } else {
            await _startNew(NewDrawingSpec(c.width, c.height, c.background));
          }
        }
    }
  }

  /// Opens a file from elsewhere as a new drawing in My drawings.
  Future<void> _importDrawing(String path, String name) async {
    final engine = _engine, store = _store;
    if (engine == null || store == null) return;
    await _save();
    try {
      final c = await engine.openCanvas(path);
      if (!mounted) {
        c.dispose();
        return;
      }
      final file = store.newDrawingNamed(name);
      _useCanvas(c, file);
      await _save(force: true);
    } on MPaintException catch (e) {
      _toast(tr('Couldn\'t open $name: ${e.message}'));
    }
  }

  /// The open drawing was renamed (to [to]) or deleted (null) in My drawings.
  void _currentMoved(File? to) {
    final c = _canvas;
    if (_recording) {
      c?.stopTimelapse();
      _recording = false;
    }
    _file = to;
    if (to != null) {
      unawaited(_store?.rememberLast(to));
      _applyTimelapse();
    }
  }

  void _showSettings() {
    _closeAll();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsPage(settings: _settings, engineAdapter: _engine?.adapterName),
      ),
    );
  }

  /// Saves a copy in the Exports folder and opens the share sheet, so the
  /// person can send it or save it where they like.
  Future<void> _export(ShareFormat format) async {
    final c = _canvas, store = _store, f = _file;
    if (c == null || store == null || f == null) return;
    if (format == ShareFormat.video) {
      await _shareVideo();
      return;
    }
    if (format == ShareFormat.spriteSheet) {
      await _shareSpriteSheet();
      return;
    }
    if (format case ShareFormat.gif || ShareFormat.apng || ShareFormat.pngFrames || ShareFormat.flipbookPdf) {
      await _shareFrames(format);
      return;
    }
    if (format == ShareFormat.animationVideo) {
      await _shareAnimation(video: true);
      return;
    }
    if (format case ShareFormat.svg || ShareFormat.vectorPdf) {
      final out = store.exportFile(f, format == ShareFormat.svg ? 'svg' : 'pdf');
      try {
        await c.exportVector(out.path);
        await SharePlus.instance.share(ShareParams(files: [XFile(out.path)]));
      } on MPaintException catch (e) {
        _toast(tr('Couldn\'t export: ${e.message}'));
      } on Object {
        _toast(tr('Saved to ${out.path}'));
      }
      return;
    }
    if (format == ShareFormat.cmykTiff) {
      final profiles = _printProfiles;
      if (profiles == null) return;
      final printer = await profiles.load();
      try {
        await _shareCmyk(await printer.cmykTiff(c.snapshot(), c.width, c.height));
      } on MPaintException catch (e) {
        _toast(tr('Couldn\'t export: ${e.message}'));
      } finally {
        printer.dispose();
      }
      return;
    }
    if (format == ShareFormat.layersPng) {
      final out = store.exportFile(f, 'zip');
      try {
        await c.exportLayers(out.path);
        await SharePlus.instance.share(ShareParams(files: [XFile(out.path, mimeType: 'application/zip')]));
      } on MPaintException catch (e) {
        _toast(tr('Couldn\'t export: ${e.message}'));
      } on Object {
        _toast(tr('Saved to ${out.path}'));
      }
      return;
    }
    final ext = switch (format) {
      ShareFormat.png || ShareFormat.pngClear => 'png',
      ShareFormat.jpeg => 'jpg',
      ShareFormat.ora => 'ora',
      ShareFormat.psd => 'psd',
      ShareFormat.layersPng => 'zip',
      ShareFormat.tiff || ShareFormat.cmykTiff => 'tif',
      ShareFormat.pdf || ShareFormat.vectorPdf => 'pdf',
      ShareFormat.svg => 'svg',
      // Animations are written by _shareFrames.
      ShareFormat.video || ShareFormat.animationVideo => 'mp4',
      ShareFormat.gif ||
      ShareFormat.apng ||
      ShareFormat.pngFrames ||
      ShareFormat.flipbookPdf ||
      ShareFormat.spriteSheet => 'gif',
    };
    final out = store.exportFile(f, ext);
    try {
      await c.save(out.path, transparent: format == ShareFormat.pngClear);
    } on MPaintException catch (e) {
      _toast(tr('Couldn\'t export: ${e.message}'));
      return;
    }
    try {
      await SharePlus.instance.share(ShareParams(files: [XFile(out.path)]));
    } on Object {
      _toast(tr('Saved to ${out.path}'));
    }
  }

  @override
  void dispose() {
    unawaited(_padHost?.stop());
    unawaited(_together?.stop());
    WidgetsBinding.instance.removeObserver(this);
    _settings.removeListener(_onSettings);
    _poll?.cancel();
    _autosave?.cancel();
    _keys.dispose();
    _shapeNoteTimer?.cancel();
    _playTimer?.cancel();
    _liqHold?.cancel();
    _refTimer?.cancel();
    _practiceTimer?.cancel();
    _refImage?.dispose();
    _navImage?.dispose();
    _navTimer?.cancel();
    _canvas?.dispose();
    _engine?.dispose();
    super.dispose();
  }

  /// For automated checks: with MPAINT_SMOKE_FILE set, the app writes how
  /// it started to that file once it has drawn, then closes.
  static final _smokeFile = Platform.environment['MPAINT_SMOKE_FILE'];
  int _smokeStage = 0;
  int _smokeStartupMs = 0;

  void _smokeReport(String line, {int code = 0}) {
    final path = _smokeFile;
    if (path == null) return;
    try {
      File(path).writeAsStringSync('$line\n');
    } on Object {
      // Nothing more to do; the check sees no file.
    }
    // Leave a few seconds to look at the window, then close.
    Timer(const Duration(seconds: 8), () => exit(code));
  }

  void _smokeStep(MPaintCanvas c, MPaintStats s) {
    if (_smokeFile == null || _smokeStage >= 2) return;
    if (_smokeStage == 0 && s.frames > 0) {
      // The first frame of the drawing is on screen: that is startup.
      _smokeStartupMs = appClock.elapsedMilliseconds;
      // Draw a test stroke across the drawing.
      _smokeStage = 1;
      c.beginStroke(layer: _layer);
      final v = Float32List(sampleStride * 40);
      for (var i = 0; i < 40; i++) {
        final t = i / 39;
        v.setAll(i * sampleStride, [
          c.width * (0.2 + 0.6 * t),
          c.height * (0.5 + 0.2 * math.sin(t * math.pi * 2)),
          1,
          0,
          0,
          i * 8.0,
          0,
        ]);
      }
      c.pushSamples(v);
      c.endStroke();
    } else if (_smokeStage == 1 && s.dabs > 0) {
      _smokeStage = 2;
      _smokeReport(
        'ok adapter="${_engine?.adapterName}" frames=${s.frames} dabs=${s.dabs} '
        'frame_ms=${s.frameMs.toStringAsFixed(1)} layers=${c.layers.length} startup_ms=$_smokeStartupMs',
      );
    }
  }

  void _tick() {
    final c = _canvas;
    if (c == null || !mounted) return;
    final s = c.stats;
    _smokeStep(c, s);
    final saved = _saving == null && _stateOf(c) == _savedState;
    setState(() {
      _stats = s;
      _saved = saved;
    });
    if (s.layersRevision != _layersRevision) {
      _layersRevision = s.layersRevision;
      _refreshLayers();
    }
    if (_tool == Tool.lines) {
      if (!_onStrokeLayer) {
        _pickTool(Tool.brush);
      } else {
        _refreshLines();
      }
    }
    // Once per drawing, say so when it nears its memory limit.
    if (!_memoryWarned && s.undoSteps > 0 && c.memory.tight) {
      _memoryWarned = true;
      _toast(tr('This drawing is near its memory limit, so only the last few steps can be undone.'));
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
    // New or removed frames show at once.
    if (_animating) _showFrames();
  }

  void _applyBrush() {
    final brush = _brush;
    // Smudging uses the brush's shape with a soft edge and a strong pull,
    // with dabs a little further apart: it carries the paint most of the way
    // along the drag, with about a third fewer GPU passes.
    _canvas?.setBrushTip(_tool == Tool.smudge ? null : _tips[_preset]);
    _canvas?.setBrush(
      _tool == Tool.smudge
          ? brush.copyWith(flow: 0.9, hardness: 0.3, grain: 0, spacing: brush.spacing < 0.12 ? 0.12 : brush.spacing)
          : _tool == Tool.clone
          ? brush.copyWith(grain: 0)
          : _pixelArt
          // Solid whole pixels: no grain, scatter or pressure fading.
          ? brush.copyWith(
              pixel: true,
              grain: 0,
              flow: 1,
              flowMin: 1,
              sizeMin: 1,
              scatter: 0,
              sizeJitter: 0,
              flowJitter: 0,
              speedSize: 0,
              speedFlow: 0,
              smoothing: 0,
            )
          : brush,
    );
  }

  void _closeAll() {
    // Closing the Adjust panel keeps what it shows.
    _adjustPreviewed = false;
    if (_panel == Panel.none && !_showMore && !_picking) return;
    setState(() {
      _panel = Panel.none;
      _showMore = false;
      _picking = false;
    });
  }

  /// The adjustment that search asked the Adjust panel to open.
  Adjustment? _adjustInitial;

  void _openAdjustment(Adjustment a) {
    _openPanel(Panel.none);
    _openPanel(Panel.adjust);
    setState(() => _adjustInitial = a);
  }

  void _openPanel(Panel p) {
    _adjustInitial = null;
    _adjustPreviewed = false;
    _adjustLayer = null;
    _adjustEditId = null;
    _adjustEditing = null;
    _adjustAsLayerDefault = false;
    _endLiquify(keep: true);
    setState(() {
      _panel = _panel == p ? Panel.none : p;
      _showMore = false;
      _picking = false;
    });
    if (_panel == p) _tipFor(p.name);
  }

  void _pickTool(Tool t) {
    _endLiquify(keep: true);
    if (t == Tool.brush && _tool == Tool.brush) {
      // On a computer the brushes are always in the side dock.
      if (_form != Form.laptop) _openPanel(Panel.brushes);
      return;
    }
    if (_tool == Tool.move && t != Tool.move) _endTransform(apply: true);
    if (t == Tool.lines && !_onStrokeLayer) {
      _startStrokeLayer();
      return;
    }
    if (t == Tool.move) {
      _startTransform();
      return;
    }
    setState(() {
      _tool = t;
      _hand = false;
      if (t != Tool.select && t != Tool.lines) _paintTool = t;
      _pickedLines = const [];
      _linesKey = '';
      _panel = Panel.none;
      _showMore = false;
      _picking = false;
    });
    _applyBrush();
    _tipFor(t.name);
  }

  bool get _onStrokeLayer => _layers.any((l) => l.id == _layer && l.strokes);

  /// Edit lines on a plain layer: adds a stroke layer above it to draw on.
  void _startStrokeLayer() {
    final c = _canvas;
    if (c == null) return;
    _addLayer();
    final id = _layer;
    if (id == null) return;
    c.setStrokeLayer(id, true);
    c.renameLayer(id, tr('Lines'));
    _refreshLayers();
    _pickTool(Tool.brush);
    _toast(tr('Added a stroke layer. Draw on it, then pick Edit lines to move, bend or recolour any line.'));
    _tipFor('strokes');
  }

  /// Reads the stroke layer's lines again when the drawing has changed.
  void _refreshLines({bool force = false}) {
    final c = _canvas, l = _layer, s = _stats;
    if (c == null || l == null || _tool != Tool.lines) return;
    final key = '$l/${s?.undoSteps}/${s?.redoSteps}/${s?.dabs}';
    if (!force && key == _linesKey) return;
    _linesKey = key;
    final lines = c.strokeOutlines(l);
    setState(() {
      _lineOutlines = lines;
      _pickedLines = [
        for (final i in _pickedLines)
          if (i < lines.length) i,
      ];
    });
  }

  /// Canvas pixels for [px] screen pixels at the current zoom.
  double _canvasPx(double px) {
    final scale = _viewKey.currentState?.view.scale ?? 1;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return px * dpr / (scale <= 0 ? 1 : scale);
  }

  /// How far along a line a bend reaches: further for a longer pull, so
  /// the line curves instead of kinking.
  double _bendReach(Offset from, Offset to) => math.max(_canvasPx(70), (to - from).distance * 1.6);

  void _editLines(MPaintStrokeEdit Function(List<int> ids) make) {
    final c = _canvas, l = _layer;
    if (c == null || l == null || _pickedLines.isEmpty) return;
    c.editStrokes(l, make(_pickedLines));
    _refreshLines(force: true);
  }

  void _onLinesDrag(Offset at, Offset delta, MPaintDragPhase phase) {
    final c = _canvas, l = _layer;
    if (c == null || l == null) return;
    switch (phase) {
      case MPaintDragPhase.start:
        final hit = c.strokeAt(l, at, tolerance: _canvasPx(12));
        setState(() {
          _lineFrom = at;
          _lineTo = at;
          if (_bendLines) {
            _bendLine = hit;
            _lineDrag = hit == null ? _LineDrag.none : _LineDrag.bend;
          } else if (hit != null) {
            if (!_pickedLines.contains(hit)) _pickedLines = [hit];
            _lineDrag = _LineDrag.move;
          } else {
            _lineDrag = _LineDrag.lasso;
            _lineLasso = [at];
          }
        });
      case MPaintDragPhase.move:
        setState(() {
          _lineTo = at;
          if (_lineDrag == _LineDrag.lasso) _lineLasso = [..._lineLasso, at];
        });
      case MPaintDragPhase.end:
      case MPaintDragPhase.cancel:
        final from = _lineFrom, to = _lineTo, drag = _lineDrag;
        setState(() {
          _lineFrom = null;
          _lineTo = null;
          _lineDrag = _LineDrag.none;
        });
        if (from == null || to == null || phase == MPaintDragPhase.cancel) return;
        final moved = (to - from).distance > _canvasPx(4);
        if (!moved) {
          // A tap picks the line under it, or nothing.
          if (!_bendLines) {
            final hit = c.strokeAt(l, from, tolerance: _canvasPx(12));
            setState(() => _pickedLines = hit == null ? const [] : [hit]);
          }
          return;
        }
        switch (drag) {
          case _LineDrag.move:
            c.editStrokes(l, MPaintStrokeEdit.move(_pickedLines, to - from));
          case _LineDrag.bend:
            final id = _bendLine;
            if (id != null) c.editStrokes(l, MPaintStrokeEdit.reshape(id, from, to, _bendReach(from, to)));
          case _LineDrag.lasso:
            setState(() => _pickedLines = c.strokesInLasso(l, _lineLasso));
          case _LineDrag.none:
            break;
        }
        _lineLasso = const [];
        _refreshLines(force: true);
    }
  }

  /// Every line faintly, the picked ones strongly, and a drag in progress.
  void _paintLines(Canvas canvas, Offset Function(Offset) toScreen) {
    final faint = Paint()
      ..color = const Color(0x991E6FD9)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final under = Paint()
      ..color = const Color(0xCCFFFFFF)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final strong = Paint()
      ..color = const Color(0xFF1E6FD9)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Path path(List<Offset> pts, Offset Function(Offset) f) {
      final p = Path();
      for (final (i, q) in pts.indexed) {
        final s = toScreen(f(q));
        i == 0 ? p.moveTo(s.dx, s.dy) : p.lineTo(s.dx, s.dy);
      }
      return p;
    }

    final from = _lineFrom, to = _lineTo;
    final shift = _lineDrag == _LineDrag.move && from != null && to != null ? to - from : Offset.zero;
    final reach = from != null && to != null ? _bendReach(from, to) : 1.0;
    for (final (i, o) in _lineOutlines.indexed) {
      if (o.erase) continue;
      final picked = _pickedLines.contains(i);
      Offset f(Offset q) {
        if (picked) return q + shift;
        if (i == _bendLine && _lineDrag == _LineDrag.bend && from != null && to != null) {
          final d = (q - from).distance;
          if (d >= reach) return q;
          final t = 1 - d / reach;
          return q + (to - from) * (t * t * (3 - 2 * t));
        }
        return q;
      }

      final bending = i == _bendLine && _lineDrag == _LineDrag.bend;
      // A bend previews smoothly with extra points between the line's own.
      final pts = bending
          ? [
              for (var k = 0; k + 1 < o.points.length; k++)
                for (var j = 0; j < 6; j++) Offset.lerp(o.points[k], o.points[k + 1], j / 6)!,
              if (o.points.isNotEmpty) o.points.last,
            ]
          : o.points;
      final p = path(pts, f);
      if (picked || bending) {
        canvas.drawPath(p, under);
        canvas.drawPath(p, strong);
      } else {
        canvas.drawPath(p, faint);
      }
    }
    if (_lineDrag == _LineDrag.lasso && _lineLasso.length > 1) {
      canvas.drawPath(path(_lineLasso, (q) => q), under);
      canvas.drawPath(path(_lineLasso, (q) => q), strong);
    }
  }

  void _pickPreset(BrushPreset p) {
    setState(() {
      _tips.remove(p);
      _preset = p;
      _tool = Tool.brush;
      _paintTool = Tool.brush;
      _panel = Panel.none;
    });
    _applyBrush();
  }

  void _pickMine(MyBrush b) {
    setState(() {
      _brushes[b.preset] = b.settings;
      if (b.tip == null) {
        _tips.remove(b.preset);
      } else {
        _tips[b.preset] = b.tip!;
      }
      _preset = b.preset;
      _tool = Tool.brush;
      _paintTool = Tool.brush;
      _panel = Panel.none;
    });
    _applyBrush();
  }

  void _deleteMine(MyBrush b) {
    _settings.myBrushes = [..._settings.myBrushes]..remove(b);
    _toast(tr('Removed ${b.name}'));
  }

  /// Saves the brush in the settings panel as one of My brushes.
  Future<void> _saveMine() async {
    final p = _settingsPreset;
    final controller = TextEditingController(text: tr('My ${presetName(p).toLowerCase()}'));
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Name this brush')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: Text(tr('Save'))),
        ],
      ),
    );
    controller.dispose();
    final n = name?.trim() ?? '';
    if (n.isEmpty || !mounted) return;
    final b = MyBrush(n, p, _brushes[p] ?? BrushSettings.preset(p), tip: _tips[p]);
    _settings.myBrushes = [..._settings.myBrushes.where((x) => x.name != n), b];
    _toast(tr('Saved $n in My brushes'));
  }

  void _setTip(BrushPreset p, MPaintBrushTip? t) {
    setState(() {
      if (t == null) {
        _tips.remove(p);
      } else {
        _tips[p] = t;
      }
    });
    if (p == _preset) _applyBrush();
  }

  /// Makes the brush in the settings panel's tip from a picture.
  Future<void> _tipFromPicture() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(label: 'Pictures', extensions: ['png', 'jpg', 'jpeg']),
      ],
    );
    if (file == null) return;
    try {
      final got = await MPaintBrushImport.read(await file.readAsBytes());
      _setTip(_settingsPreset, got.first.tip);
    } on MPaintException {
      _toast(tr('That picture has nothing to make a tip from'));
    }
  }

  /// The most brushes kept from one imported file.
  static const _maxImported = 60;

  Future<void> _importBrushes() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(
          label: 'Brushes',
          extensions: ['mpbrush', 'json', 'abr', 'brush', 'brushset', 'png', 'jpg', 'jpeg'],
        ),
      ],
    );
    if (file == null) return;
    final ext = file.name.split('.').last.toLowerCase();
    if (ext != 'mpbrush' && ext != 'json') {
      await _importOtherBrushes(file.name, await file.readAsBytes());
      return;
    }
    final got = MyBrushFile.decode(await file.readAsString());
    if (got == null || got.isEmpty) {
      _toast(tr('That file has no MPaint Studio brushes'));
      return;
    }
    final names = got.map((b) => b.name).toSet();
    _settings.myBrushes = [..._settings.myBrushes.where((b) => !names.contains(b.name)), ...got];
    _toast(tr('Added ${got.length} brushes'));
  }

  /// Photoshop and Procreate brushes, or a picture, as My brushes: each
  /// keeps its tip and spacing and starts from the ink pen's settings.
  Future<void> _importOtherBrushes(String fileName, Uint8List bytes) async {
    final List<MPaintImportedBrush> got;
    try {
      got = await MPaintBrushImport.read(bytes);
    } on MPaintException {
      _toast(tr('That file has no brushes MPaint Studio can read'));
      return;
    }
    final stem = fileName.replaceAll(RegExp(r'\.[^.]*$'), '');
    final base = BrushSettings.preset(BrushPreset.ink);
    final used = _settings.myBrushes.map((b) => b.name).toSet();
    final made = <MyBrush>[];
    for (final (i, b) in got.take(_maxImported).indexed) {
      var name = b.name.trim().isNotEmpty ? b.name.trim() : (got.length == 1 ? stem : '$stem ${i + 1}');
      if (name.length > 40) name = name.substring(0, 40);
      while (!used.add(name)) {
        name = '$name 2';
      }
      made.add(
        MyBrush(
          name,
          BrushPreset.ink,
          base.copyWith(radius: 24, spacing: (b.spacing ?? 0.2).clamp(0.02, 2.0).toDouble(), smoothing: 0.3),
          tip: b.tip,
        ),
      );
    }
    _settings.myBrushes = [..._settings.myBrushes, ...made];
    _toast(
      got.length > _maxImported
          ? tr('Added the first $_maxImported of ${got.length} brushes')
          : tr('Added ${made.length} brushes'),
    );
  }

  Future<void> _exportBrushes() async {
    final store = _store;
    if (store == null || _settings.myBrushes.isEmpty) return;
    await store.exports.create(recursive: true);
    final f = File('${store.exports.path}/My brushes.mpbrush');
    await f.writeAsString(MyBrushFile.encode(_settings.myBrushes));
    try {
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
    } on Object {
      _toast(tr('Saved to ${f.path}'));
    }
  }

  void _setBrush(BrushSettings b, [BrushPreset? p]) {
    setState(() => _brushes[p ?? _preset] = b);
    _applyBrush();
  }

  void _setColor(Color c) {
    setState(() {
      _color = c;
      // A new colour is for painting or filling, not erasing or smudging.
      if (_tool == Tool.eraser || _tool == Tool.smudge || _tool == Tool.clone) {
        _tool = Tool.brush;
        _paintTool = Tool.brush;
      }
    });
    _canvas?.color = c;
    _applyBrush();
  }

  /// Remembers a colour once it has been used in a stroke.
  void _rememberColor() {
    if (_tool != Tool.brush && _tool != Tool.fill) return;
    if (_recent.firstOrNull == _color) return;
    setState(() {
      _recent.remove(_color);
      _recent.insert(0, _color);
      if (_recent.length > 12) _recent.removeLast();
    });
  }

  void _startTransform() {
    final c = _canvas;
    if (c == null || _tool == Tool.move) return;
    c.beginTransform(layer: _layer);
    setState(() {
      _tool = Tool.move;
      _moveXf = ViewTransform.identity;
      _panel = Panel.none;
      _showMore = false;
      _picking = false;
    });
    _tipFor('move');
  }

  void _endTransform({required bool apply}) {
    if (_tool != Tool.move) return;
    _canvas?.endTransform(apply: apply);
    // Text keeps track of where it went, to be drawn there again.
    final l = _layer, t = _textOn(l);
    if (apply && l != null && t != null) _setTextPlace(l, t.spec, t.place.then(_moveXf));
    setState(() {
      _tool = _paintTool;
      // A moved selection stays selected where it went.
      if (apply) _outlines = _movedOutlines();
      _moveXf = ViewTransform.identity;
    });
    _applyBrush();
  }

  List<List<Offset>> _movedOutlines() => [
    for (final o in _outlines) [for (final p in o) _moveXf.apply(p)],
  ];

  /// Flips what is being moved across its middle.
  void _flip() {
    final c = _canvas, view = _viewKey.currentState;
    if (c == null || view == null) return;
    final b = c.selectionBounds;
    final mid = b?.center ?? Offset(c.width / 2, c.height / 2);
    final now = view.layerTransform;
    final m = now.apply(mid);
    view.setLayerTransform(now.then(ViewTransform(-1, 0, 0, 1, 2 * m.dx, 0)));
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

  void _wandAt(Offset p) {
    final c = _canvas;
    if (c == null) return;
    if (_everywhere) {
      c.selectColorRange(p, mode: _selectMode, layer: _layer, tolerance: 32, allLayers: true);
    } else {
      c.selectWand(p, mode: _selectMode, layer: _layer, tolerance: 32, allLayers: true);
    }
    setState(() {
      _outlines = c.selectionOutlines();
      if (_selectMode == SelectMode.replace) _selectMode = SelectMode.add;
    });
  }

  Future<void> _feather() async {
    final c = _canvas;
    if (c == null) return;
    var radius = 8.0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: Text(tr('Soften the edge')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('How far the edge of the selection fades out.')),
              LabeledSlider(
                label: tr('Softness'),
                value: radius,
                min: 1,
                max: 60,
                text: '${radius.round()} px',
                onChanged: (v) => set(() => radius = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Cancel'))),
            TextButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Soften'))),
          ],
        ),
      ),
    );
    if (ok != true || !mounted || !identical(_canvas, c)) return;
    c.featherSelection(radius);
    setState(() => _outlines = c.selectionOutlines());
  }

  void _gradient(Offset from, Offset to, bool done) {
    final c = _canvas;
    if (c == null) return;
    if (!done || (to - from).distance < 2) return;
    c.fillGradient(
      from,
      to,
      _color,
      _color.withValues(alpha: 0),
      kind: _fillMode == FillMode.radial ? MPaintGradientKind.radial : MPaintGradientKind.linear,
      layer: _layer,
    );
    _rememberColor();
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
      _selectMode = SelectMode.add;
    });
  }

  void _deselect() {
    _canvas?.deselect();
    setState(() {
      _outlines = const [];
      _selectMode = SelectMode.replace;
    });
  }

  /// Whether the drawing shows an adjustment that Cancel should take back.
  bool _adjustPreviewed = false;

  void _previewAdjust(MPaintFilter f) {
    final c = _canvas;
    if (c == null) return;
    if (_adjustPreviewed) c.undo();
    c.applyFilter(f, layer: _layer);
    _adjustPreviewed = true;
  }

  void _cancelAdjust() {
    final c = _canvas;
    if (c == null) return;
    if (_adjustEditId != null) {
      c.setAdjustment(_adjustEditId!, _adjustEditing, record: false);
    } else if (_adjustLayer != null) {
      // Taking back the added layer takes its changes with it.
      c.undo();
      _adjustLayer = null;
      _refreshLayers();
    } else if (_adjustPreviewed) {
      c.undo();
    }
    _adjustPreviewed = false;
    _adjustLast = null;
  }

  // An adjustment layer the Adjust panel added and is changing, or the one
  // it is editing (with how it was), and the newest change shown.
  int? _adjustLayer, _adjustEditId;
  MPaintAdjustment? _adjustEditing, _adjustLast;
  bool _adjustAsLayerDefault = false;

  void _previewAdjustLayer(MPaintAdjustment a) {
    final c = _canvas;
    if (c == null) return;
    _adjustLast = a;
    if (_adjustEditId != null) {
      c.setAdjustment(_adjustEditId!, a, record: false);
      return;
    }
    if (_adjustPreviewed) {
      c.undo();
      _adjustPreviewed = false;
    }
    if (_adjustLayer != null) {
      c.setAdjustment(_adjustLayer!, a, record: false);
      return;
    }
    final i = _layers.indexWhere((l) => l.id == _layer);
    final id = c.addAdjustmentLayer(a, index: i < 0 ? _layers.length : i + 1);
    c.renameLayer(id, tr(a.kind.label));
    _adjustLayer = id;
    _refreshLayers();
  }

  void _applyAdjust() {
    final c = _canvas;
    final id = _adjustEditId, last = _adjustLast;
    if (c != null && id != null && last != null) {
      // One undo step from how it was to how it is now.
      c.setAdjustment(id, _adjustEditing, record: false);
      c.setAdjustment(id, last, record: true);
      _adjustEditing = last;
    }
    _adjustPreviewed = false;
    _adjustLayer = null;
    _adjustLast = null;
  }

  /// Opens the Adjust panel on an adjustment layer's change.
  void _editAdjustment(int layer) {
    final a = _canvas?.adjustment(layer);
    if (a == null) return;
    _openPanel(Panel.adjust);
    setState(() {
      _adjustEditId = layer;
      _adjustEditing = a;
      _layer = layer;
    });
  }

  /// Opens the Adjust panel ready to add an adjustment layer.
  void _addAdjustment() {
    _openPanel(Panel.adjust);
    setState(() => _adjustAsLayerDefault = true);
  }

  String get _layerName {
    for (final l in _layers) {
      if (l.id == _layer) return l.name.isEmpty ? tr('Layer') : l.name;
    }
    return tr('Layer');
  }

  Widget _adjustSheet() => AdjustSheet(
    key: ValueKey((_adjustInitial, _adjustEditId, _adjustAsLayerDefault)),
    initial: _adjustInitial,
    layerName: _layerName,
    color: _color,
    onPreview: _previewAdjust,
    onApply: _applyAdjust,
    onCancel: _cancelAdjust,
    onClose: _closeAll,
    onPreviewLayer: _previewAdjustLayer,
    editing: _adjustEditing,
    asLayer: _adjustAsLayerDefault,
  );

  // Warp: a mesh or pins bending the whole layer.
  WarpState? _warp;
  bool _warpMore = false;

  @visibleForTesting
  WarpState? get debugWarp => _warp;

  @visibleForTesting
  void debugStartWarp(WarpKind kind) => _startWarp(kind);

  void _startWarp([WarpKind kind = WarpKind.mesh]) {
    final c = _canvas, l = _layer ?? _layers.lastOrNull?.id;
    if (c == null || l == null) return;
    if (_tool == Tool.move) _endTransform(apply: true);
    if (_liquifying) _endLiquify(keep: true);
    _stopPlaying();
    if (!c.liquifyBegin(l)) {
      _toast(tr('Pick a layer to warp'));
      return;
    }
    // The mesh sits a little inside the drawing.
    final w = c.width.toDouble(), h = c.height.toDouble();
    setState(() {
      _warp = WarpState(kind, Rect.fromLTRB(w * 0.1, h * 0.1, w * 0.9, h * 0.9));
      _panel = Panel.none;
      _showMore = false;
      _picking = false;
    });
    _tipFor('warp');
  }

  void _sendWarp() {
    final c = _canvas, wp = _warp;
    if (c == null || wp == null) return;
    switch (wp.kind) {
      case WarpKind.mesh:
        c.liquifyMesh(wp.box, wp.cols, wp.rows, wp.mesh);
      case WarpKind.pins:
        c.liquifyPins(wp.pinsFrom, wp.pinsTo);
      case WarpKind.perspective:
        c.liquifyPerspective(wp.boxCorners, wp.corners);
    }
  }

  void _endWarp({required bool keep}) {
    final wp = _warp;
    if (wp == null) return;
    _canvas?.liquifyEnd(keep: keep && wp.changed);
    setState(() {
      _warp = null;
      _warpMore = false;
    });
    _refreshReferenceSoon();
  }

  // Paper: the surface every brush picks up, kept with the drawing.
  PaperChoice get _paper => PaperChoice.fromNotes(_notes['paper']);

  void _setPaper(PaperChoice p) {
    final c = _canvas;
    if (c == null) return;
    _notes['paper'] = p.toNotes();
    _writeNotes();
    p.applyTo(c);
    setState(() {});
  }

  // The pen and shapes tool.
  ShapeState? _shape;
  bool _shapeMore = false;
  ShapeKind _lastShape = ShapeKind.pen;

  @visibleForTesting
  ShapeState? get debugShape => _shape;

  @visibleForTesting
  void debugStartShapes(ShapeKind kind) {
    _startShapes();
    _shape?.kind = kind;
  }

  @visibleForTesting
  Future<void> debugEndShapes() => _endShapesAsync(keep: true);

  void _startShapes() {
    if (_canvas == null) return;
    if (_tool == Tool.move) _endTransform(apply: true);
    if (_liquifying) _endLiquify(keep: true);
    if (_warp != null) _endWarp(keep: true);
    _stopPlaying();
    setState(() {
      _shape = ShapeState(_lastShape);
      _panel = Panel.none;
      _showMore = false;
      _picking = false;
    });
    _tipFor('shapes');
  }

  void _endShapes({required bool keep}) => unawaited(_endShapesAsync(keep: keep));

  /// Keeps what was drawn with the pen and closes the tool.
  Future<void> _endShapesAsync({required bool keep}) async {
    final s = _shape;
    if (s == null) return;
    if (keep && s.kind == ShapeKind.pen && !s.isEmpty) await _commitShape(s);
    _lastShape = s.kind;
    if (!mounted) return;
    setState(() {
      _shape = null;
      _shapeMore = false;
    });
  }

  void _onShapeDrag(Offset at, Offset delta, MPaintDragPhase phase) {
    final s = _shape;
    if (s == null) return;
    final scale = _viewKey.currentState?.view.scale ?? 1;
    switch (phase) {
      case MPaintDragPhase.start:
        s.down(at, 24 / scale);
      case MPaintDragPhase.move:
        s.move(at);
      case MPaintDragPhase.end:
        // A dragged-out shape goes in straight away, and the tool stays on
        // for the next one.
        if (s.up()) unawaited(_commitShape(s).then((_) => mounted ? setState(s.clear) : null));
      case MPaintDragPhase.cancel:
        s
          ..up()
          ..from = null
          ..to = null;
    }
    setState(() {});
  }

  /// Draws the shape's lines with the brush on a stroke layer (adding one
  /// if the layer in use isn't), and its fill on a layer under that.
  Future<void> _commitShape(ShapeState s) async {
    final c = _canvas;
    if (c == null) return;
    final lines = s.outlines();
    if (lines.isEmpty) return;
    final fill = s.fill && s.kind != ShapeKind.line ? s.fillPath() : null;
    if (!_onStrokeLayer) {
      final id = c.addLayer(index: _layerIndex + 1);
      c.setStrokeLayer(id, true);
      c.renameLayer(id, tr('Shapes'));
      _layer = id;
      _refreshLayers();
    }
    final layer = _layer;
    if (layer == null) return;
    if (fill != null) {
      final color = _color;
      final px = await renderLayer(
        Size(c.width.toDouble(), c.height.toDouble()),
        (canvas) => canvas.drawPath(fill, Paint()..color = color),
      );
      if (px == null || !mounted || !identical(_canvas, c)) return;
      final under = c.addLayer(index: _layerIndex);
      c.renameLayer(under, tr('Shape fill'));
      c.pasteRgba(px.rgba, px.width, px.height, layer: under);
      _layer = layer;
      _refreshLayers();
    }
    // Sharp corners: no smoothing while the lines go in.
    c.setBrush(_brush.copyWith(smoothing: 0));
    for (final (pts, _) in lines) {
      c.beginStroke(layer: layer);
      final v = Float32List(pts.length * sampleStride);
      var t = 0.0;
      for (final (i, p) in pts.indexed) {
        if (i > 0) t += (p - pts[i - 1]).distance / 2;
        v.setAll(i * sampleStride, [p.dx, p.dy, 1, 0, 0, t, SampleKind.mouse.toDouble()]);
      }
      c.pushSamples(v);
      c.endStroke();
    }
    _applyBrush();
    if (mounted) setState(() {});
  }

  int get _layerIndex => math.max(0, _layers.indexWhere((l) => l.id == _layer));

  void _onWarpDrag(Offset at, Offset delta, MPaintDragPhase phase) {
    final wp = _warp;
    if (wp == null) return;
    final scale = _viewKey.currentState?.view.scale ?? 1;
    final send = switch (phase) {
      MPaintDragPhase.start => wp.down(at, 28 / scale),
      MPaintDragPhase.move => wp.move(at),
      _ => wp.up(),
    };
    if (send) _sendWarp();
    setState(() {});
  }

  // Pixel art: whole-pixel brushes, sharp pixels when zoomed in and a grid.
  bool get _pixelArt => _notes['pixelArt'] == true;

  void _setPixelArt(bool on) {
    final c = _canvas;
    if (c == null) return;
    _notes['pixelArt'] = on ? true : null;
    _writeNotes();
    c.pixelView = on;
    // Start at one pixel.
    if (on) _brushes[_preset] = _brush.copyWith(radius: 0.5);
    setState(() {});
    _applyBrush();
    if (on) _tipFor('pixel');
  }

  /// A thin grid over every drawing pixel once they are big enough to see.
  void _paintPixelGrid(Canvas canvas, Offset Function(Offset) toScreen) {
    final c = _canvas;
    final scale = _viewKey.currentState?.view.scale ?? 1;
    if (c == null || scale < 8) return;
    final size = _viewKey.currentContext?.size;
    if (size == null) return;
    // The drawing pixels that are on screen.
    final back = _viewKey.currentState?.view.inverse();
    if (back == null) return;
    final corners = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ].map(back.apply).toList();
    final x0 = corners.map((p) => p.dx).reduce(math.min).floor().clamp(0, c.width);
    final x1 = corners.map((p) => p.dx).reduce(math.max).ceil().clamp(0, c.width);
    final y0 = corners.map((p) => p.dy).reduce(math.min).floor().clamp(0, c.height);
    final y1 = corners.map((p) => p.dy).reduce(math.max).ceil().clamp(0, c.height);
    if ((x1 - x0) * (y1 - y0) > 40000) return;
    final line = Paint()
      ..color = Color.fromARGB(((scale - 8) * 6).clamp(20, 70).round(), 0, 0, 0)
      ..strokeWidth = 1;
    for (var x = x0; x <= x1; x++) {
      canvas.drawLine(
        toScreen(Offset(x.toDouble(), y0.toDouble())),
        toScreen(Offset(x.toDouble(), y1.toDouble())),
        line,
      );
    }
    for (var y = y0; y <= y1; y++) {
      canvas.drawLine(
        toScreen(Offset(x0.toDouble(), y.toDouble())),
        toScreen(Offset(x1.toDouble(), y.toDouble())),
        line,
      );
    }
  }

  void _paintOverlay(Canvas canvas, Offset Function(Offset) toScreen) {
    if (_pixelArt) _paintPixelGrid(canvas, toScreen);
    if (_tool == Tool.lines) _paintLines(canvas, toScreen);
    _warp?.paint(canvas, toScreen);
    _shape?.paint(canvas, toScreen, _color);
    final i = _drillScores.length;
    if (_practiceKind != null && i < _drills.length) {
      _drills[i].paint(canvas, toScreen, StudioColors.of(context).accent);
    }
  }

  void _startLiquify() {
    final c = _canvas, l = _layer ?? _layers.lastOrNull?.id;
    if (c == null || l == null) return;
    if (_tool == Tool.move) _endTransform(apply: true);
    _stopPlaying();
    if (!c.liquifyBegin(l)) {
      _toast(tr('Pick a layer to liquify'));
      return;
    }
    setState(() {
      _liquifying = true;
      _panel = Panel.none;
      _showMore = false;
      _picking = false;
      _liqSize = _liqSize.clamp(8, _liqMaxSize);
    });
    _tipFor('liquify');
  }

  double get _liqMaxSize => ((_canvas?.width ?? 1000) / 3).clamp(40, 600).toDouble();

  void _endLiquify({required bool keep}) {
    if (!_liquifying) return;
    _liqHold?.cancel();
    _liqHold = null;
    _canvas?.liquifyEnd(keep: keep);
    setState(() => _liquifying = false);
    _refreshReferenceSoon();
  }

  void _liquifyOnce(Offset at, Offset delta) =>
      _canvas?.liquify(at, delta, radius: _liqSize, strength: _liqStrength, mode: _liqMode);

  void _onLiquifyDrag(Offset at, Offset delta, MPaintDragPhase phase) {
    switch (phase) {
      case MPaintDragPhase.start:
        _liqAt = at;
        _liqHold?.cancel();
        // Twirl, pinch, swell and restore keep working while the pen rests.
        if (_liqMode != MPaintLiquifyMode.push) {
          _liquifyOnce(at, Offset.zero);
          _liqHold = Timer.periodic(const Duration(milliseconds: 40), (_) => _liquifyOnce(_liqAt, Offset.zero));
        }
      case MPaintDragPhase.move:
        _liqAt = at;
        if (_liqMode == MPaintLiquifyMode.push) _liquifyOnce(at, delta);
      case MPaintDragPhase.end || MPaintDragPhase.cancel:
        _liqHold?.cancel();
        _liqHold = null;
    }
  }

  void _openPractice() {
    if (_practiceKind != null) return;
    _closeAll();
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: StudioColors.of(context).sheet,
        builder: (sheet) => PracticeSheet(
          onStart: (kind, seconds) {
            Navigator.pop(sheet);
            _startPractice(kind, seconds);
          },
        ),
      ),
    );
  }

  void _startPractice(PracticeKind kind, int seconds) {
    final c = _canvas;
    if (c == null) return;
    if (_tool == Tool.move) _endTransform(apply: true);
    _stopPlaying();
    setState(() {
      _practiceKind = kind;
      _practiceSeconds = seconds;
      _practiceCount = 0;
      _practicePaused = false;
      _drillScores.clear();
      _drillStroke = null;
      _panel = Panel.none;
    });
    if (kind == PracticeKind.gesture) {
      unawaited(_nextPose());
    } else {
      final id = c.addLayer(index: _layers.length);
      c.renameLayer(id, tr(kind == PracticeKind.lines ? 'Line practice' : 'Ellipse practice'));
      _refreshLayers();
      setState(() {
        _layer = id;
        _practiceLayer = id;
        _drills = makeDrills(kind, Size(c.width.toDouble(), c.height.toDouble()), math.Random());
      });
    }
  }

  /// A fresh pose in the reference window and a fresh layer to draw it on.
  Future<void> _nextPose() async {
    final c = _canvas;
    if (c == null || _practiceKind != PracticeKind.gesture) return;
    _practiceTimer?.cancel();
    final img = await poseImage(randomPose(math.Random()));
    if (!mounted || _practiceKind != PracticeKind.gesture || !identical(_canvas, c)) {
      img.dispose();
      return;
    }
    final id = c.addLayer(index: _layers.length);
    _practiceCount++;
    c.renameLayer(id, '${tr('Pose')} $_practiceCount');
    _refreshLayers();
    final old = _refImage;
    setState(() {
      _layer = id;
      _practiceLayer = id;
      _refImage = img;
      _refIsDrawing = false;
      _refOpen = true;
      _practiceLeft = _practiceSeconds;
      _practicePaused = false;
    });
    old?.dispose();
    _practiceTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _practicePaused) return;
      if (_practiceLeft <= 1) {
        unawaited(_nextPose());
      } else {
        setState(() => _practiceLeft--);
      }
    });
  }

  void _stopPractice() {
    final kind = _practiceKind;
    if (kind == null) return;
    _practiceTimer?.cancel();
    _practiceTimer = null;
    final scores = List.of(_drillScores);
    setState(() {
      _practiceKind = null;
      _drills = const [];
      _drillStroke = null;
      if (kind == PracticeKind.gesture) _refOpen = false;
    });
    if (kind == PracticeKind.gesture) {
      _toast(_practiceCount == 1 ? tr('You drew 1 pose') : tr('You drew $_practiceCount poses'));
    } else if (scores.isNotEmpty) {
      final avg = (scores.reduce((a, b) => a + b) / scores.length).round();
      _toast(tr('Done: ${scores.length} drawn, average score $avg'));
    }
  }

  /// A drill stroke: drawn with the brush in use, then scored against the
  /// target and the next target shown.
  void _onDrillDrag(Offset at, Offset delta, MPaintDragPhase phase) {
    final c = _canvas, layer = _practiceLayer;
    if (c == null || layer == null || _drills.isEmpty) return;
    final t = DateTime.now().millisecondsSinceEpoch % 1000000;
    Float32List sample(Offset p) => Float32List.fromList([p.dx, p.dy, 0.7, 0, 0, t.toDouble(), 0]);
    switch (phase) {
      case MPaintDragPhase.start:
        _drillStroke = [at];
        c.beginStroke(layer: layer);
        c.pushSamples(sample(at));
      case MPaintDragPhase.move:
        _drillStroke?.add(at);
        c.pushSamples(sample(at));
      case MPaintDragPhase.end || MPaintDragPhase.cancel:
        final stroke = _drillStroke;
        _drillStroke = null;
        if (phase == MPaintDragPhase.cancel || stroke == null) {
          c.cancelStroke();
          return;
        }
        c.endStroke();
        final i = _drillScores.length;
        if (i >= _drills.length) return;
        setState(() => _drillScores.add(_drills[i].score(stroke)));
        if (_drillScores.length >= _drills.length) _stopPractice();
    }
  }

  @visibleForTesting
  void debugStartPractice(PracticeKind kind, {int seconds = 60}) => _startPractice(kind, seconds);

  @visibleForTesting
  List<int> get debugDrillScores => _drillScores;

  @visibleForTesting
  List<DrillTarget> get debugDrills => _drills;

  @visibleForTesting
  void debugDrillDrag(Offset at, MPaintDragPhase phase) => _onDrillDrag(at, Offset.zero, phase);

  @visibleForTesting
  void debugStopPractice() => _stopPractice();

  /// The bar at the top while practising, in place of the hint.
  Widget _hintOr(String hint) => _practiceKind == null
      ? HintChip(hint)
      : PracticeBar(
          text: _practiceText,
          onStop: _stopPractice,
          onNext: _practiceKind == PracticeKind.gesture ? () => unawaited(_nextPose()) : null,
          paused: _practicePaused,
          onPause: _practiceKind == PracticeKind.gesture
              ? () => setState(() => _practicePaused = !_practicePaused)
              : null,
        );

  String get _practiceText {
    final kind = _practiceKind;
    if (kind == null) return '';
    if (kind == PracticeKind.gesture) {
      final m = _practiceLeft ~/ 60, sec = (_practiceLeft % 60).toString().padLeft(2, '0');
      return '${tr('Pose')} $_practiceCount · $m:$sec';
    }
    final last = _drillScores.isEmpty ? '' : ' · ${_drillScores.last}';
    return '${math.min(_drillScores.length + 1, _drills.length)} / ${_drills.length}$last';
  }

  void _openReference() {
    setState(() {
      _refOpen = !_refOpen;
      _showMore = false;
    });
    if (_refOpen && (_refIsDrawing || _refImage == null)) unawaited(_showDrawingAsReference());
  }

  Future<void> _showDrawingAsReference() async {
    final c = _canvas;
    if (c == null) return;
    _refIsDrawing = true;
    final img = await imageFromRgba(c.snapshot(), c.width, c.height);
    if (!mounted || !_refOpen || !_refIsDrawing) {
      img.dispose();
      return;
    }
    final old = _refImage;
    setState(() => _refImage = img);
    old?.dispose();
  }

  /// Keeps a reference of the drawing itself up to date, a moment after a change.
  void _refreshReferenceSoon() {
    if (_navOpen) {
      _navTimer?.cancel();
      _navTimer = Timer(const Duration(milliseconds: 500), () => unawaited(_refreshNavigator()));
    }
    if (!_refOpen || !_refIsDrawing) return;
    _refTimer?.cancel();
    _refTimer = Timer(const Duration(milliseconds: 700), () => unawaited(_showDrawingAsReference()));
  }

  Future<void> _pickReferencePicture() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(label: 'Pictures', extensions: ['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp']),
      ],
    );
    if (file == null) return;
    final decoded = await decodePicture(await file.readAsBytes(), maxWidth: 1024, maxHeight: 1024);
    if (decoded == null) {
      _toast(tr('Couldn\'t open that picture'));
      return;
    }
    final img = await imageFromRgba(decoded.rgba, decoded.width, decoded.height, maxSide: 1024);
    if (!mounted) {
      img.dispose();
      return;
    }
    final old = _refImage;
    setState(() {
      _refIsDrawing = false;
      _refImage = img;
      _refOpen = true;
    });
    old?.dispose();
  }

  void _openNavigator() {
    setState(() {
      _navOpen = !_navOpen;
      _showMore = false;
    });
    if (_navOpen) unawaited(_refreshNavigator());
  }

  Future<void> _refreshNavigator() async {
    final c = _canvas;
    if (c == null || !_navOpen) return;
    final img = await imageFromRgba(c.snapshot(), c.width, c.height, maxSide: 440);
    if (!mounted || !_navOpen) {
      img.dispose();
      return;
    }
    final old = _navImage;
    setState(() => _navImage = img);
    old?.dispose();
  }

  /// Centres the view on [p], a point of the drawing in canvas pixels.
  void _centreOn(Offset p) {
    final st = _viewKey.currentState, box = _viewKey.currentContext?.size;
    if (st == null || box == null) return;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final t = st.view, now = t.apply(p);
    final mid = Offset(box.width, box.height) * dpr / 2;
    st.view = t.then(ViewTransform(1, 0, 0, 1, mid.dx - now.dx, mid.dy - now.dy));
    setState(() {});
  }

  /// The drawing area's size from its last layout.
  Size get _viewportSize {
    final box = _viewKey.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size : Size.zero;
  }

  Widget _navigatorWindow(Rect area) {
    final c = _canvas;
    final st = _viewKey.currentState;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final v = st?.view ?? ViewTransform.identity;
    return NavigatorWindow(
      image: _navImage,
      canvasSize: Size((c?.width ?? 1).toDouble(), (c?.height ?? 1).toDouble()),
      view: ViewTransform(v.a / dpr, v.b / dpr, v.c / dpr, v.d / dpr, v.tx / dpr, v.ty / dpr),
      viewport: _viewportSize,
      area: area,
      locked: _viewLocked,
      onMoveTo: _centreOn,
      onLock: (v) => setState(() => _viewLocked = v),
      onFit: () {
        _viewKey.currentState?.fit();
        setState(() {});
      },
      onClose: () => setState(() => _navOpen = false),
    );
  }

  Widget _referenceWindow(Rect area) => ReferenceWindow(
    image: _refImage,
    showingDrawing: _refIsDrawing,
    area: area,
    onPicture: () => unawaited(_pickReferencePicture()),
    onDrawing: () => unawaited(_showDrawingAsReference()),
    onClose: () => setState(() => _refOpen = false),
  );

  // Storyboard: the animation's frames as panels, with shot notes and how
  // long each one lasts.
  StoryNotes get _story => StoryNotes.parse(_notes['story']);
  Map<int, File> _storyThumbs = const {};
  Directory? _storyThumbDir;

  void _setShot(int layer, ShotNote note) {
    final s = _story;
    s.shots[layer] = note;
    _notes['story'] = s.toJson();
    _writeNotes();
    setState(() {});
  }

  /// Opens the storyboard, showing one panel at a time.
  void _openStoryboard() {
    _openPanel(Panel.storyboard);
    if (_panel != Panel.storyboard) return;
    if (!_animating) {
      _stopPlaying();
      setState(() => _animating = true);
      _showFrames();
    }
    unawaited(_refreshStoryThumbs());
  }

  /// Small pictures of the panels for the storyboard sheet.
  Future<void> _refreshStoryThumbs() async {
    final c = _canvas, store = _store;
    if (c == null || store == null || _frames.isEmpty) return;
    final ids = [for (final l in _frames) l.id];
    final dir = Directory('${store.exports.path}/.story-${DateTime.now().microsecondsSinceEpoch}');
    try {
      await c.exportAnimation(dir.path, ids, fps: 1, maxSide: 240);
    } on MPaintException {
      return;
    }
    final paths = MPaintCanvas.timelapseFrames(dir.path);
    if (!mounted || !identical(_canvas, c)) return;
    final old = _storyThumbDir;
    setState(() {
      _storyThumbDir = dir;
      _storyThumbs = {
        for (final (i, id) in ids.indexed)
          if (i < paths.length) id: File(paths[i].path),
      };
    });
    if (old != null) unawaited(old.delete(recursive: true).then((_) {}, onError: (_) {}));
  }

  Widget _storyboardSheet() => StoryboardSheet(
    panels: [for (final (i, l) in _frames.indexed) (l.id, l.name.isEmpty ? tr('Shot ${i + 1}') : l.name)],
    notes: _story,
    current: _layer,
    thumbs: _storyThumbs,
    hasSound: _sound != null,
    onSound: () => unawaited(_pickSound()),
    onPick: (id) {
      setState(() => _layer = id);
      _showFrames();
    },
    onNote: _setShot,
    onAdd: () {
      // A new panel goes after the last one.
      final c = _canvas;
      if (c == null) return;
      final id = c.addLayer();
      c.renameLayer(id, tr('Shot ${_frames.length + 1}'));
      setState(() => _layer = id);
      _refreshLayers();
      _showFrames();
      unawaited(_refreshStoryThumbs());
    },
    onVideo: () => unawaited(_shareAnimatic()),
    onBoard: () => unawaited(_shareBoard()),
    onClose: _closeAll,
  );

  /// The storyboard as a rough video: each panel held for its time, with
  /// the sound under it.
  @visibleForTesting
  Future<File?> debugMakeAnimatic() => _makeAnimatic();

  Future<File?> _makeAnimatic() async {
    final c = _canvas, store = _store, f = _file;
    if (c == null || store == null || f == null || _frames.isEmpty) return null;
    final ids = [for (final l in _frames) l.id], story = _story;
    final dir = Directory('${store.exports.path}/.animatic');
    if (dir.existsSync()) await dir.delete(recursive: true);
    await c.exportAnimation(dir.path, ids, fps: animaticFps.toDouble(), maxSide: 1080);
    final paths = [for (final p in MPaintCanvas.timelapseFrames(dir.path)) p.path];
    final out = store.exportFile(f, 'mp4');
    final ok = await MPaintTimelapse.encodeVideo(
      frames: animaticFrames(paths, [for (final id in ids) story[id].seconds]),
      output: out.path,
      fps: animaticFps,
      holdLast: 0,
      audio: _sound?.path,
      audioStart: _sound?.offset ?? Duration.zero,
    );
    return ok ? out : null;
  }

  Future<void> _shareAnimatic() async {
    try {
      final out = await _makeAnimatic();
      if (out == null) {
        _toast(tr('Couldn\'t make the video on this device'));
        return;
      }
      await SharePlus.instance.share(ShareParams(files: [XFile(out.path, mimeType: 'video/mp4')]));
    } on MPaintException catch (e) {
      _toast(tr('Couldn\'t export: ${e.message}'));
    } on Object catch (e) {
      _toast(tr('Couldn\'t share: $e'));
    }
  }

  /// The storyboard as one page: every panel with its number, time and note.
  @visibleForTesting
  Future<File?> debugMakeBoard() => _makeBoard();

  Future<File?> _makeBoard() async {
    final c = _canvas, store = _store, f = _file;
    if (c == null || store == null || f == null || _frames.isEmpty) return null;
    final ids = [for (final l in _frames) l.id], story = _story;
    final dir = Directory('${store.exports.path}/.board');
    if (dir.existsSync()) await dir.delete(recursive: true);
    await c.exportAnimation(dir.path, ids, fps: 1, maxSide: 960);
    final pictures = [for (final p in MPaintCanvas.timelapseFrames(dir.path)) await File(p.path).readAsBytes()];
    final png = await composeBoard(title: _title, pictures: pictures, notes: [for (final id in ids) story[id]]);
    final out = store.exportFile(f, 'storyboard.png');
    await out.writeAsBytes(png, flush: true);
    return out;
  }

  Future<void> _shareBoard() async {
    try {
      final out = await _makeBoard();
      if (out == null) return;
      await SharePlus.instance.share(ShareParams(files: [XFile(out.path, mimeType: 'image/png')]));
    } on MPaintException catch (e) {
      _toast(tr('Couldn\'t export: ${e.message}'));
    } on Object catch (e) {
      _toast(tr('Couldn\'t share: $e'));
    }
  }

  /// The animation's frames: the layers, without layer masks.
  List<MPaintLayer> get _frames => [
    for (final l in _layers)
      if (!l.mask) l,
  ];

  /// The frame being drawn on: the layer picked, or the one its mask is on.
  int get _frameIndex {
    final i = _frameIndexOf(_layer);
    return i < 0 ? 0 : i;
  }

  int _frameIndexOf(int? id) {
    final at = _layers.indexWhere((l) => l.id == id);
    if (at < 0) return -1;
    final own = _layers[at].mask && at > 0 ? _layers[at - 1].id : id;
    return _frames.indexWhere((l) => l.id == own);
  }

  /// Tells the engine which frames to show: the current one with its
  /// neighbours as onion skins (earlier ones red, later ones green), or
  /// only the frame playing.
  void _showFrames() {
    final c = _canvas;
    if (c == null) return;
    if (!_animating || _frames.isEmpty) {
      c.setFrames(null);
      return;
    }
    if (_playing) {
      c.setFrames([MPaintFrameShow(_frames[_playFrame.clamp(0, _frames.length - 1)].id)]);
      return;
    }
    final i = _frameIndexOf(_layer);
    // A frame just added isn't in the list yet; the next tick shows it.
    if (i < 0) return;
    c.setFrames([
      if (_onion && i > 0)
        MPaintFrameShow(_frames[i - 1].id, opacity: 0.5, tint: const Color(0xFFE5484D), tintAmount: 0.85),
      if (_onion && i > 1)
        MPaintFrameShow(_frames[i - 2].id, opacity: 0.22, tint: const Color(0xFFE5484D), tintAmount: 0.85),
      MPaintFrameShow(_frames[i].id),
      if (_onion && i + 1 < _frames.length)
        MPaintFrameShow(_frames[i + 1].id, opacity: 0.4, tint: const Color(0xFF2A9D5C), tintAmount: 0.85),
    ]);
  }

  void _setAnimating(bool on) {
    _stopPlaying();
    setState(() {
      _animating = on;
      _panel = Panel.none;
      _showMore = false;
    });
    _showFrames();
    if (on) _tipFor('animation');
  }

  /// Gaps a fill closes: about a 256th of the drawing's longer side.
  void _applyFillGap() {
    final c = _canvas;
    if (c == null) return;
    c.fillGap = _settings.closeGaps ? (math.max(c.width, c.height) / 256).round().clamp(4, 24) : 0;
  }

  void _stopPlaying() {
    _playTimer?.cancel();
    _playTimer = null;
    if (_playing) {
      setState(() => _playing = false);
      if (_sound != null) unawaited(MPaintSound.stop());
    }
  }

  Directory? get _soundsDir {
    final store = _store;
    return store == null ? null : Directory('${store.drawings.path}/.sounds');
  }

  /// The sound the drawing's notes name, if its file is still there.
  Future<void> _loadSound() async {
    final note = _notes['sound'], dir = _soundsDir;
    if (note is! Map || dir == null) return;
    final file = note['file'], name = note['name'], offset = note['offsetMs'];
    if (file is! String || file.contains('/') || file.contains('\\')) return;
    final path = '${dir.path}/$file';
    if (!File(path).existsSync()) return;
    final info = await MPaintSound.info(path);
    if (!mounted) return;
    setState(() {
      _sound = AnimationSound(
        path: path,
        name: name is String ? name : file,
        info: info,
        offset: Duration(milliseconds: offset is int ? offset : 0),
      );
    });
  }

  void _saveSoundNote() {
    final s = _sound;
    _notes['sound'] = s == null
        ? null
        : {'file': s.path.split('/').last, 'name': s.name, 'offsetMs': s.offset.inMilliseconds};
    _writeNotes();
  }

  /// Picks a sound to play under the animation; it is kept with the app's
  /// drawings and named in the drawing's notes.
  Future<void> _pickSound() async {
    final dir = _soundsDir;
    if (dir == null) return;
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(label: 'Sounds', extensions: ['mp3', 'm4a', 'aac', 'wav']),
      ],
    );
    if (file == null) return;
    final ext = file.name.contains('.') ? file.name.split('.').last.toLowerCase() : 'm4a';
    await dir.create(recursive: true);
    final kept = File('${dir.path}/${DateTime.now().microsecondsSinceEpoch}.$ext');
    await kept.writeAsBytes(await file.readAsBytes(), flush: true);
    final info = await MPaintSound.info(kept.path);
    if (!mounted) return;
    final old = _sound;
    setState(() => _sound = AnimationSound(path: kept.path, name: file.name, info: info));
    _saveSoundNote();
    if (old != null) unawaited(File(old.path).delete().then((_) {}, onError: (_) {}));
    if (info == null) _toast(tr('Couldn\'t read that sound here; it still plays on phones, tablets and Macs'));
    _tipFor('sound');
  }

  /// The animation bar, with the sound's strip above it when there is one.
  Widget _withSound(Widget bar, double maxWidth) {
    final s = _sound;
    if (s == null) return bar;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        SoundStrip(
          sound: s,
          frames: _frames.length,
          fps: _fps,
          current: _playing ? _playFrame : _frameIndex,
          canPlay: MPaintSound.canPlay,
          maxWidth: maxWidth,
          onFrame: _pickFrame,
          onOffset: (d) {
            setState(() => _sound = s.withOffset(d));
            _saveSoundNote();
          },
          onRemove: _removeSound,
        ),
        bar,
      ],
    );
  }

  void _removeSound() {
    final s = _sound;
    if (s == null) return;
    _stopPlaying();
    setState(() => _sound = null);
    _saveSoundNote();
    unawaited(File(s.path).delete().then((_) {}, onError: (_) {}));
  }

  void _togglePlay() {
    if (_playing) {
      _stopPlaying();
      _showFrames();
      return;
    }
    if (_frames.length < 2) return;
    setState(() {
      _playing = true;
      _playFrame = _frameIndex;
    });
    _showFrames();
    final sound = _sound;
    if (sound != null) unawaited(MPaintSound.play(sound.path, from: sound.at(_playFrame, _fps)));
    _playTimer = Timer.periodic(Duration(milliseconds: (1000 / _fps).round()), (_) {
      if (!mounted || _frames.isEmpty) return;
      setState(() => _playFrame = (_playFrame + 1) % _frames.length);
      _showFrames();
      // Each time round, the sound starts again with frame 1.
      final s = _sound;
      if (_playFrame == 0 && s != null) unawaited(MPaintSound.play(s.path, from: s.offset));
    });
  }

  void _pickFrame(int i) {
    if (i < 0 || i >= _frames.length) return;
    _stopPlaying();
    setState(() => _layer = _frames[i].id);
    _showFrames();
  }

  void _addFrame({bool copy = false}) {
    _stopPlaying();
    if (copy) {
      _duplicateLayer();
    } else {
      _addLayer();
    }
    // The layer list catches up on the next tick, which shows the frames.
  }

  void _cycleFps() {
    const speeds = [4, 6, 8, 12, 24];
    final next = speeds[(speeds.indexOf(_fps) + 1) % speeds.length];
    final wasPlaying = _playing;
    _stopPlaying();
    setState(() => _fps = next);
    if (wasPlaying) _togglePlay();
  }

  /// The animation as a GIF, an animated PNG, numbered PNGs in a zip or a
  /// flipbook PDF.
  Future<void> _shareFrames(ShareFormat format) async {
    final c = _canvas, store = _store, f = _file;
    if (c == null || store == null || f == null || _frames.isEmpty) return;
    final frames = [for (final l in _frames) l.id];
    final (ext, mime, side) = switch (format) {
      ShareFormat.apng => ('png', 'image/apng', 1080),
      ShareFormat.pngFrames => ('zip', 'application/zip', 2048),
      ShareFormat.flipbookPdf => ('pdf', 'application/pdf', 2048),
      _ => ('gif', 'image/gif', 720),
    };
    try {
      final out = store.exportFile(f, ext);
      await c.exportAnimation(out.path, frames, fps: _fps.toDouble(), maxSide: side);
      await SharePlus.instance.share(ShareParams(files: [XFile(out.path, mimeType: mime)]));
    } on MPaintException catch (e) {
      _toast(tr('Couldn\'t export: ${e.message}'));
    } on Object catch (e) {
      _toast(tr('Couldn\'t share: $e'));
    }
  }

  /// Every frame side by side on one PNG at full size, with the JSON frame
  /// list game engines read.
  Future<void> _shareSpriteSheet() async {
    final c = _canvas, store = _store, f = _file;
    if (c == null || store == null || f == null || _frames.isEmpty) return;
    try {
      final dir = Directory('${store.exports.path}/.sprites');
      if (dir.existsSync()) await dir.delete(recursive: true);
      await c.exportAnimation(
        dir.path,
        [for (final l in _frames) l.id],
        fps: _fps.toDouble(),
        maxSide: math.max(c.width, c.height),
      );
      final frames = [for (final p in MPaintCanvas.timelapseFrames(dir.path)) await File(p.path).readAsBytes()];
      final png = store.exportFile(f, 'sprites.png'), json = store.exportFile(f, 'sprites.json');
      await png.writeAsBytes(await composeSpriteSheet(frames), flush: true);
      await json.writeAsString(
        spriteJson(
          image: png.uri.pathSegments.last,
          frames: frames.length,
          width: c.width,
          height: c.height,
          fps: _fps.toDouble(),
        ),
        flush: true,
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(png.path, mimeType: 'image/png'),
            XFile(json.path, mimeType: 'application/json'),
          ],
        ),
      );
    } on MPaintException catch (e) {
      _toast(tr('Couldn\'t export: ${e.message}'));
    } on Object catch (e) {
      _toast(tr('Couldn\'t share: $e'));
    }
  }

  Future<void> _shareAnimation({required bool video}) async {
    final c = _canvas, store = _store, f = _file;
    if (c == null || store == null || f == null || _frames.isEmpty) return;
    final frames = [for (final l in _frames) l.id];
    try {
      if (!video) {
        final out = store.exportFile(f, 'gif');
        await c.exportAnimation(out.path, frames, fps: _fps.toDouble(), maxSide: 720);
        await SharePlus.instance.share(ShareParams(files: [XFile(out.path, mimeType: 'image/gif')]));
        return;
      }
      final dir = Directory('${store.exports.path}/.frames');
      await c.exportAnimation(dir.path, frames, fps: _fps.toDouble(), maxSide: 1080);
      final paths = MPaintCanvas.timelapseFrames(dir.path);
      // Play it a few times, at least about three seconds.
      final loops = (3 * _fps / paths.length).ceil().clamp(1, 20);
      final out = store.exportFile(f, 'mp4');
      final ok = await MPaintTimelapse.encodeVideo(
        frames: [for (var i = 0; i < loops; i++) ...paths.map((p) => p.path)],
        output: out.path,
        fps: _fps,
        holdLast: 0,
        audio: _sound?.path,
        audioStart: _sound?.offset ?? Duration.zero,
      );
      if (!ok) {
        _toast(tr('Couldn\'t make the video on this device'));
        return;
      }
      await SharePlus.instance.share(ShareParams(files: [XFile(out.path, mimeType: 'video/mp4')]));
    } on MPaintException catch (e) {
      _toast(tr('Couldn\'t export: ${e.message}'));
    } on Object catch (e) {
      _toast(tr('Couldn\'t share: $e'));
    }
  }

  /// Puts rendered text or a picture on a new layer in the middle of the
  /// drawing and starts moving it, so it can be dragged into place.
  int? _placeOnNewLayer(RenderedText px, String name) {
    final c = _canvas;
    if (c == null) return null;
    final i = _layers.indexWhere((l) => l.id == _layer);
    final id = c.addLayer(index: i < 0 ? _layers.length : i + 1);
    c.renameLayer(id, name);
    c.pasteRgba(
      px.rgba,
      px.width,
      px.height,
      at: Offset((c.width - px.width) / 2, (c.height - px.height) / 2),
      layer: id,
    );
    if (_tool == Tool.move) _endTransform(apply: true);
    setState(() {
      _layer = id;
      _panel = Panel.none;
    });
    _refreshLayers();
    _startTransform();
    return id;
  }

  /// Exports [drawings] each as its own [ext] file, then shares them all.
  /// The open drawing is saved first so its newest strokes are in.
  Future<void> _exportAll(List<File> drawings, String ext) async {
    final engine = _engine;
    if (engine == null) return;
    await _save();
    final dir = await Directory.systemTemp.createTemp('mpaint-batch');
    final out = <XFile>[];
    final used = <String>{};
    var failed = 0;
    _toast('${tr('Exporting')} ${drawings.length}…');
    for (final f in drawings) {
      try {
        final c = await engine.openCanvas(f.path);
        try {
          var name = DrawingEntry(f, DateTime(0)).name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
          while (!used.add(name.toLowerCase())) {
            name = '$name (2)';
          }
          final path = '${dir.path}/$name.$ext';
          await c.save(path);
          out.add(XFile(path));
        } finally {
          c.dispose();
        }
      } on Object {
        failed++;
      }
    }
    if (!mounted) return;
    if (failed > 0) _toast('${tr('Some drawings could not be exported')}: $failed');
    if (out.isEmpty) return;
    try {
      await SharePlus.instance.share(ShareParams(files: out));
    } on Object catch (e) {
      _toast('${tr('Saved in')} ${dir.path} ($e)');
    }
  }

  /// Shows how the drawing may look printed in CMYK.
  void _openPrintPreview() {
    final c = _canvas, profiles = _printProfiles;
    if (c == null || profiles == null) return;
    _closeAll();
    final px = c.snapshot();
    unawaited(
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PrintPreviewPage(
            rgba: px,
            width: c.width,
            height: c.height,
            profiles: profiles,
            color: _color,
            onSave: _shareCmyk,
          ),
        ),
      ),
    );
  }

  /// Where a print shop's colour profile is kept once chosen.
  PrintProfiles? get _printProfiles {
    final store = _store;
    return store == null ? null : PrintProfiles(File('${store.root.path}/.print-profile.icc'));
  }

  /// Saves a CMYK TIFF in Exports and opens the share sheet.
  Future<void> _shareCmyk(Uint8List tiff) async {
    final store = _store, f = _file;
    if (store == null || f == null) return;
    final out = store.exportFile(f, 'cmyk.tif');
    await out.parent.create(recursive: true);
    await out.writeAsBytes(tiff, flush: true);
    try {
      await SharePlus.instance.share(ShareParams(files: [XFile(out.path, mimeType: 'image/tiff')]));
    } on Object {
      _toast(tr('Saved to ${out.path}'));
    }
  }

  /// Puts comic panel borders on a new layer at the top, filling the
  /// margin and gaps with the paper colour.
  Future<void> _addPanels(PanelLayout layout, double margin, double gutter, double line) async {
    final c = _canvas;
    if (c == null) return;
    final px = await renderPanels(
      layout,
      Size(c.width.toDouble(), c.height.toDouble()),
      margin: margin,
      gutter: gutter,
      line: line,
      ink: const Color(0xFF111111),
      paper: c.background.withValues(alpha: 1),
    );
    if (px == null || !mounted || !identical(_canvas, c)) return;
    if (_tool == Tool.move) _endTransform(apply: true);
    final id = c.addLayer(index: _layers.length);
    c.renameLayer(id, tr('Panels'));
    c.pasteRgba(px.rgba, px.width, px.height, layer: id);
    // Drawing goes on a layer under the panels.
    final under = c.addLayer(index: _layers.length);
    c.renameLayer(under, tr('Art'));
    setState(() {
      _layer = under;
      _panel = Panel.none;
    });
    _refreshLayers();
    _tipFor('comic');
  }

  /// Puts a faint guide layer at the bottom, above the paper, and keeps
  /// painting on the layer in use.
  Future<bool> _addGuideLayer(String name, void Function(Canvas canvas, Size page) paint) async {
    final c = _canvas;
    if (c == null) return false;
    final page = Size(c.width.toDouble(), c.height.toDouble());
    final px = await renderLayer(page, (canvas) => paint(canvas, page));
    if (px == null || !mounted || !identical(_canvas, c)) return false;
    if (_tool == Tool.move) _endTransform(apply: true);
    final id = c.addLayer(index: 0);
    c.renameLayer(id, tr(name));
    c.pasteRgba(px.rgba, px.width, px.height, layer: id);
    c.setLayerProps(id, opacity: 0.6, visible: true, record: false);
    // Strokes go above the guides.
    if (_layer == null || _layers.length <= 1) {
      final top = c.addLayer();
      c.renameLayer(top, tr('Drawing'));
      setState(() => _layer = top);
    }
    setState(() => _panel = Panel.none);
    _refreshLayers();
    return true;
  }

  /// Opens the pose figure; its pose goes on a faint layer at the bottom.
  void _openPose() {
    _closeAll();
    unawaited(
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (route) => PoseFigurePage(
            onAdd: (pose) async {
              Navigator.pop(route);
              final ok = await _addGuideLayer('Pose figure', (canvas, page) {
                canvas.translate(0, page.height * 0.05);
                paintPose(canvas, Size(page.width, page.height * 0.9), pose, const Color(0xFF4F7FD9));
              });
              if (ok) _tipFor('pose');
            },
          ),
        ),
      ),
    );
  }

  Future<void> _addWritingLines(WritingLines style, double gap) async {
    final ok = await _addGuideLayer(
      'Writing lines',
      (canvas, page) => paintWritingLines(canvas, page, style, gap, const Color(0xFF4F7FD9)),
    );
    if (ok) _tipFor('writing');
  }

  Future<void> _startRangoli(RangoliStart start, int dots) async {
    final ok = await _addGuideLayer(
      start == RangoliStart.kolam ? 'Kolam dots' : 'Rangoli guide',
      (canvas, page) => paintRangoliGuide(canvas, page, start, dots, const Color(0xFF9A8F80)),
    );
    final c = _canvas;
    if (!ok || c == null) return;
    _setSymmetry(start.symmetry(Offset(c.width / 2, c.height / 2)));
    if (_settings.myPalette.isEmpty) _settings.setMyPalette(tr('Rangoli colours'), rangoliColours);
    _tipFor('rangoli');
  }

  Future<void> _addText(TextSpec spec) async {
    final c = _canvas;
    if (c == null) return;
    final px = await renderText(spec, maxWidth: c.width * 0.9);
    if (px == null || !mounted || !identical(_canvas, c)) return;
    final id = _placeOnNewLayer(px, _textName(spec));
    if (id == null) return;
    // Kept with the drawing, so the text can be changed later.
    _notes['text.$id'] = {
      'spec': spec.toJson(),
      'place': [1.0, 0.0, 0.0, 1.0, (c.width - px.width) / 2, (c.height - px.height) / 2],
    };
    _writeNotes();
  }

  static String _textName(TextSpec spec) {
    final line = spec.text.trim().split('\n').first;
    return line.length > 24 ? '${line.substring(0, 24)}…' : line;
  }

  /// The text on [layer] and where it sits, if it was made with the text
  /// tool and can still be changed.
  ({TextSpec spec, ViewTransform place})? _textOn(int? layer) {
    final n = _notes['text.$layer'];
    if (n is! Map) return null;
    final spec = TextSpec.fromJson(n['spec']);
    final p = n['place'];
    if (spec == null || p is! List || p.length != 6 || p.any((v) => v is! num)) return null;
    final v = [for (final x in p) (x as num).toDouble()];
    return (spec: spec, place: ViewTransform(v[0], v[1], v[2], v[3], v[4], v[5]));
  }

  void _setTextPlace(int layer, TextSpec spec, ViewTransform t) {
    _notes['text.$layer'] = {
      'spec': spec.toJson(),
      'place': [t.a, t.b, t.c, t.d, t.tx, t.ty],
    };
    _writeNotes();
  }

  /// Opens the text tool: to change the text when the layer in use holds
  /// some, else for new text.
  void _openText() {
    _textEditing = _textOn(_layer)?.spec;
    _openPanel(Panel.text);
  }

  /// Draws the layer's text again with [spec], where it sits now.
  Future<void> _changeText(TextSpec spec) async {
    final c = _canvas, layer = _layer, now = _textOn(_layer);
    if (c == null || layer == null || now == null) return;
    final placed = await renderTextPlaced(spec, maxWidth: c.width * 0.9, place: now.place);
    if (placed == null || !mounted || !identical(_canvas, c)) return;
    if (_tool == Tool.move) _endTransform(apply: true);
    c.deselect();
    c.clearLayer(layer);
    c.pasteRgba(placed.px.rgba, placed.px.width, placed.px.height, at: placed.at, layer: layer);
    c.renameLayer(layer, _textName(spec));
    _setTextPlace(layer, spec, now.place);
    setState(() {
      _outlines = const [];
      _panel = Panel.none;
    });
    _refreshLayers();
  }

  Future<void> _importPicture() async {
    final c = _canvas;
    if (c == null) return;
    _closeAll();
    final XFile? file;
    try {
      file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Pictures',
            extensions: ['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'],
            uniformTypeIdentifiers: ['public.image'],
            mimeTypes: ['image/*'],
          ),
        ],
      );
    } on Object catch (e) {
      _toast(tr('Pictures can\'t be opened here: $e'));
      return;
    }
    if (file == null) return;
    final px = await decodePicture(await file.readAsBytes(), maxWidth: c.width, maxHeight: c.height);
    if (!mounted || !identical(_canvas, c)) return;
    if (px == null) {
      _toast(tr('That file isn\'t a picture MPaint Studio can open'));
      return;
    }
    final name = file.name.replaceAll(RegExp(r'\.[A-Za-z0-9]+$'), '');
    _placeOnNewLayer(px, name.isEmpty ? tr('Picture') : name);
  }

  void _undo() {
    _adjustPreviewed = false;
    if (_tool == Tool.move) {
      _endTransform(apply: false);
    } else if (_liquifying) {
      // Keep the warp so far, take back the last step, and carry on.
      final c = _canvas, l = _layer;
      c?.liquifyEnd(keep: true);
      c?.undo();
      if (c != null && l != null) c.liquifyBegin(l);
    } else {
      _canvas?.undo();
    }
    _refreshReferenceSoon();
  }

  String get _title {
    final f = _file;
    return f == null ? 'Drawing' : DrawingEntry(f, DateTime(0)).name;
  }

  /// Whether a text box has the keyboard, so letters are typing, not tools.
  bool get _typing {
    final ctx = FocusManager.instance.primaryFocus?.context;
    return ctx != null && (ctx.widget is EditableText || ctx.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  void _addLayer() {
    final c = _canvas;
    if (c == null) return;
    var i = _layers.indexWhere((l) => l.id == _layer);
    // Above the layer's mask, not between them.
    if (i >= 0 && i + 1 < _layers.length && _layers[i + 1].mask && !_layers[i].mask) i++;
    final id = c.addLayer(index: i < 0 ? _layers.length : i + 1);
    setState(() => _layer = id);
  }

  void _duplicateLayer() {
    final c = _canvas, l = _layer ?? _layers.firstOrNull?.id;
    if (c == null || l == null) return;
    setState(() => _layer = c.duplicateLayer(l));
  }

  void _deleteLayer() {
    final c = _canvas, l = _layer;
    if (c == null || l == null || _layers.where((x) => !x.mask).length < 2) return;
    final i = _layers.indexWhere((x) => x.id == l);
    // A layer goes with its mask.
    if (i >= 0 && !_layers[i].mask && i + 1 < _layers.length && _layers[i + 1].mask) c.removeLayer(_layers[i + 1].id);
    c.removeLayer(l);
    setState(() => _layer = null);
  }

  void _selectAll() {
    final c = _canvas;
    if (c == null) return;
    c.selectAll();
    final (w, h) = (c.width.toDouble(), c.height.toDouble());
    setState(() {
      _outlines = [
        [Offset.zero, Offset(w, 0), Offset(w, h), Offset(0, h)],
      ];
      _selectMode = SelectMode.add;
    });
  }

  void _resize(double factor) =>
      _setBrush(_brush.copyWith(radius: (_brush.radius * factor).clamp(1.0, _maxSize).toDouble()));

  void _showShortcuts() => unawaited(showDialog<void>(context: context, builder: (_) => const ShortcutsDialog()));

  /// Opens a .gpl, .ase or .aco palette as My palette.
  Future<void> _importPalette() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(label: 'Palettes', extensions: ['gpl', 'ase', 'aco']),
        const XTypeGroup(label: 'Pictures', extensions: ['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp']),
      ],
    );
    if (file == null) return;
    final name = file.name.replaceAll(RegExp(r'\.[^.]*$'), '');
    final bytes = await file.readAsBytes();
    final pal = PaletteFile.read(bytes, fallbackName: name) ?? await _paletteFromPicture(bytes, name);
    if (pal == null) {
      _toast(tr('That file has no colours MPaint Studio can read'));
      return;
    }
    _settings.setMyPalette(pal.name, pal.colors);
    _toast(tr('Added ${pal.colors.length} colours as ${pal.name}'));
  }

  /// The main colours of a picture file, or null if it isn't one.
  Future<PaletteFile?> _paletteFromPicture(Uint8List bytes, String name) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 256);
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
      frame.image.dispose();
      codec.dispose();
      if (data == null) return null;
      return PaletteFile.fromPixels(data.buffer.asUint8List(), name: name);
    } on Object {
      return null;
    }
  }

  /// Makes My palette from the drawing's main colours.
  void _paletteFromDrawing() {
    final c = _canvas;
    if (c == null) return;
    final pal = PaletteFile.fromPixels(c.snapshot(), name: tr('From this drawing'));
    if (pal == null) {
      _toast(tr('The drawing has no colours yet'));
      return;
    }
    _settings.setMyPalette(pal.name, pal.colors);
    _toast(tr('Added ${pal.colors.length} colours as ${pal.name}'));
  }

  @visibleForTesting
  void debugPaletteFromDrawing() => _paletteFromDrawing();

  @visibleForTesting
  void debugApplyFillGap() => _applyFillGap();

  // Two people on one drawing over the same Wi-Fi.
  TogetherLink? _together;
  TogetherRecorder? _recorder;
  bool _togetherSwap = false;
  final List<TogetherOp> _remoteQueue = [];

  void _openTogether() {
    _closeAll();
    final link = _together;
    if (link != null) {
      unawaited(_showTogetherStatus(link));
      return;
    }
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: StudioColors.of(context).sheet,
        builder: (sheet) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
          child: SingleChildScrollView(
            child: TogetherSheet(
              onHost: _hostTogether,
              onJoin: (host, code) async {
                await _joinTogether(host, code);
                if (sheet.mounted) Navigator.pop(sheet);
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<TogetherHost?> _hostTogether() async {
    final c = _canvas;
    if (c == null) return null;
    final host = TogetherHost(drawing: _drawingBytes);
    await host.start();
    if (!mounted || host.state.value == TogetherState.failed) {
      _toast(tr('Couldn\'t start drawing together on this network'));
      return null;
    }
    _attachTogether(host, c);
    host.partner.addListener(() {
      if (!mounted) return;
      final name = host.partner.value;
      if (name != null) _toast(tr('$name joined your drawing'));
      setState(() {});
    });
    return host;
  }

  /// The drawing file as it is now, for the one who joined.
  Future<Uint8List?> _drawingBytes() async {
    final c = _canvas;
    if (c == null) return null;
    final dir = await Directory.systemTemp.createTemp('mpaint-share');
    try {
      final f = File('${dir.path}/drawing.mpaint');
      await c.save(f.path);
      return await f.readAsBytes();
    } on Object {
      return null;
    } finally {
      unawaited(dir.delete(recursive: true).then((_) {}, onError: (Object _) {}));
    }
  }

  Future<void> _joinTogether(PadHostInfo host, String code) async {
    final guest = await TogetherGuest.join(host, code, name: Platform.localHostname);
    if (!mounted) {
      await guest.stop();
      return;
    }
    _together = guest;
    guest
      ..onOp = _onRemoteOp
      ..onDrawing = (f) => unawaited(_takeSharedDrawing(f));
    guest.state.addListener(_onTogetherState);
    for (final f in guest.takeEarlyFiles()) {
      await _takeSharedDrawing(f);
    }
    setState(() {});
  }

  void _attachTogether(TogetherLink link, MPaintCanvas c) {
    _together = link;
    link.onOp = _onRemoteOp;
    link.state.addListener(_onTogetherState);
    _recorder = TogetherRecorder(c, link.send)..onStrokeDone = _flushRemote;
    c.editListener = _recorder;
    // The recorder starts from the brush and colour in use.
    _applyBrush();
    c.color = _color;
    setState(() {});
  }

  void _onTogetherState() {
    final link = _together;
    if (!mounted || link == null) return;
    if (link is TogetherGuest && link.state.value == TogetherState.stopped) {
      _toast(tr('Drawing together ended'));
      unawaited(_stopTogether());
    }
    setState(() {});
  }

  /// The host's drawing: the first copy becomes a new drawing here, later
  /// ones (Sync) take its place.
  Future<void> _takeSharedDrawing(Uint8List bytes) async {
    final engine = _engine, store = _store, link = _together;
    if (engine == null || store == null || link == null) return;
    final dir = await Directory.systemTemp.createTemp('mpaint-together');
    final tmp = File('${dir.path}/shared.mpaint');
    await tmp.writeAsBytes(bytes, flush: true);
    try {
      final c = await engine.openCanvas(tmp.path);
      if (!mounted || !identical(_together, link)) {
        c.dispose();
        return;
      }
      final same = _recorder != null && _file != null;
      final file = same ? _file! : store.newDrawingNamed(tr('Drawing with ${link.partner.value ?? 'a friend'}'));
      _remoteQueue.clear();
      _togetherSwap = true;
      try {
        _useCanvas(c, file);
      } finally {
        _togetherSwap = false;
      }
      _applyBrush();
      c.color = _color;
      await _save(force: true);
    } on MPaintException catch (e) {
      _toast(tr('Couldn\'t open the shared drawing: ${e.message}'));
    } finally {
      unawaited(dir.delete(recursive: true).then((_) {}, onError: (Object _) {}));
    }
  }

  void _onRemoteOp(TogetherOp op) {
    final c = _canvas;
    if (c == null) return;
    _remoteQueue.add(op);
    _flushRemote();
  }

  /// Draws what the other person sent, once no stroke of this side is
  /// under way, so the two never mix.
  void _flushRemote() {
    scheduleMicrotask(() {
      final c = _canvas, r = _recorder;
      if (c == null || r == null || !mounted) return;
      var layers = false;
      while (_remoteQueue.isNotEmpty && !c.isStroking) {
        final op = _remoteQueue.removeAt(0);
        layers |= op is LayerOp || op is HistoryOp;
        r.apply(op, () {
          _applyBrush();
          c.color = _color;
        });
      }
      if (layers) _refreshLayers();
      _refreshReferenceSoon();
    });
  }

  Future<void> _stopTogether() async {
    final link = _together;
    if (link == null) return;
    _together = null;
    _remoteQueue.clear();
    link.state.removeListener(_onTogetherState);
    if (_canvas?.editListener == _recorder) _canvas?.editListener = null;
    _recorder = null;
    await link.stop();
    if (mounted) setState(() {});
  }

  Future<void> _showTogetherStatus(TogetherLink link) async {
    final name = link.partner.value;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Draw together')),
        content: Text(
          name == null
              ? tr('Waiting for someone to join. The code is ${link is TogetherHost ? link.code : ''}.')
              : tr(
                  'Drawing with $name. Strokes, fills, new layers, undo and redo are shared. Moving, renaming and deleting layers, filters, moves and text stay on the screen they were made on until the one who joined syncs.',
                ),
        ),
        actions: [
          if (link is TogetherGuest)
            TextButton(
              onPressed: () {
                link.askSync();
                Navigator.pop(context);
              },
              child: Text(tr('Get their drawing again')),
            ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              unawaited(_stopTogether());
            },
            child: Text(tr(link is TogetherHost ? 'Stop' : 'Leave')),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Close'))),
        ],
      ),
    );
  }

  @visibleForTesting
  Future<TogetherHost?> debugHostTogether() => _hostTogether();

  @visibleForTesting
  Future<void> debugJoinTogether(PadHostInfo host, String code) => _joinTogether(host, code);

  @visibleForTesting
  TogetherLink? get debugTogether => _together;

  @visibleForTesting
  Future<void> debugStopTogether() => _stopTogether();

  // Drawing from a phone or tablet over Wi-Fi.
  PadHost? _padHost;
  bool _remoteDown = false;
  int _padSeen = -1;

  Future<void> _startPad() async {
    final host = await _ensurePadHost();
    if (host == null || !mounted) return;
    await _showPadSheet(host);
  }

  @visibleForTesting
  Future<PadHost?> debugStartPad() => _ensurePadHost();

  Future<PadHost?> _ensurePadHost() async {
    final c = _canvas;
    if (c == null) return null;
    var host = _padHost;
    if (host == null) {
      host = PadHost(
        canvasSize: () => Size(c.width.toDouble(), c.height.toDouble()),
        onStroke: _remoteStroke,
        onUndo: _undo,
        onRedo: () => _canvas?.redo(),
        preview: _padPreview,
      );
      _padHost = host;
      _padSeen = -1;
      host.state.addListener(_onPadState);
      await host.start();
      if (mounted) setState(() {});
    }
    return host;
  }

  void _onPadState() {
    if (mounted) setState(() {});
  }

  Future<void> _showPadSheet(PadHost host) async {
    void closeWhenLinked() {
      if (host.pad.value != null && mounted) Navigator.of(context, rootNavigator: true).maybePop();
    }

    host.pad.addListener(closeWhenLinked);
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: PadHostSheet(
              host: host,
              onStop: () {
                Navigator.of(context).pop();
                unawaited(_stopPad());
              },
              onClose: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      ),
    );
    host.pad.removeListener(closeWhenLinked);
  }

  Future<void> _stopPad() async {
    final host = _padHost;
    if (host == null) return;
    if (_remoteDown) _canvas?.endStroke();
    _remoteDown = false;
    _padHost = null;
    host.state.removeListener(_onPadState);
    await host.stop();
    if (mounted) setState(() {});
  }

  /// A stroke from the pad, in 0 to 1 across the drawing.
  void _remoteStroke(int phase, List<double> samples) {
    final c = _canvas;
    if (c == null) return;
    final v = Float32List.fromList(samples);
    for (var i = 0; i + sampleStride <= v.length; i += sampleStride) {
      v[i] *= c.width;
      v[i + 1] *= c.height;
    }
    if (phase == 0) {
      if (_remoteDown) c.endStroke();
      if (_tool != Tool.brush && _tool != Tool.eraser) _pickTool(Tool.brush);
      _applyBrush();
      c.beginStroke(layer: _layer, erase: _tool == Tool.eraser);
      _remoteDown = true;
    }
    if (!_remoteDown) return;
    if (v.isNotEmpty) c.pushSamples(v);
    if (phase == 2) {
      c.endStroke();
      _remoteDown = false;
    }
  }

  /// A small picture of the drawing for the pad, when it has changed.
  Future<Uint8List?> _padPreview() async {
    final c = _canvas, s = _stats;
    if (c == null) return null;
    final seen = (s?.dabs ?? 0) + (s?.undoSteps ?? 0) * 7919 + (s?.redoSteps ?? 0) * 104729 + (s?.layersRevision ?? 0);
    if (seen == _padSeen) return null;
    _padSeen = seen;
    final img = await imageFromRgba(c.snapshot(), c.width, c.height, maxSide: 720);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return data?.buffer.asUint8List();
  }

  void _openPad() {
    setState(() {
      _panel = Panel.none;
      _showMore = false;
    });
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PadConnectPage())));
  }

  /// Mirrors the view left to right (the drawing itself stays as it is).
  void _flipView() {
    final view = _viewKey.currentState;
    if (view == null) return;
    view.flipView();
    setState(() {});
    _toast(tr(view.flipped ? 'Mirrored view. Only the screen is flipped, not the drawing' : 'Normal view'));
  }

  /// Shares My palette (or the built-in one and recent colours) as .ase
  /// and .gpl files.
  Future<void> _exportPalette() async {
    final store = _store;
    if (store == null) return;
    final colors = _settings.myPalette.isNotEmpty ? _settings.myPalette : [..._recent, ...palette];
    final name = _settings.myPaletteName.isNotEmpty ? _settings.myPaletteName : 'MPaint Studio';
    final pal = PaletteFile(name, colors);
    await store.exports.create(recursive: true);
    final base = '${store.exports.path}/${name.replaceAll(RegExp(r'[^\w\- ]'), '_')}';
    final ase = File('$base.ase'), gpl = File('$base.gpl');
    await ase.writeAsBytes(pal.toAse());
    await gpl.writeAsString(pal.toGpl());
    try {
      await SharePlus.instance.share(ShareParams(files: [XFile(ase.path), XFile(gpl.path)]));
    } on Object {
      _toast(tr('Saved to ${ase.path}'));
    }
  }

  /// Every tool, panel, brush and setting, for search.
  @visibleForTesting
  Future<void> debugAddText(TextSpec spec) => _addText(spec);

  @visibleForTesting
  Future<void> debugChangeText(TextSpec spec) => _changeText(spec);

  @visibleForTesting
  TextSpec? debugTextOn(int layer) => _textOn(layer)?.spec;

  /// Finishes the move under way with the layer moved by [t].
  @visibleForTesting
  void debugMove(ViewTransform t) {
    _canvas?.layerTransform = t;
    _moveXf = t;
    _endTransform(apply: true);
  }

  /// Runs the search command named [label], as picking it in search does.
  @visibleForTesting
  void debugSearch(String label) => _commands().firstWhere((c) => c.label == label).run();

  List<StudioCommand> _commands() {
    final c = _canvas;
    final view = _viewKey.currentState;
    final selected = _outlines.isNotEmpty;
    const tools = 'Tools', layer = 'Layer', select = 'Select', viewS = 'View', file = 'File';
    const edit = 'Edit', brushes = 'Brushes', adjust = 'Adjust', settings = 'Settings';
    StudioCommand toggle(String label, bool on, ValueChanged<bool> set, {List<String> words = const []}) =>
        StudioCommand(label, on ? 'Setting: on' : 'Setting: off', () => set(!on), words: words);
    return [
      StudioCommand('Brush', tools, () => _pickTool(Tool.brush), words: const ['paint', 'pencil', 'pen'], keys: 'B'),
      StudioCommand('Smudge', tools, () => _pickTool(Tool.smudge), words: const ['blend', 'mix'], keys: 'S'),
      StudioCommand('Eraser', tools, () => _pickTool(Tool.eraser), words: const ['rubber', 'delete'], keys: 'E'),
      StudioCommand(
        'Fill',
        tools,
        () {
          setState(() => _fillMode = FillMode.bucket);
          _pickTool(Tool.fill);
        },
        words: const ['bucket', 'paint bucket'],
        keys: 'G',
      ),
      StudioCommand('Gradient', tools, () {
        setState(() => _fillMode = FillMode.linear);
        _pickTool(Tool.fill);
      }, words: const ['fade', 'blend fill']),
      StudioCommand('Round gradient', tools, () {
        setState(() => _fillMode = FillMode.radial);
        _pickTool(Tool.fill);
      }, words: const ['radial']),
      StudioCommand(
        'Lasso',
        select,
        () {
          _pickTool(Tool.select);
          setState(() => _wand = false);
        },
        words: const ['selection', 'cut out'],
        keys: 'L',
      ),
      StudioCommand(
        'Magic wand',
        select,
        () {
          _pickTool(Tool.select);
          setState(() => _wand = true);
        },
        words: const ['selection', 'same colour'],
        keys: 'W',
      ),
      StudioCommand(
        'Move, turn and resize',
        tools,
        () => _pickTool(Tool.move),
        words: const ['transform', 'scale', 'rotate', 'flip'],
        keys: 'V',
      ),
      StudioCommand(
        'Pick a colour from the drawing',
        edit,
        () => setState(() => _picking = true),
        words: const ['eyedropper', 'colour picker'],
        keys: 'I',
      ),
      StudioCommand(
        'Colours',
        tools,
        () => _openPanel(Panel.color),
        words: const ['palette', 'hex', 'color', 'rgb', 'hsb', 'lab', 'cmyk', 'harmony'],
      ),
      StudioCommand(
        'Import a palette',
        'Colour',
        () => unawaited(_importPalette()),
        words: const ['ase', 'aco', 'gpl', 'swatches'],
      ),
      StudioCommand(
        'Make a palette from this drawing',
        'Colour',
        _paletteFromDrawing,
        words: const ['extract', 'colours', 'swatches', 'picture', 'photo'],
      ),
      StudioCommand(
        'Draw on this from a phone',
        viewS,
        () => unawaited(_startPad()),
        words: const ['tablet', 'drawing pad', 'wifi', 'wireless', 'remote', 'second screen'],
      ),
      StudioCommand(
        'Use as a drawing pad',
        viewS,
        _openPad,
        words: const ['phone', 'tablet', 'wifi', 'remote', 'computer', 'laptop'],
      ),
      StudioCommand(
        'Mirror the view',
        viewS,
        _flipView,
        words: const ['flip', 'canvas', 'check', 'fresh eyes', 'horizontal'],
        keys: 'M',
      ),
      StudioCommand(
        'Export the palette',
        'Colour',
        () => unawaited(_exportPalette()),
        words: const ['ase', 'gpl', 'swatches', 'share'],
      ),
      StudioCommand('Layers', layer, () => _openPanel(Panel.layers), words: const ['opacity', 'blend mode']),
      StudioCommand('Brush settings', brushes, () {
        setState(() => _settingsPreset = _preset);
        _openPanel(Panel.brushSettings);
      }, words: const ['size', 'opacity', 'pressure', 'jitter', 'grain']),
      StudioCommand('All brushes', brushes, () => _openPanel(Panel.brushes)),
      for (final b in _settings.myBrushes)
        StudioCommand(b.name, 'My brushes', () => _pickMine(b), words: const ['brush']),
      StudioCommand(
        'Import brushes',
        brushes,
        () => unawaited(_importBrushes()),
        words: const ['mpbrush', 'abr', 'photoshop', 'procreate', 'brushset', 'stamp'],
      ),
      if (_settings.myBrushes.isNotEmpty)
        StudioCommand('Export my brushes', brushes, () => unawaited(_exportBrushes()), words: const ['share']),
      for (final p in BrushPreset.values)
        StudioCommand(presetName(p), brushes, () => _pickPreset(p), words: const ['brush']),
      StudioCommand('New layer', layer, _addLayer, keys: 'Ctrl+Shift+N'),
      StudioCommand('Duplicate layer', layer, _duplicateLayer, words: const ['copy'], keys: 'Ctrl+J'),
      if (_layers.length > 1 && _layer != null) StudioCommand('Delete layer', layer, _deleteLayer),
      StudioCommand('Add text', layer, () => _openText(), words: const ['type', 'font', 'words'], keys: 'T'),
      StudioCommand(
        'Writing lines and rangoli',
        layer,
        () => _openPanel(Panel.templates),
        words: const [
          'hindi',
          'devanagari',
          'shirorekha',
          'handwriting',
          'calligraphy',
          'kolam',
          'mandala',
          'rangoli',
          'muggulu',
          'alpana',
          'diwali',
        ],
      ),
      StudioCommand(
        'Pose figure',
        layer,
        _openPose,
        words: const ['mannequin', 'figure', 'body', 'gesture', 'anatomy', 'reference', 'person'],
      ),
      StudioCommand(
        'Comic page',
        layer,
        () => _openPanel(Panel.comic),
        words: const ['panels', 'manga', 'strip', 'frames', 'storyboard', 'gutter'],
      ),
      StudioCommand(
        'Speech balloon',
        layer,
        () => _openText(),
        words: const ['comic', 'bubble', 'thought', 'shout', 'caption', 'manga'],
      ),
      StudioCommand('Import a picture', file, () => unawaited(_importPicture()), words: const ['photo', 'image']),
      StudioCommand('Adjust colours and filters', adjust, () => _openPanel(Panel.adjust), keys: 'Ctrl+U'),
      StudioCommand(
        'Add an adjustment layer',
        layer,
        _addAdjustment,
        words: const ['curves', 'hue', 'gradient map', 'non-destructive', 'levels'],
      ),
      for (final a in Adjustment.values)
        StudioCommand(a.title, adjust, () => _openAdjustment(a), words: [a.sub, 'filter', 'effect']),
      StudioCommand(
        'Liquify',
        layer,
        _startLiquify,
        words: const ['warp', 'push', 'twirl', 'pinch'],
        keys: 'Ctrl+Shift+X',
      ),
      StudioCommand(
        _settings.viewButtons ? 'Hide the zoom and turn buttons' : 'Buttons to zoom and turn',
        viewS,
        () => _settings.viewButtons = !_settings.viewButtons,
        words: const ['one finger', 'pinch', 'accessibility', 'zoom', 'rotate', 'hand', 'pan'],
      ),
      StudioCommand(
        'Layer comps',
        layer,
        () => _openPanel(Panel.comps),
        words: const ['versions', 'variations', 'show hide', 'saved layers'],
      ),
      for (var i = 0; i < _notes.comps.length; i++)
        StudioCommand(_notes.comps[i].name, 'Layer comps', () => _applyComp(i), words: const ['comp']),
      StudioCommand(
        'Check the colours',
        viewS,
        () => _openPanel(Panel.check),
        words: const ['colour blind', 'color blind', 'greyscale', 'grayscale', 'values', 'accessibility'],
      ),
      for (final v in ViewCheck.values.skip(1))
        StudioCommand(v.title, viewS, () => setState(() => _check = v), words: const ['colour blind', 'preview']),
      if (_check != ViewCheck.none)
        StudioCommand('Normal colours', viewS, () => setState(() => _check = ViewCheck.none)),
      StudioCommand(
        'Print preview (CMYK)',
        viewS,
        _openPrintPreview,
        words: const ['print', 'cmyk', 'soft proof', 'gamut', 'printer', 'paper'],
      ),
      StudioCommand(
        'Step through history',
        'Edit',
        _openHistory,
        words: const ['undo', 'redo', 'history', 'timeline', 'scrub', 'go back'],
      ),
      StudioCommand(
        'Pen pressure',
        'Settings',
        () => unawaited(
          Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PressureTunerPage(settings: _settings))),
        ),
        words: const ['pressure curve', 'stylus', 'apple pencil', 'soft', 'firm', 'sensitivity'],
      ),
      StudioCommand(
        'Edit lines',
        tools,
        () => _pickTool(Tool.lines),
        words: const [
          'vector',
          'stroke layer',
          'edit stroke',
          'bend',
          'reshape',
          'line',
          'path',
          'recolour',
          'recolor',
        ],
        keys: 'A',
      ),
      StudioCommand(
        'Add a stroke layer',
        layer,
        _startStrokeLayer,
        words: const ['vector layer', 'editable lines', 'lineart', 'line art', 'inking'],
      ),
      StudioCommand(
        'Clone from another spot',
        tools,
        () => _pickTool(Tool.clone),
        words: const ['clone', 'stamp', 'copy', 'repair', 'heal'],
        keys: 'C',
      ),
      StudioCommand(
        _wrap ? 'Turn off wrap-around tiles' : 'Wrap-around tiles',
        viewS,
        () => _setWrap(!_wrap),
        words: const ['seamless', 'pattern', 'texture', 'repeat', 'tile'],
      ),
      StudioCommand('Symmetry', viewS, () => _openPanel(Panel.symmetry), words: const ['mirror', 'mandala', 'radial']),
      StudioCommand(
        'Drawing guides',
        viewS,
        () => _openPanel(Panel.guides),
        words: const ['grid', 'perspective', 'ruler', 'isometric', 'vanishing point'],
      ),
      StudioCommand(
        _animating ? 'Stop animating' : 'Animation',
        viewS,
        () => _setAnimating(!_animating),
        words: const ['frames', 'onion skin', 'gif'],
      ),
      StudioCommand('Reference window', viewS, _openReference, words: const ['picture', 'photo', 'reference']),
      StudioCommand(
        'Draw together',
        file,
        _openTogether,
        words: const ['together', 'share', 'collaborate', 'friend', 'wi-fi', 'live', 'multiplayer'],
      ),
      StudioCommand(
        'Practice',
        viewS,
        _openPractice,
        words: const ['gesture', 'timer', 'pose', 'drill', 'warm up', 'lines', 'ellipse', 'exercise'],
        keys: 'P',
      ),
      StudioCommand(
        'Warp',
        layer,
        () => _startWarp(),
        words: const ['mesh', 'mesh warp', 'bend', 'distort', 'reshape', 'envelope'],
      ),
      StudioCommand(
        'Puppet pins',
        layer,
        () => _startWarp(WarpKind.pins),
        words: const ['pin', 'puppet warp', 'bend', 'pose', 'move part'],
      ),
      StudioCommand(
        'Pen and shapes',
        tools,
        _startShapes,
        words: const [
          'pen tool',
          'bezier',
          'curve',
          'vector',
          'shape',
          'rectangle',
          'box',
          'square',
          'circle',
          'oval',
          'ellipse',
          'star',
          'polygon',
          'line',
        ],
        keys: 'U',
      ),
      StudioCommand(
        'Paper',
        tools,
        () => _openPanel(Panel.paper),
        words: const ['paper', 'texture', 'grain', 'canvas', 'watercolour paper', 'tooth', 'surface'],
      ),
      StudioCommand(
        'Storyboard',
        tools,
        _openStoryboard,
        words: const ['storyboard', 'panels', 'shots', 'animatic', 'scene', 'board', 'film'],
      ),
      StudioCommand(
        'Perspective distort',
        layer,
        () => _startWarp(WarpKind.perspective),
        words: const ['perspective', 'four corners', 'corner pin', 'skew', 'distort', 'wall', 'sign', 'box'],
      ),
      StudioCommand(
        _pixelArt ? 'Turn off pixel art mode' : 'Pixel art mode',
        viewS,
        () => _setPixelArt(!_pixelArt),
        words: const ['pixel', 'sprite', '8-bit', 'retro', 'grid', 'game art'],
      ),
      StudioCommand(
        '3D reference',
        viewS,
        _toggleModel,
        words: const ['model', 'lighting', 'light', 'shadow', 'head', 'cube', 'sphere', 'angle', 'mannequin'],
      ),
      StudioCommand(
        _navOpen ? 'Close the navigator' : 'Navigator',
        viewS,
        _openNavigator,
        words: const ['overview', 'map', 'whole drawing', 'minimap'],
      ),
      StudioCommand(
        _viewLocked ? 'Unlock the view' : 'Lock the view',
        viewS,
        () => setState(() => _viewLocked = !_viewLocked),
        words: const ['freeze', 'stop zoom', 'pin'],
      ),
      StudioCommand('Watch timelapse', viewS, _watchTimelapse, words: const ['replay', 'video']),
      StudioCommand('Select all', select, _selectAll, keys: 'Ctrl+A'),
      if (selected) StudioCommand('Deselect', select, _deselect, keys: 'Ctrl+D'),
      if (selected) StudioCommand('Invert selection', select, _invertSelection, keys: 'Ctrl+Shift+I'),
      if (selected) StudioCommand('Soften the edge', select, () => unawaited(_feather()), words: const ['feather']),
      if (selected && c != null)
        StudioCommand(
          'Clear what is selected',
          select,
          () => c.clearSelected(layer: _layer),
          words: const ['delete', 'cut'],
        ),
      StudioCommand('Undo', edit, _undo, keys: 'Ctrl+Z'),
      if (c != null) StudioCommand('Redo', edit, c.redo, keys: 'Ctrl+Shift+Z'),
      StudioCommand('Fit to screen', viewS, () => view?.fit(), words: const ['zoom', 'reset view'], keys: 'Ctrl+0'),
      StudioCommand('Zoom in', viewS, () => view?.zoomBy(1.25), keys: 'Ctrl+='),
      StudioCommand('Zoom out', viewS, () => view?.zoomBy(0.8), keys: 'Ctrl+-'),
      StudioCommand('Turn left', viewS, () => view?.rotateBy(-math.pi / 12), words: const ['rotate'], keys: 'Shift+R'),
      StudioCommand('Turn right', viewS, () => view?.rotateBy(math.pi / 12), words: const ['rotate'], keys: 'R'),
      StudioCommand(
        'Hide the bars',
        viewS,
        () => setState(() => _barsHidden = !_barsHidden),
        words: const ['full screen', 'clean'],
        keys: 'Tab',
      ),
      StudioCommand(
        'Share or export',
        file,
        () => _openPanel(Panel.share),
        words: const ['save', 'png', 'jpeg', 'psd', 'gif', 'mp4', 'ora'],
        keys: 'Ctrl+E',
      ),
      StudioCommand(
        'New drawing',
        file,
        () => unawaited(_newDrawing()),
        words: const ['canvas', 'size'],
        keys: 'Ctrl+N',
      ),
      StudioCommand(
        'My drawings',
        file,
        () => unawaited(_showGallery()),
        words: const ['gallery', 'open', 'version history', 'recently deleted'],
      ),
      StudioCommand('Settings', settings, _showSettings, keys: 'Ctrl+,'),
      StudioCommand('Keyboard shortcuts', 'Help', _showShortcuts, keys: '?'),
      toggle(
        'Dark look',
        Theme.of(context).brightness == Brightness.dark,
        (v) => _settings.theme = v ? ThemeMode.dark : ThemeMode.light,
        words: const ['night', 'theme'],
      ),
      toggle('Left-handed', _settings.leftHanded, (v) => _settings.leftHanded = v),
      toggle('Pen only', _settings.penOnly, (v) => _settings.penOnly = v, words: const ['stylus', 'palm']),
      toggle('Show timing', _settings.showTiming, (v) => _settings.showTiming = v, words: const ['speed', 'lag']),
      toggle(
        'Keep the line up with the pen',
        _settings.drawAhead,
        (v) => _settings.drawAhead = v,
        words: const ['prediction', 'lag'],
      ),
      toggle(
        'Hold at the end to make shapes',
        _settings.quickShape,
        (v) => _settings.quickShape = v,
        words: const ['quickshape', 'line', 'circle'],
      ),
      toggle('Record a timelapse', _settings.timelapse, (v) => _settings.timelapse = v),
      toggle(
        'Show every setting',
        _settings.showAdvanced,
        (v) => _settings.showAdvanced = v,
        words: const ['advanced', 'pro'],
      ),
      toggle('Tips for new tools', _settings.showTips, (v) => _settings.showTips = v, words: const ['help']),
    ];
  }

  Future<void> _openSearch() async {
    _closeAll();
    _tipFor('search');
    final cmds = _commands();
    final c = StudioColors.of(context);
    final picked = await showDialog<StudioCommand>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: c.sheet,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 560),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: ToolSearch(commands: cmds),
          ),
        ),
      ),
    );
    if (picked != null && mounted) picked.run();
  }

  void _showAbout() => showAboutDialog(
    context: context,
    applicationName: 'MPaint Studio',
    applicationLegalese: 'Built on the MPaint engine. MPaint and MPaint Studio are not part of MyPaint.',
  );

  /// Does what a key, finger tap or pen button is set to. With [shift],
  /// turns and size changes go the other way.
  void _runAction(StudioAction a, {bool shift = false}) {
    final view = _viewKey.currentState;
    switch (a) {
      case StudioAction.none:
        break;
      case StudioAction.undo:
        _undo();
      case StudioAction.redo:
        _canvas?.redo();
      case StudioAction.brush:
        _pickTool(Tool.brush);
      case StudioAction.eraser:
        _pickTool(Tool.eraser);
      case StudioAction.smudge:
        _pickTool(Tool.smudge);
      case StudioAction.fill:
        _pickTool(Tool.fill);
      case StudioAction.lasso || StudioAction.wand:
        _pickTool(Tool.select);
        setState(() => _wand = a == StudioAction.wand);
      case StudioAction.move:
        _pickTool(Tool.move);
      case StudioAction.text:
        _openText();
      case StudioAction.lines:
        _pickTool(Tool.lines);
      case StudioAction.clone:
        _pickTool(Tool.clone);
      case StudioAction.picker:
        setState(() {
          _picking = !_picking;
          _panel = Panel.none;
        });
      case StudioAction.eraserToggle:
        _pickTool(_tool == Tool.eraser ? Tool.brush : Tool.eraser);
      case StudioAction.flipView:
        _flipView();
      case StudioAction.hideBars:
        setState(() => _barsHidden = !_barsHidden);
      case StudioAction.fit:
        view?.fit();
      case StudioAction.zoomIn:
        view?.zoomBy(shift ? 0.8 : 1.25);
      case StudioAction.zoomOut:
        view?.zoomBy(shift ? 1.25 : 0.8);
      case StudioAction.rotateLeft || StudioAction.rotateRight:
        view?.rotateBy(((a == StudioAction.rotateRight) != shift ? 15 : -15) * math.pi / 180);
      case StudioAction.smaller:
        _resize(shift ? 1.15 : 1 / 1.15);
      case StudioAction.bigger:
        _resize(shift ? 1 / 1.15 : 1.15);
      case StudioAction.newLayer:
        _addLayer();
      case StudioAction.search:
        unawaited(_openSearch());
      case StudioAction.warp:
        _startWarp();
      case StudioAction.liquify:
        _startLiquify();
      case StudioAction.pixelArt:
        _setPixelArt(!_pixelArt);
      case StudioAction.practice:
        _openPractice();
      case StudioAction.shapes:
        _startShapes();
    }
  }

  @visibleForTesting
  void debugRunAction(StudioAction a) => _runAction(a);

  /// Keys for tools and commands, on any device with a keyboard.
  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (_typing) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space) {
      final held = e is! KeyUpEvent;
      if (held != _spaceHeld) setState(() => _spaceHeld = held);
      return KeyEventResult.handled;
    }
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    final cmd = keys.isControlPressed || keys.isMetaPressed;
    final shift = keys.isShiftPressed;
    final view = _viewKey.currentState;
    final repeat = e is KeyRepeatEvent;
    void Function()? action;
    if (cmd) {
      action = switch (k) {
        LogicalKeyboardKey.keyZ => shift ? _canvas?.redo : _undo,
        LogicalKeyboardKey.keyY => _canvas?.redo,
        LogicalKeyboardKey.keyN when !repeat => shift ? _addLayer : () => unawaited(_newDrawing()),
        LogicalKeyboardKey.keyJ when !repeat => _duplicateLayer,
        LogicalKeyboardKey.keyE when !repeat => () => _openPanel(Panel.share),
        LogicalKeyboardKey.comma when !repeat => _showSettings,
        LogicalKeyboardKey.digit0 => () => view?.fit(),
        LogicalKeyboardKey.equal || LogicalKeyboardKey.add => () => view?.zoomBy(1.25),
        LogicalKeyboardKey.minus => () => view?.zoomBy(0.8),
        LogicalKeyboardKey.keyA when !repeat => _selectAll,
        LogicalKeyboardKey.keyD when !repeat => _deselect,
        LogicalKeyboardKey.keyI when shift && !repeat => _invertSelection,
        LogicalKeyboardKey.keyU when !repeat => () => _openPanel(Panel.adjust),
        LogicalKeyboardKey.keyK || LogicalKeyboardKey.keyF when !repeat => () => unawaited(_openSearch()),
        LogicalKeyboardKey.keyX when shift && !repeat => _startLiquify,
        LogicalKeyboardKey.keyH when shift && !repeat => _openHistory,
        _ => null,
      };
    } else if (repeat) {
      final a = KeyTrigger.reserved(k) ? StudioAction.none : _settings.shortcuts[KeyTrigger(k)];
      action = a.repeats ? () => _runAction(a, shift: shift) : null;
    } else {
      final a = KeyTrigger.reserved(k) ? StudioAction.none : _settings.shortcuts[KeyTrigger(k)];
      action = switch (k) {
        _ when a != StudioAction.none => () => _runAction(a, shift: shift),
        LogicalKeyboardKey.slash when shift => _showShortcuts,
        LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter => () {
          if (_liquifying) {
            _endLiquify(keep: true);
          } else if (_tool == Tool.move) {
            _endTransform(apply: true);
          } else if (_tool == Tool.select) {
            _pickTool(_paintTool);
          }
        },
        LogicalKeyboardKey.escape => () {
          if (_liquifying) {
            _endLiquify(keep: false);
          } else if (_tool == Tool.move) {
            _endTransform(apply: false);
          } else {
            _closeAll();
          }
        },
        LogicalKeyboardKey.delete ||
        LogicalKeyboardKey.backspace => _outlines.isEmpty ? null : () => _canvas?.clearSelected(layer: _layer),
        _ => null,
      };
    }
    if (action == null) return KeyEventResult.ignored;
    action();
    return KeyEventResult.handled;
  }

  String get _chip => '${presetName(_preset)} · ${_brush.radius.round()} px';

  @override
  Widget build(BuildContext context) {
    final canvas = _canvas;
    final c = StudioColors.of(context);
    if (canvas == null) {
      return Scaffold(
        backgroundColor: c.desk,
        body: Center(
          child: _error == null
              ? CircularProgressIndicator(color: c.accent)
              : Padding(padding: const EdgeInsets.all(24), child: Text(tr('MPaint could not start.\n$_error'))),
        ),
      );
    }
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final form = formOf(size);
    _form = form;
    final left = _settings.leftHanded;
    final bars = !_barsHidden;
    final moving = _tool == Tool.move;
    // Liquify's bar takes the selection bar's place.
    final selecting = _tool == Tool.select || _liquifying || _warp != null || _shape != null;
    final dark = Theme.of(context).brightness == Brightness.dark;

    // Keep the fitted canvas clear of the bars, so strokes can start anywhere
    // on it.
    final fit = switch (form) {
      Form.phone => EdgeInsets.fromLTRB(
        pad.left + (left ? 12 : 76),
        pad.top + 70,
        pad.right + (left ? 76 : 12),
        pad.bottom + 140,
      ),
      Form.phoneLandscape => EdgeInsets.fromLTRB(pad.left + 76, pad.top + 12, pad.right + 76, pad.bottom + 12),
      Form.tablet => EdgeInsets.fromLTRB(pad.left + 90, pad.top + 90, pad.right + 90, pad.bottom + 60),
      Form.laptop => const EdgeInsets.all(24),
    };

    final canvasView = MPaintCanvasView(
      key: _viewKey,
      canvas: canvas,
      layer: _layer,
      penOnly: _settings.penOnly,
      palmRejection: _settings.palmRejection,
      panWithMouse: _spaceHeld,
      panOnly: _hand,
      penResponse: _settings.penResponse,
      symmetry: _symmetry,
      guides: _guides,
      eraser: _tool == Tool.eraser,
      smudge: _tool == Tool.smudge,
      wet: _tool == Tool.brush && !_onStrokeLayer ? _settings.wetFor(_preset.name.toLowerCase()) : null,
      onPick: _picking ? _setColor : null,
      onPickEnd: () => setState(() => _picking = false),
      onHoldPick: _settings.holdToPick && !moving && !selecting && !_liquifying && _tool != Tool.lines
          ? _setColor
          : null,
      cloneFrom: _tool == Tool.clone && _cloneSource != null ? _cloneFrom : null,
      onTapCanvas: _tool == Tool.clone && _cloneSource == null && !_picking
          ? _setCloneSource
          : _tool == Tool.fill && _fillMode == FillMode.bucket && !_picking
          ? (p) {
              canvas.fill(p, layer: _layer);
              _rememberColor();
            }
          : _tool == Tool.select && _wand && !_picking
          ? _wandAt
          : null,
      onDragLine: _tool == Tool.fill && _fillMode != FillMode.bucket && !_picking ? _gradient : null,
      transformLayer: moving,
      onLayerTransform: (t) => setState(() => _moveXf = t),
      onLasso: _tool == Tool.select && !_wand && !_picking ? _lasso : null,
      selectionOutlines: moving ? _movedOutlines() : _outlines,
      onFingerTap: (n) => _runAction(
        _settings.shortcuts[switch (n) {
          2 => OtherTrigger.tap2,
          3 => OtherTrigger.tap3,
          _ => OtherTrigger.tap4,
        }],
      ),
      onButton: _settings.shortcuts.buttonsUsed
          ? (b) => _runAction(
              _settings.shortcuts[switch (b) {
                MPaintButton.penButton => OtherTrigger.penButton,
                MPaintButton.penSecondButton => OtherTrigger.penSecondButton,
                MPaintButton.mouseBack => OtherTrigger.mouseBack,
                MPaintButton.mouseForward => OtherTrigger.mouseForward,
              }],
            )
          : null,
      onShapeSnapped: _settings.quickShape && !moving && !selecting ? _showShape : null,
      onStrokeEnd: () {
        // A new stroke drops the steps after it, so the slider starts over.
        if (_historyAt != null) setState(() => _historyAt = null);
        _adjustPreviewed = false;
        _rememberColor();
        _refreshReferenceSoon();
      },
      onCanvasDrag: _shape != null
          ? _onShapeDrag
          : _warp != null
          ? _onWarpDrag
          : _drills.isNotEmpty && _practiceKind != null
          ? _onDrillDrag
          : _liquifying
          ? _onLiquifyDrag
          : _tool == Tool.lines
          ? _onLinesDrag
          : null,
      overlay: _tool == Tool.lines || _warp != null || _shape != null || _pixelArt || _practiceKind != null
          ? (canvas, toScreen) => _paintOverlay(canvas, toScreen)
          : null,
      ringRadius: _liquifying ? _liqSize : null,
      onGuidesChanged: _liquifying || moving ? null : _setGuides,
      guidesEditing: _panel == Panel.guides,
      onViewChanged: (t) {
        if (form == Form.tablet || form == Form.laptop || _navOpen) setState(() => _view = t);
      },
      viewLocked: _viewLocked,
      deskColor: c.desk,
      fitPadding: fit,
    );
    final checkMatrix = _check.matrix;
    final Widget view = checkMatrix == null
        ? canvasView
        : ColorFiltered(colorFilter: ColorFilter.matrix(checkMatrix), child: canvasView);

    final dock = ToolDock(tool: _tool, preset: _preset, onTool: _pickTool);
    final rightPill = TopRightPill(
      color: _color,
      layersOpen: _panel == Panel.layers,
      colorOpen: _panel == Panel.color,
      onLayers: () => _openPanel(Panel.layers),
      onColor: () => _openPanel(Panel.color),
      onMore: () => setState(() {
        _showMore = !_showMore;
        _panel = Panel.none;
      }),
      leading: [
        if (form == Form.tablet)
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _openPanel(Panel.brushes),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              child: Text(tr(_chip), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ),
      ],
    );
    final title = TitlePill(
      title: _title,
      saved: _saved,
      onBack: _showGallery,
      sub: form == Form.tablet ? '${_saved ? 'Saved' : 'Saving…'} · ${canvas.width} × ${canvas.height}' : null,
    );
    final rail = ThumbRail(
      size: _brush.radius,
      minSize: _pixelArt ? 0.5 : 1,
      maxSize: _maxSize,
      opacity: _brush.opacity,
      onSize: (v) => _setBrush(_brush.copyWith(radius: v)),
      onOpacity: (v) => _setBrush(_brush.copyWith(opacity: v)),
      onUndo: (_stats?.canUndo ?? false) || moving ? _undo : null,
      onRedo: (_stats?.canRedo ?? false) ? canvas.redo : null,
      showUndo: form != Form.phoneLandscape,
      row: form == Form.phoneLandscape,
      lengths: switch (form) {
        Form.tablet || Form.laptop => (170, 130),
        Form.phoneLandscape => (150, 150),
        Form.phone => (size.height < 700 ? 100 : 130, size.height < 700 ? 76 : 96),
      },
    );
    final warp = _warp, shape = _shape;
    final selBar = shape != null
        ? ShapeBar(
            state: shape,
            more: _shapeMore,
            onMore: () => setState(() => _shapeMore = !_shapeMore),
            onChanged: () => setState(() {}),
            onUndoPoint: () => setState(shape.undoPoint),
            onCancel: () => _endShapes(keep: false),
            onDone: () => _endShapes(keep: true),
          )
        : warp != null
        ? WarpBar(
            kind: warp.kind,
            meshSize: warp.cols,
            more: _warpMore,
            onMore: () => setState(() => _warpMore = !_warpMore),
            onKind: (k) {
              setState(() {
                warp
                  ..kind = k
                  ..reset();
              });
              _sendWarp();
            },
            onMeshSize: (n) {
              setState(() => warp.resize(n));
              _sendWarp();
            },
            onReset: () {
              setState(warp.reset);
              _sendWarp();
            },
            onCancel: () => _endWarp(keep: false),
            onDone: () => _endWarp(keep: true),
          )
        : _liquifying
        ? LiquifyBar(
            mode: _liqMode,
            size: _liqSize,
            strength: _liqStrength,
            maxSize: _liqMaxSize,
            compact: size.width < 900,
            onMode: (m) => setState(() => _liqMode = m),
            onSize: (v) => setState(() => _liqSize = v.roundToDouble()),
            onStrength: (v) => setState(() => _liqStrength = v),
            onCancel: () => _endLiquify(keep: false),
            onDone: () => _endLiquify(keep: true),
          )
        : SelectionBar(
            mode: _selectMode,
            wand: _wand,
            onWand: (v) => setState(() {
              _wand = v;
              _everywhere = false;
            }),
            everywhere: _everywhere,
            onEverywhere: () => setState(() {
              _wand = true;
              _everywhere = true;
            }),
            onFeather: () => unawaited(_feather()),
            hasSelection: _outlines.isNotEmpty,
            compact: size.width < 640,
            onMode: (m) => setState(() => _selectMode = m),
            onInvert: _invertSelection,
            onClear: () => canvas.clearSelected(layer: _layer),
            onDeselect: _deselect,
            onDone: () => _pickTool(_paintTool),
          );
    final moveBar = _tweenFrom != null
        ? TweenBar(
            count: _tweenCount,
            onCount: (v) => setState(() => _tweenCount = v),
            onReset: () => _viewKey.currentState?.setLayerTransform(ViewTransform.identity),
            onCancel: _cancelTween,
            onMake: _makeTween,
          )
        : MoveBar(
            transform: _moveXf,
            compact: size.width < 430,
            onFlip: _flip,
            onReset: () => _viewKey.currentState?.setLayerTransform(ViewTransform.identity),
            onCancel: () => _endTransform(apply: false),
            onApply: () => _endTransform(apply: true),
          );
    final fillBar = _tool == Tool.lines
        ? LinesBar(
            bend: _bendLines,
            picked: _pickedLines.length,
            maxWidth: size.width - 24,
            onBend: (v) => setState(() => _bendLines = v),
            onAll: () => setState(() {
              _pickedLines = [
                for (final (i, o) in _lineOutlines.indexed)
                  if (!o.erase) i,
              ];
            }),
            onColour: () => _editLines((ids) => MPaintStrokeEdit.recolor(ids, _color)),
            onThicker: () => _editLines((ids) => MPaintStrokeEdit.resize(ids, 1.25)),
            onThinner: () => _editLines((ids) => MPaintStrokeEdit.resize(ids, 0.8)),
            onSmooth: () => _editLines((ids) => MPaintStrokeEdit.smooth(ids, 0.5)),
            onFront: () {
              final n = _pickedLines.length;
              _editLines((ids) => MPaintStrokeEdit.order(ids, toFront: true));
              setState(() => _pickedLines = [for (var i = _lineOutlines.length - n; i < _lineOutlines.length; i++) i]);
            },
            onBack: () {
              final n = _pickedLines.length;
              _editLines((ids) => MPaintStrokeEdit.order(ids, toFront: false));
              setState(() => _pickedLines = [for (var i = 0; i < n; i++) i]);
            },
            onCopy: () {
              final n = _pickedLines.length, before = _lineOutlines.length;
              _editLines((ids) => MPaintStrokeEdit.duplicate(ids, Offset(_canvasPx(16), _canvasPx(16))));
              setState(() => _pickedLines = [for (var i = before; i < before + n; i++) i]);
            },
            onDelete: () {
              _editLines(MPaintStrokeEdit.delete);
              setState(() => _pickedLines = const []);
            },
            onDone: () => _pickTool(Tool.brush),
          )
        : _tool == Tool.clone
        ? CloneBar(picking: _cloneSource == null, onSource: _pickCloneSourceAgain, onDone: () => _pickTool(Tool.brush))
        : FillBar(
            mode: _fillMode,
            onMode: (m) => setState(() => _fillMode = m),
            closeGaps: _settings.closeGaps,
            onCloseGaps: (v) {
              setState(() => _settings.closeGaps = v);
              _applyFillGap();
              if (v) _tipFor('gaps');
            },
          );
    final animBar = _historyAt != null
        ? HistoryBar(
            at: _historyAt!,
            total: _historyTotal,
            onChanged: _historyTo,
            onDone: () => setState(() => _historyAt = null),
          )
        : _animating
        ? _withSound(
            AnimationBar(
              count: _frames.length,
              current: _playing ? _playFrame : _frameIndex,
              playing: _playing,
              onion: _onion,
              fps: _fps,
              onFrame: _pickFrame,
              onAdd: _addFrame,
              onCopy: () => _addFrame(copy: true),
              onPlay: _togglePlay,
              onOnion: () {
                setState(() => _onion = !_onion);
                _showFrames();
              },
              onFps: _cycleFps,
              onClose: () => _setAnimating(false),
              onTween: _frames.isNotEmpty ? _startTween : null,
              onSound: () => unawaited(_pickSound()),
              hasSound: _sound != null,
              maxWidth: size.width - 24,
            ),
            size.width - 24,
          )
        : null;
    final filling = (_tool == Tool.fill || _tool == Tool.clone || _tool == Tool.lines) && !_picking;
    final hint = _practiceKind != null
        ? 'Practice'
        : _hand
        ? 'Drag to move the drawing. Tap the hand again to draw.'
        : _warp?.kind == WarpKind.mesh
        ? 'Drag the points to bend the layer'
        : _warp?.kind == WarpKind.pins
        ? 'Tap to put a pin, drag a pin to bend · tap a pin to take it away'
        : _warp?.kind == WarpKind.perspective
        ? 'Drag the four corners to put the layer in perspective'
        : _shape?.kind == ShapeKind.pen
        ? 'Tap for corners, drag for curves · tap the first point to close'
        : _shape != null
        ? 'Drag to draw the shape'
        : _liquifying
        ? 'Drag over the drawing to liquify it'
        : moving
        ? 'Drag to move · pinch to turn and resize'
        : selecting
        ? (_wand
              ? (_everywhere ? 'Tap a colour to select it everywhere' : 'Tap a colour to select the area around it')
              : 'Draw around what you want to select')
        : _tool == Tool.clone && !_picking
        ? (_cloneSource == null ? 'Tap where to copy from' : 'Paint to copy from the spot you picked')
        : _tool == Tool.lines
        ? (_bendLines
              ? 'Drag a line to bend it'
              : _pickedLines.isEmpty
              ? 'Tap a line to pick it, or draw round several'
              : 'Drag a picked line to move it')
        : filling && _fillMode != FillMode.bucket
        ? (_fillMode == FillMode.radial
              ? 'Drag from the middle outwards for a round gradient'
              : 'Drag across the drawing for a gradient')
        : _check != ViewCheck.none
        ? '${tr(_check.title)} · ${tr('only the screen changes')}'
        : null;
    final timing = _settings.showTiming && _stats != null ? TimingChip(stats: _stats!) : null;

    Widget at({double? l, double? t, double? r, double? b, required Widget child}) =>
        Positioned(left: l, top: t, right: r, bottom: b, child: child);
    Widget centered({double? t, double? b, required Widget child}) => Positioned(
      left: 0,
      right: 0,
      top: t,
      bottom: b,
      child: Center(child: child),
    );
    if (form == Form.laptop) {
      return _laptop(
        context,
        canvas: canvas,
        view: view,
        hint: hint,
        timing: timing,
        selBar: selBar,
        moveBar: moveBar,
        fillBar: filling ? fillBar : null,
        animBar: animBar,
      );
    }
    final top = pad.top + 12;
    final children = <Widget>[Positioned.fill(child: view)];
    final showPad = bars && _settings.viewButtons && !_liquifying;
    ViewPad viewPad({bool vertical = true}) => ViewPad(
      vertical: vertical,
      hand: _hand,
      onHand: () => setState(() => _hand = !_hand),
      onZoomIn: () => _viewKey.currentState?.zoomBy(1.25),
      onZoomOut: () => _viewKey.currentState?.zoomBy(0.8),
      onTurnLeft: () => _viewKey.currentState?.rotateBy(-math.pi / 12),
      onTurnRight: () => _viewKey.currentState?.rotateBy(math.pi / 12),
      onFit: () => _viewKey.currentState?.fit(),
      flipped: _viewKey.currentState?.flipped ?? false,
      onFlip: _flipView,
    );
    if (bars) {
      switch (form) {
        case Form.phone:
          children.addAll([
            at(l: pad.left + 12, t: top, child: title),
            at(r: pad.right + 12, t: top, child: rightPill),
            Positioned(
              left: left ? null : pad.left + 12,
              right: left ? pad.right + 12 : null,
              top: pad.top + 70,
              bottom: pad.bottom + 140,
              child: Center(child: rail),
            ),
            if (hint != null) centered(t: pad.top + 72, child: _hintOr(hint)),
            if (timing != null && hint == null) at(r: pad.right + 14, t: pad.top + 72, child: timing),
            if (showPad)
              Positioned(
                left: left ? pad.left + 12 : null,
                right: left ? null : pad.right + 12,
                top: pad.top + 120,
                bottom: pad.bottom + 140,
                child: Center(child: viewPad()),
              ),
            if (animBar != null) centered(b: pad.bottom + (moving || selecting ? 150 : 140), child: animBar),
            if (moving)
              centered(b: pad.bottom + 22, child: moveBar)
            else if (selecting)
              centered(b: pad.bottom + 22, child: selBar)
            else ...[
              centered(
                b: pad.bottom + 84,
                child: filling ? fillBar : HintChip(_chip, onTap: () => _openPanel(Panel.brushes)),
              ),
              centered(b: pad.bottom + 22, child: dock),
            ],
          ]);
        case Form.phoneLandscape:
          final toolRail = ToolDock(
            tool: _tool,
            preset: _preset,
            onTool: _pickTool,
            vertical: true,
            size: 44,
            leading: [ToolButton(icon: 'back', label: tr('My drawings'), onPressed: _showGallery)],
          );
          final undo = Pill(
            children: [
              ToolButton(icon: 'undo', label: tr('Undo'), onPressed: rail.onUndo),
              ToolButton(icon: 'redo', label: tr('Redo'), onPressed: rail.onRedo),
            ],
          );
          children.addAll([
            Positioned(
              left: left ? null : pad.left + 12,
              right: left ? pad.right + 12 : null,
              top: 0,
              bottom: 0,
              child: Center(child: toolRail),
            ),
            centered(t: top, child: _hintOr(hint ?? '$_title · $_chip')),
            at(l: left ? pad.left + 12 : null, r: left ? null : pad.right + 12, t: top, child: rightPill),
            if (!moving && !selecting) ...[
              at(l: left ? pad.left + 12 : null, r: left ? null : pad.right + 12, t: pad.top + 74, child: rail),
              at(l: left ? pad.left + 12 : null, r: left ? null : pad.right + 12, b: pad.bottom + 12, child: undo),
            ],
            if (timing != null) at(l: pad.left + 80, b: pad.bottom + 12, child: timing),
            if (showPad && !moving && !selecting && !filling && animBar == null)
              centered(b: pad.bottom + 12, child: viewPad(vertical: false)),
            if (moving) centered(b: pad.bottom + 12, child: moveBar),
            if (selecting) centered(b: pad.bottom + 12, child: selBar),
            if (filling) centered(b: pad.bottom + 12, child: fillBar),
            if (animBar != null) centered(b: pad.bottom + (moving || selecting || filling ? 70 : 12), child: animBar),
          ]);
        case Form.tablet:
          children.addAll([
            at(l: pad.left + 16, t: pad.top + 16, child: title),
            at(r: pad.right + 16, t: pad.top + 16, child: rightPill),
            if (hint != null)
              centered(t: pad.top + 22, child: _hintOr(hint))
            else
              centered(t: pad.top + 14, child: dock),
            Positioned(
              left: left ? null : pad.left + 16,
              right: left ? pad.right + 16 : null,
              top: 0,
              bottom: 0,
              child: Center(child: rail),
            ),
            at(
              l: pad.left + 16,
              b: pad.bottom + 16,
              child: HintChip(
                '${(_view.scale * 100).round()}% · ${(_view.rotation * 180 / 3.14159265).round()}°',
                onTap: () => _viewKey.currentState?.fit(),
              ),
            ),
            if (timing != null) at(l: pad.left + 16, t: pad.top + 84, child: timing),
            if (showPad)
              Positioned(
                left: left ? pad.left + 16 : null,
                right: left ? null : pad.right + 16,
                top: 0,
                bottom: 0,
                child: Center(child: viewPad()),
              ),
            if (moving) centered(b: pad.bottom + 20, child: moveBar),
            if (selecting) centered(b: pad.bottom + 20, child: selBar),
            if (filling) centered(b: pad.bottom + 20, child: fillBar),
            if (animBar != null) centered(b: pad.bottom + (moving || selecting || filling ? 84 : 20), child: animBar),
          ]);
        case Form.laptop:
          break;
      }
    }

    // Panels.
    final panelBody = switch (_panel) {
      Panel.none => null,
      Panel.brushes => BrushesSheet(
        preset: _preset,
        onPick: _pickPreset,
        mine: _settings.myBrushes,
        onPickMine: _pickMine,
        onDeleteMine: _deleteMine,
        onImport: () => unawaited(_importBrushes()),
        onExport: () => unawaited(_exportBrushes()),
        onSettings: (p) => setState(() {
          _settingsPreset = p;
          _panel = Panel.brushSettings;
        }),
        onClose: _closeAll,
      ),
      Panel.brushSettings => BrushSettingsSheet(
        preset: _settingsPreset,
        brush: _brushes[_settingsPreset] ?? BrushSettings.preset(_settingsPreset),
        maxSize: _maxSize,
        onChanged: (b) => _setBrush(b, _settingsPreset),
        advanced: _settings.showAdvanced,
        wet: _settings.wetFor(_settingsPreset.name.toLowerCase()),
        onWet: (v) => setState(() => _settings.setWet(_settingsPreset.name.toLowerCase(), v)),
        tip: _tips[_settingsPreset],
        onTip: (t) => _setTip(_settingsPreset, t),
        onTipFromPicture: () => unawaited(_tipFromPicture()),
        onSave: () => unawaited(_saveMine()),
        onBack: () => setState(() => _panel = Panel.brushes),
        onClose: _closeAll,
      ),
      Panel.color => ColorSheet(
        color: _color,
        recent: _recent,
        palette: palette,
        picking: _picking,
        onChanged: _setColor,
        myPalette: _settings.myPalette,
        myPaletteName: _settings.myPaletteName,
        onImportPalette: () => unawaited(_importPalette()),
        onExportPalette: () => unawaited(_exportPalette()),
        onPaletteFromDrawing: _paletteFromDrawing,
        advanced: _settings.showAdvanced,
        onEyedropper: () => setState(() {
          _picking = true;
          _panel = Panel.none;
        }),
        onClose: _closeAll,
      ),
      Panel.layers => LayersSheet(
        canvas: canvas,
        layers: _layers,
        selected: _layer,
        onSelect: (id) {
          setState(() => _layer = id);
          if (_animating) _showFrames();
        },
        onGroupsChanged: () => setState(() {}),
        onComps: () => _openPanel(Panel.comps),
        onEditLines: () => _pickTool(Tool.lines),
        onAddAdjustment: _addAdjustment,
        onEditAdjustment: _editAdjustment,
        onClose: _closeAll,
      ),
      Panel.adjust => _adjustSheet(),
      Panel.text => TextSheet(
        key: ValueKey('text-$_layer-${_textEditing.hashCode}'),
        color: _color,
        userFonts: _userFonts,
        editing: _textEditing,
        onUpdate: (spec) => unawaited(_changeText(spec)),
        onAdd: (spec) => unawaited(_addText(spec)),
        onClose: _closeAll,
      ),
      Panel.share => ShareSheet(
        title: _title,
        subtitle: '${canvas.width} × ${canvas.height} px · ${_layers.length} layer${_layers.length == 1 ? '' : 's'}',
        canVideo: MPaintTimelapse.canEncodeVideo && _settings.timelapse,
        animation: _animating && _frames.length > 1,
        canAnimationVideo: MPaintTimelapse.canEncodeVideo,
        advanced: _settings.showAdvanced,
        onShare: (f) {
          _closeAll();
          unawaited(_export(f));
        },
        onClose: _closeAll,
      ),
      Panel.symmetry => SymmetrySheet(
        symmetry: _symmetry,
        canvasSize: Size(canvas.width.toDouble(), canvas.height.toDouble()),
        onChanged: _setSymmetry,
        onClose: _closeAll,
      ),
      Panel.paper => PaperSheet(
        choice: _paper,
        advanced: _settings.showAdvanced,
        onChanged: _setPaper,
        onClose: _closeAll,
      ),
      Panel.storyboard => _storyboardSheet(),
      Panel.guides => GuidesSheet(
        guides: _guides,
        canvasSize: Size(canvas.width.toDouble(), canvas.height.toDouble()),
        onChanged: _setGuides,
        onClose: _closeAll,
      ),
      Panel.check => ViewCheckSheet(
        value: _check,
        onChanged: (v) => setState(() => _check = v),
        onClose: _closeAll,
        onPrint: _openPrintPreview,
      ),
      Panel.comps => LayerCompsSheet(
        comps: _notes.comps,
        onApply: _applyComp,
        onAdd: () => unawaited(_addComp()),
        onUpdate: _updateComp,
        onRename: (i) => unawaited(_renameComp(i)),
        onDelete: _deleteComp,
        onClose: _closeAll,
      ),
      Panel.comic => ComicPageSheet(
        page: Size(canvas.width.toDouble(), canvas.height.toDouble()),
        onAdd: (l, m, g, w) => unawaited(_addPanels(l, m, g, w)),
        onClose: _closeAll,
      ),
      Panel.templates => TemplatesSheet(
        page: Size(canvas.width.toDouble(), canvas.height.toDouble()),
        onLines: (l, g) => unawaited(_addWritingLines(l, g)),
        onRangoli: (r, d) => unawaited(_startRangoli(r, d)),
        onClose: _closeAll,
      ),
    };
    final pill = _padPill(context, pad.bottom + (form == Form.phone ? 150 : 16));
    if (pill != null) children.add(pill);
    if (panelBody != null) {
      final scroll = SingleChildScrollView(child: panelBody);
      switch (form) {
        case Form.phone:
          // Adjustments keep the drawing in sight, so their preview shows.
          final adjusting = _panel == Panel.adjust;
          children.addAll([
            Positioned.fill(
              child: _Scrim(onTap: _closeAll, clear: adjusting),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: adjusting
                      ? (size.height * 0.48).clamp(200, 640)
                      : (size.height - pad.top - 40).clamp(200, 640),
                ),
                child: _SheetBox(
                  radius: const BorderRadius.vertical(top: Radius.circular(26)),
                  padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + pad.bottom),
                  handle: true,
                  child: scroll,
                ),
              ),
            ),
          ]);
        case Form.phoneLandscape:
          children.addAll([
            Positioned.fill(
              child: _Scrim(onTap: _closeAll, clear: _panel == Panel.adjust),
            ),
            Positioned(
              top: 0,
              bottom: 0,
              right: left ? null : 0,
              left: left ? 0 : null,
              width: 372 + (left ? pad.left : pad.right),
              child: _SheetBox(
                radius: left
                    ? const BorderRadius.horizontal(right: Radius.circular(26))
                    : const BorderRadius.horizontal(left: Radius.circular(26)),
                padding: EdgeInsets.fromLTRB(
                  18 + (left ? pad.left : 0),
                  16 + pad.top,
                  18 + (left ? 0 : pad.right),
                  20 + pad.bottom,
                ),
                child: scroll,
              ),
            ),
          ]);
        case Form.tablet:
          children.addAll([
            Positioned.fill(child: _Scrim(onTap: _closeAll, clear: true)),
            Positioned(
              right: pad.right + 16,
              top: pad.top + 86,
              width: 372,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: (size.height - pad.top - 110).clamp(200, 720)),
                child: _SheetBox(
                  radius: BorderRadius.circular(22),
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                  border: true,
                  child: scroll,
                ),
              ),
            ),
          ]);
        case Form.laptop:
          break;
      }
    }
    if (_showMore) {
      children.addAll([
        Positioned.fill(child: _Scrim(onTap: _closeAll, clear: true)),
        Positioned(
          right: form == Form.phoneLandscape && left ? null : pad.right + 12,
          left: form == Form.phoneLandscape && left ? pad.left + 12 : null,
          top: pad.top + (form == Form.tablet ? 86 : 70),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: size.height - pad.top - pad.bottom - (form == Form.tablet ? 98 : 82),
            ),
            child: MoreMenu(
              penOnly: _settings.penOnly,
              dark: dark,
              timing: _settings.showTiming,
              onShare: () => _openPanel(Panel.share),
              onNew: _newDrawing,
              onDrawings: _showGallery,
              onFit: () {
                _closeAll();
                _viewKey.currentState?.fit();
              },
              onSettings: _showSettings,
              onSymmetry: () => _openPanel(Panel.symmetry),
              symmetryOn: !_symmetry.isOff,
              onGuides: () => _openPanel(Panel.guides),
              guidesOn: !_guides.isOff,
              onTimelapse: _watchTimelapse,
              onAdjust: () => _openPanel(Panel.adjust),
              onText: () => _openText(),
              onPicture: () => unawaited(_importPicture()),
              onAnimation: () => _setAnimating(!_animating),
              animating: _animating,
              onLiquify: _startLiquify,
              onReference: _openReference,
              onModel: _toggleModel,
              onWarp: () => _startWarp(),
              onPaper: () => _openPanel(Panel.paper),
              onShapes: _startShapes,
              onStoryboard: _openStoryboard,
              palmRejection: _settings.palmRejection,
              onPalmRejection: (v) => _settings.palmRejection = v,
              onPractice: _openPractice,
              onTogether: _openTogether,
              onPixelArt: () => _setPixelArt(!_pixelArt),
              pixelArt: _pixelArt,
              onNavigator: _openNavigator,
              onClone: () => _pickTool(Tool.clone),
              onLines: () => _pickTool(Tool.lines),
              onPadHost: () => unawaited(_startPad()),
              onPad: _openPad,
              onWrap: () => _setWrap(!_wrap),
              wrapOn: _wrap,
              onCheck: () => _openPanel(Panel.check),
              onComic: () => _openPanel(Panel.comic),
              onPose: _openPose,
              onTemplates: () => _openPanel(Panel.templates),
              onHistory: _openHistory,
              checkOn: _check != ViewCheck.none,
              onSearch: () => unawaited(_openSearch()),
              onPenOnly: (v) => _settings.penOnly = v,
              onDark: (v) => _settings.theme = v ? ThemeMode.dark : ThemeMode.light,
              onTiming: (v) => _settings.showTiming = v,
            ),
          ),
        ),
      ]);
    }
    final floatArea = Rect.fromLTRB(
      pad.left + 8,
      pad.top + (form == Form.phoneLandscape ? 8 : 64),
      size.width - pad.right - 8,
      size.height - pad.bottom - (form == Form.phoneLandscape ? 8 : 150),
    );
    if (_refOpen) children.add(_referenceWindow(floatArea));
    if (_modelOpen) children.add(_modelWindow(floatArea));
    if (_navOpen) children.add(_navigatorWindow(floatArea));
    if (_picking) {
      children.add(centered(t: pad.top + 72, child: const HintChip('Touch the drawing to pick a colour')));
    } else if (_shapeNote != null) {
      children.add(centered(t: pad.top + (form == Form.tablet ? 86 : 72), child: HintChip(_shapeNote!)));
    }

    return Focus(
      focusNode: _keys,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        backgroundColor: c.desk,
        body: Stack(children: children),
      ),
    );
  }

  /// The computer layout: menus across the top, tools on the left, brush,
  /// colour and layers always open on the right, and a status bar.
  /// While the drawing pad link is on: who is drawing, or the code to give.
  Widget? _padPill(BuildContext context, double bottom) {
    final padHost = _padHost;
    final c = StudioColors.of(context);
    final together = _together;
    if (padHost == null && together != null) {
      final name = together.partner.value;
      return Positioned(
        left: 0,
        right: 0,
        bottom: bottom,
        child: Center(
          child: Material(
            key: const Key('together pill'),
            color: c.text,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => unawaited(_showTogetherStatus(together)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Text(
                  name != null
                      ? tr('Drawing with $name')
                      : tr('Waiting for someone to join · code ${together is TogetherHost ? together.code : ''}'),
                  style: TextStyle(color: c.bar, fontSize: 13),
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (padHost == null) return null;
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom,
      child: Center(
        child: Material(
          key: const Key('pad link pill'),
          color: c.text,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => unawaited(_showPadSheet(padHost)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
              child: ValueListenableBuilder<String?>(
                valueListenable: padHost.pad,
                builder: (context, name, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Text(
                      name != null ? tr('Drawing from $name') : tr('Waiting for a pad · code ${padHost.code}'),
                      style: TextStyle(color: c.bar, fontSize: 13),
                    ),
                    TextButton(
                      onPressed: () => unawaited(_stopPad()),
                      child: Text(tr('Stop'), style: TextStyle(color: c.bar)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _laptop(
    BuildContext context, {
    required MPaintCanvas canvas,
    required Widget view,
    required String? hint,
    required Widget? timing,
    required Widget selBar,
    required Widget moveBar,
    Widget? fillBar,
    Widget? animBar,
  }) {
    final c = StudioColors.of(context);
    final left = _settings.leftHanded;
    final bars = !_barsHidden;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final moving = _tool == Tool.move,
        selecting = _tool == Tool.select || _liquifying || _warp != null || _shape != null;
    final actions = LaptopMenuActions(
      onNew: () => unawaited(_newDrawing()),
      onDrawings: () => unawaited(_showGallery()),
      onShare: () => _openPanel(Panel.share),
      onSettings: _showSettings,
      onUndo: (_stats?.canUndo ?? false) || moving ? _undo : null,
      onRedo: (_stats?.canRedo ?? false) ? canvas.redo : null,
      onEyedropper: () => setState(() => _picking = true),
      onAddLayer: _addLayer,
      onDuplicateLayer: _duplicateLayer,
      onDeleteLayer: _layers.length > 1 && _layer != null ? _deleteLayer : null,
      onLasso: () => _pickTool(Tool.select),
      onSelectAll: _selectAll,
      onDeselect: _outlines.isEmpty ? null : _deselect,
      onInvert: _outlines.isEmpty ? null : _invertSelection,
      onClearSelected: _outlines.isEmpty ? null : () => canvas.clearSelected(layer: _layer),
      onFit: () => _viewKey.currentState?.fit(),
      onZoomIn: () => _viewKey.currentState?.zoomBy(1.25),
      onZoomOut: () => _viewKey.currentState?.zoomBy(0.8),
      onTurnLeft: () => _viewKey.currentState?.rotateBy(-math.pi / 12),
      onTurnRight: () => _viewKey.currentState?.rotateBy(math.pi / 12),
      onFlip: _flipView,
      flipped: _viewKey.currentState?.flipped ?? false,
      onPadHost: () => unawaited(_startPad()),
      onHideBars: () => setState(() => _barsHidden = !_barsHidden),
      onSymmetry: () => _openPanel(Panel.symmetry),
      onGuides: () => _openPanel(Panel.guides),
      onTimelapse: _watchTimelapse,
      onDark: (v) => _settings.theme = v ? ThemeMode.dark : ThemeMode.light,
      onTiming: (v) => _settings.showTiming = v,
      onAdjust: () => _openPanel(Panel.adjust),
      onText: () => _openText(),
      onPicture: () => unawaited(_importPicture()),
      onAnimation: _setAnimating,
      animating: _animating,
      onLiquify: _startLiquify,
      onReference: _openReference,
      modelOpen: _modelOpen,
      onModel: _toggleModel,
      onWarp: () => _startWarp(),
      onPerspective: () => _startWarp(WarpKind.perspective),
      onPaper: () => _openPanel(Panel.paper),
      onShapes: _startShapes,
      onStoryboard: _openStoryboard,
      onPractice: _openPractice,
      onTogether: _openTogether,
      onPixelArt: () => _setPixelArt(!_pixelArt),
      pixelArt: _pixelArt,
      referenceOpen: _refOpen,
      onNavigator: _openNavigator,
      navigatorOpen: _navOpen,
      onClone: () => _pickTool(Tool.clone),
      onLines: () => _pickTool(Tool.lines),
      onWrap: _setWrap,
      wrapOn: _wrap,
      onCheck: () => _openPanel(Panel.check),
      onComic: () => _openPanel(Panel.comic),
      onPose: _openPose,
      onTemplates: () => _openPanel(Panel.templates),
      onHistory: _openHistory,
      onSearch: () => unawaited(_openSearch()),
      onWand: () {
        _pickTool(Tool.select);
        setState(() => _wand = true);
      },
      onFeather: _outlines.isEmpty ? null : () => unawaited(_feather()),
      onShortcuts: _showShortcuts,
      onAbout: _showAbout,
      dark: dark,
      timing: _settings.showTiming,
    );
    final rail = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 12,
        children: [
          ToolDock(tool: _tool, preset: _preset, onTool: _pickTool, vertical: true, size: 44, shortcuts: true),
          Pill(
            vertical: true,
            radius: 22,
            children: [
              ToolButton(
                icon: 'dropper',
                label: tr('Pick a colour (I)'),
                selected: _picking,
                size: 44,
                onPressed: () => setState(() => _picking = !_picking),
              ),
              ToolButton(icon: 'undo', label: tr('Undo'), size: 44, onPressed: actions.onUndo),
              ToolButton(icon: 'redo', label: tr('Redo'), size: 44, onPressed: actions.onRedo),
            ],
          ),
        ],
      ),
    );
    final dock = Container(
      width: 340,
      decoration: BoxDecoration(
        color: c.sheet,
        border: Border(
          left: left ? BorderSide.none : BorderSide(color: c.line),
          right: left ? BorderSide(color: c.line) : BorderSide.none,
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BrushesSheet(
              preset: _preset,
              compact: true,
              onPick: _pickPreset,
              mine: _settings.myBrushes,
              onPickMine: _pickMine,
              onDeleteMine: _deleteMine,
              onImport: () => unawaited(_importBrushes()),
              onExport: () => unawaited(_exportBrushes()),
              onSettings: (p) => setState(() {
                _settingsPreset = p;
                _panel = Panel.brushSettings;
              }),
            ),
            LabeledSlider(
              label: tr('Size'),
              value: _brush.radius,
              min: _pixelArt ? 0.5 : 1,
              max: _maxSize,
              text: _pixelArt ? '${(_brush.radius * 2).round()} px' : '${_brush.radius.round()} px',
              onChanged: (v) => _setBrush(_brush.copyWith(radius: v)),
            ),
            LabeledSlider(
              label: tr('Opacity'),
              value: _brush.opacity,
              min: 0.05,
              onChanged: (v) => _setBrush(_brush.copyWith(opacity: v)),
            ),
            const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider()),
            ColorSheet(
              color: _color,
              recent: _recent,
              palette: palette,
              picking: _picking,
              onChanged: _setColor,
              myPalette: _settings.myPalette,
              myPaletteName: _settings.myPaletteName,
              onImportPalette: () => unawaited(_importPalette()),
              onExportPalette: () => unawaited(_exportPalette()),
              onPaletteFromDrawing: _paletteFromDrawing,
              advanced: _settings.showAdvanced,
              onEyedropper: () => setState(() => _picking = true),
            ),
            const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider()),
            LayersSheet(
              canvas: canvas,
              layers: _layers,
              selected: _layer,
              onSelect: (id) {
                setState(() => _layer = id);
                if (_animating) _showFrames();
              },
              onComps: () => _openPanel(Panel.comps),
              onEditLines: () => _pickTool(Tool.lines),
              onAddAdjustment: _addAdjustment,
              onEditAdjustment: _editAdjustment,
              onGroupsChanged: () => setState(() {}),
            ),
          ],
        ),
      ),
    );
    final area = Stack(
      children: [
        Positioned.fill(child: view),
        ?_padPill(context, 20),
        if (hint != null) Positioned(top: 14, left: 0, right: 0, child: Center(child: _hintOr(hint))),
        if (_picking)
          const Positioned(
            top: 14,
            left: 0,
            right: 0,
            child: Center(child: HintChip('Click the drawing to pick a colour')),
          ),
        if (_shapeNote != null && !_picking)
          Positioned(top: 14, left: 0, right: 0, child: Center(child: HintChip(_shapeNote!))),
        if (timing != null) Positioned(top: 14, right: 14, child: timing),
        if (_refOpen || _navOpen || _modelOpen)
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                children: [
                  if (_refOpen) _referenceWindow(Offset.zero & box.biggest),
                  if (_modelOpen) _modelWindow(Offset.zero & box.biggest),
                  if (_navOpen) _navigatorWindow(Offset.zero & box.biggest),
                ],
              ),
            ),
          ),
        if (moving) Positioned(bottom: 20, left: 0, right: 0, child: Center(child: moveBar)),
        if (selecting) Positioned(bottom: 20, left: 0, right: 0, child: Center(child: selBar)),
        if (fillBar != null) Positioned(bottom: 20, left: 0, right: 0, child: Center(child: fillBar)),
        if (animBar != null)
          Positioned(
            bottom: moving || selecting || fillBar != null ? 84 : 20,
            left: 0,
            right: 0,
            child: Center(child: animBar),
          ),
      ],
    );
    final dialog = switch (_panel) {
      Panel.brushSettings => BrushSettingsSheet(
        preset: _settingsPreset,
        brush: _brushes[_settingsPreset] ?? BrushSettings.preset(_settingsPreset),
        maxSize: _maxSize,
        onChanged: (b) => _setBrush(b, _settingsPreset),
        advanced: _settings.showAdvanced,
        wet: _settings.wetFor(_settingsPreset.name.toLowerCase()),
        onWet: (v) => setState(() => _settings.setWet(_settingsPreset.name.toLowerCase(), v)),
        tip: _tips[_settingsPreset],
        onTip: (t) => _setTip(_settingsPreset, t),
        onTipFromPicture: () => unawaited(_tipFromPicture()),
        onSave: () => unawaited(_saveMine()),
        onClose: _closeAll,
      ),
      Panel.adjust => _adjustSheet(),
      Panel.text => TextSheet(
        key: ValueKey('text-$_layer-${_textEditing.hashCode}'),
        color: _color,
        userFonts: _userFonts,
        editing: _textEditing,
        onUpdate: (spec) => unawaited(_changeText(spec)),
        onAdd: (spec) => unawaited(_addText(spec)),
        onClose: _closeAll,
      ),
      Panel.share => ShareSheet(
        title: _title,
        subtitle: '${canvas.width} × ${canvas.height} px · ${_layers.length} layer${_layers.length == 1 ? '' : 's'}',
        canVideo: MPaintTimelapse.canEncodeVideo && _settings.timelapse,
        animation: _animating && _frames.length > 1,
        canAnimationVideo: MPaintTimelapse.canEncodeVideo,
        advanced: _settings.showAdvanced,
        onShare: (f) {
          _closeAll();
          unawaited(_export(f));
        },
        onClose: _closeAll,
      ),
      Panel.symmetry => SymmetrySheet(
        symmetry: _symmetry,
        canvasSize: Size(canvas.width.toDouble(), canvas.height.toDouble()),
        onChanged: _setSymmetry,
        onClose: _closeAll,
      ),
      Panel.paper => PaperSheet(
        choice: _paper,
        advanced: _settings.showAdvanced,
        onChanged: _setPaper,
        onClose: _closeAll,
      ),
      Panel.storyboard => _storyboardSheet(),
      Panel.guides => GuidesSheet(
        guides: _guides,
        canvasSize: Size(canvas.width.toDouble(), canvas.height.toDouble()),
        onChanged: _setGuides,
        onClose: _closeAll,
      ),
      Panel.check => ViewCheckSheet(
        value: _check,
        onChanged: (v) => setState(() => _check = v),
        onClose: _closeAll,
        onPrint: _openPrintPreview,
      ),
      Panel.comps => LayerCompsSheet(
        comps: _notes.comps,
        onApply: _applyComp,
        onAdd: () => unawaited(_addComp()),
        onUpdate: _updateComp,
        onRename: (i) => unawaited(_renameComp(i)),
        onDelete: _deleteComp,
        onClose: _closeAll,
      ),
      Panel.comic => ComicPageSheet(
        page: Size(canvas.width.toDouble(), canvas.height.toDouble()),
        onAdd: (l, m, g, w) => unawaited(_addPanels(l, m, g, w)),
        onClose: _closeAll,
      ),
      Panel.templates => TemplatesSheet(
        page: Size(canvas.width.toDouble(), canvas.height.toDouble()),
        onLines: (l, g) => unawaited(_addWritingLines(l, g)),
        onRangoli: (r, d) => unawaited(_startRangoli(r, d)),
        onClose: _closeAll,
      ),
      _ => null,
    };
    final size = MediaQuery.sizeOf(context);
    return Focus(
      focusNode: _keys,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        backgroundColor: c.desk,
        body: Stack(
          children: [
            Column(
              children: [
                if (bars) LaptopMenuBar(actions: actions, title: _title, saved: _saved),
                Expanded(
                  child: Row(
                    children: [
                      if (bars && !left) rail,
                      if (bars && left) dock,
                      Expanded(child: area),
                      if (bars && left) rail,
                      if (bars && !left) dock,
                    ],
                  ),
                ),
                if (bars)
                  LaptopStatusBar(
                    canvasSize: Size(canvas.width.toDouble(), canvas.height.toDouble()),
                    zoom: _view.scale / MediaQuery.devicePixelRatioOf(context),
                    turn: _view.rotation * 180 / math.pi,
                    tool: switch (_tool) {
                      Tool.brush => '${presetName(_preset)} · B',
                      Tool.smudge => 'Smudge · S',
                      Tool.eraser => 'Eraser · E',
                      Tool.fill => switch (_fillMode) {
                        FillMode.bucket => 'Fill · G',
                        FillMode.linear => 'Gradient · G',
                        FillMode.radial => 'Round gradient · G',
                      },
                      Tool.select => _wand ? 'Magic wand · W' : 'Lasso · L',
                      Tool.move => 'Move · V',
                      Tool.clone => 'Clone · C',
                      Tool.lines => 'Edit lines · A',
                    },
                    onFit: actions.onFit,
                  ),
              ],
            ),
            if (dialog != null && _panel == Panel.adjust) ...[
              // Beside the drawing, so its preview stays in view.
              Positioned.fill(child: _Scrim(onTap: _closeAll, clear: true)),
              Positioned(
                right: left ? null : 24,
                left: left ? 24 : null,
                top: 72,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 360, maxHeight: (size.height - 120).clamp(200, 720)),
                  child: _SheetBox(
                    radius: BorderRadius.circular(22),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                    border: true,
                    child: SingleChildScrollView(child: dialog),
                  ),
                ),
              ),
            ] else if (dialog != null) ...[
              Positioned.fill(child: _Scrim(onTap: _closeAll)),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 420, maxHeight: (size.height - 80).clamp(200, 720)),
                  child: _SheetBox(
                    radius: BorderRadius.circular(22),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                    border: true,
                    child: SingleChildScrollView(child: dialog),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Scrim extends StatelessWidget {
  const _Scrim({required this.onTap, this.clear = false});
  final VoidCallback onTap;

  /// Closes on a tap outside without darkening the canvas.
  final bool clear;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tr('Close panel'),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ColoredBox(color: clear ? Colors.transparent : StudioColors.of(context).scrim),
    ),
  );
}

class _SheetBox extends StatelessWidget {
  const _SheetBox({
    required this.radius,
    required this.padding,
    required this.child,
    this.handle = false,
    this.border = false,
  });
  final BorderRadius radius;
  final EdgeInsets padding;
  final Widget child;
  final bool handle, border;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Material(
      color: c.sheet,
      borderRadius: radius,
      elevation: 0,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: radius,
          border: border ? Border.all(color: c.line) : null,
          boxShadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 30, offset: Offset(0, -8))],
        ),
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (handle)
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(3)),
                ),
              ),
            Flexible(child: child),
          ],
        ),
      ),
    );
  }
}

/// What a drag with Edit lines is doing.
enum _LineDrag { none, move, bend, lasso }
