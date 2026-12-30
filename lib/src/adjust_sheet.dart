import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// The adjustments and filters the Adjust panel offers.
enum Adjustment {
  hueSaturation('Hue and saturation', 'Shift colours, make them stronger or greyer'),
  brightnessContrast('Brightness and contrast', 'Lighter, darker, flatter or punchier'),
  levels('Levels', 'Set the darkest and lightest points'),
  curves('Curves', 'Bend the tones: drag the line, tap to add a point'),
  colorBalance('Colour balance', 'Warm up or cool down shadows, midtones and highlights'),
  gradientMap('Gradient map', 'Repaint light and dark with two colours'),
  blur('Blur', 'Soften everything evenly'),
  motionBlur('Motion blur', 'Streak it in one direction'),
  sharpen('Sharpen', 'Crisper edges'),
  noise('Noise', 'Add film-like grain'),
  pixelate('Pixelate', 'Big square pixels'),
  halftone('Halftone', 'Printed comic dots'),
  glitch('Glitch', 'Split colours and slipped rows'),
  bloom('Glow', 'A soft glow around bright parts'),
  posterize('Posterize', 'Fewer, flatter colours'),
  pattern('Pattern', 'Stripes, dots, checks or hatching in your colour'),
  wetEdges('Watercolour edges', 'Paint thins in the middle and gathers at the edges'),
  thickPaint('Thick paint', 'Light and shadow as if the paint stood up from the paper'),
  invert('Invert', 'Turn every colour into its opposite');

  const Adjustment(this.title, this.sub);
  final String title, sub;

  /// A change to each colour on its own, which an adjustment layer can keep.
  bool get canBeLayer => switch (this) {
    hueSaturation ||
    brightnessContrast ||
    levels ||
    curves ||
    colorBalance ||
    gradientMap ||
    posterize ||
    invert => true,
    _ => false,
  };

  static Adjustment of(MPaintAdjustKind k) => switch (k) {
    MPaintAdjustKind.hueSaturation => hueSaturation,
    MPaintAdjustKind.brightnessContrast => brightnessContrast,
    MPaintAdjustKind.levels => levels,
    MPaintAdjustKind.curves => curves,
    MPaintAdjustKind.colorBalance => colorBalance,
    MPaintAdjustKind.gradientMap => gradientMap,
    MPaintAdjustKind.invert => invert,
    MPaintAdjustKind.posterize => posterize,
  };
}

/// Adjustments and filters for the current layer. Moving a slider shows
/// the result on the drawing when it is let go ([onPreview]); Apply keeps
/// it and Cancel or the back arrow takes it away.
class AdjustSheet extends StatefulWidget {
  const AdjustSheet({
    super.key,
    required this.layerName,
    required this.color,
    required this.onPreview,
    required this.onApply,
    required this.onCancel,
    this.onClose,
    this.initial,
    this.onPreviewLayer,
    this.editing,
    this.asLayer = false,
  });

  /// Start with the adjustment-layer switch on.
  final bool asLayer;

  final String layerName;

  /// Shows a colour change as an adjustment layer instead of changing the
  /// layer's paint; offered with a switch when given.
  final ValueChanged<MPaintAdjustment>? onPreviewLayer;

  /// An adjustment layer's change being edited: it opens straight away with
  /// its values, and every change goes to [onPreviewLayer].
  final MPaintAdjustment? editing;

  /// The adjustment to open straight away, if any.
  final Adjustment? initial;

  /// The colour in use, offered by the gradient map.
  final Color color;
  final ValueChanged<MPaintFilter> onPreview;
  final VoidCallback onApply, onCancel;
  final VoidCallback? onClose;

  @override
  State<AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends State<AdjustSheet> {
  Adjustment? _open;
  bool _changed = false;

  // Values for each adjustment, kept while the panel is open.
  double _hue = 0, _sat = 0, _light = 0;
  double _bright = 0, _contrast = 0;
  double _black = 0, _white = 1, _gamma = 1;
  int _tone = 1;
  final List<List<double>> _balance = [
    [0, 0, 0],
    [0, 0, 0],
    [0, 0, 0],
  ];
  bool _mapSwap = false;
  double _blur = 4;
  double _motion = 20, _angle = 0;
  double _sharpAmount = 1, _sharpRadius = 2;
  double _noise = 0.2;
  double _pixel = 12;
  double _wetWidth = 10, _wetStrength = 0.8;
  double _thick = 1.5, _lightFrom = 135;
  double _dots = 10, _dotAngle = 45;
  double _glitch = 8;
  int _glitchSeed = 3;
  double _glow = 12, _glowStrength = 1;
  double _levels = 5;
  MPaintPattern _pattern = MPaintPattern.stripes;
  double _patternSize = 24, _patternAngle = 0;
  List<Offset> _curve = const [Offset(0, 0), Offset(1, 1)];

  /// Gradient map colours from an adjustment layer being edited.
  Color? _mapFrom, _mapTo;

  /// Keep the change as an adjustment layer.
  late bool _asLayer = widget.asLayer;

  bool get _layerMode => widget.editing != null || (_asLayer && widget.onPreviewLayer != null);

  (Color, Color) get _mapColors => _mapFrom != null && _mapTo != null
      ? (_mapFrom!, _mapTo!)
      : _mapSwap
      ? (widget.color, const Color(0xFFFFFFFF))
      : (const Color(0xFF000000), widget.color);

  MPaintAdjustment? _adjustment(Adjustment a) => switch (a) {
    Adjustment.hueSaturation => MPaintAdjustment.hueSaturation(hue: _hue, saturation: _sat, lightness: _light),
    Adjustment.brightnessContrast => MPaintAdjustment.brightnessContrast(brightness: _bright, contrast: _contrast),
    Adjustment.levels => MPaintAdjustment.levels(black: _black, white: _white, gamma: _gamma),
    Adjustment.curves => MPaintAdjustment.curves(_curve),
    Adjustment.colorBalance => MPaintAdjustment.colorBalance(
      shadows: _balance[0],
      midtones: _balance[1],
      highlights: _balance[2],
    ),
    Adjustment.gradientMap => MPaintAdjustment.gradientMap(_mapColors.$1, _mapColors.$2),
    Adjustment.posterize => MPaintAdjustment.posterize(_levels),
    Adjustment.invert => MPaintAdjustment.invert(),
    _ => null,
  };

  void _load(MPaintAdjustment m) {
    final v = m.values;
    double at(int i, double d) => i < v.length ? v[i] : d;
    switch (m.kind) {
      case MPaintAdjustKind.hueSaturation:
        _hue = at(0, 0);
        _sat = at(1, 0);
        _light = at(2, 0);
      case MPaintAdjustKind.brightnessContrast:
        _bright = at(0, 0);
        _contrast = at(1, 0);
      case MPaintAdjustKind.levels:
        _black = at(0, 0);
        _white = at(1, 1);
        _gamma = at(2, 1);
      case MPaintAdjustKind.curves:
        _curve = m.points.length >= 2 ? m.points : const [Offset(0, 0), Offset(1, 1)];
      case MPaintAdjustKind.colorBalance:
        for (var t = 0; t < 3; t++) {
          for (var i = 0; i < 3; i++) {
            _balance[t][i] = at(t * 3 + i, 0);
          }
        }
      case MPaintAdjustKind.gradientMap:
        _mapFrom = Color.from(alpha: at(3, 1), red: at(0, 0), green: at(1, 0), blue: at(2, 0));
        _mapTo = Color.from(alpha: at(7, 1), red: at(4, 1), green: at(5, 1), blue: at(6, 1));
      case MPaintAdjustKind.posterize:
        _levels = at(0, 5);
      case MPaintAdjustKind.invert:
        break;
    }
  }

  MPaintFilter _filter(Adjustment a) => switch (a) {
    Adjustment.hueSaturation => MPaintFilter.hueSaturation(hue: _hue, saturation: _sat, lightness: _light),
    Adjustment.brightnessContrast => MPaintFilter.brightnessContrast(brightness: _bright, contrast: _contrast),
    Adjustment.levels => MPaintFilter.levels(black: _black, white: _white, gamma: _gamma),
    Adjustment.curves => MPaintFilter.curves(_curve),
    Adjustment.colorBalance => MPaintFilter.colorBalance(
      shadows: _balance[0],
      midtones: _balance[1],
      highlights: _balance[2],
    ),
    Adjustment.gradientMap => MPaintFilter.gradientMap(_mapColors.$1, _mapColors.$2),
    Adjustment.blur => MPaintFilter.blur(_blur),
    Adjustment.motionBlur => MPaintFilter.motionBlur(_motion, _angle * 3.141592653589793 / 180),
    Adjustment.sharpen => MPaintFilter.sharpen(amount: _sharpAmount, radius: _sharpRadius),
    Adjustment.noise => MPaintFilter.noise(_noise, seed: 7),
    Adjustment.pixelate => MPaintFilter.pixelate(_pixel),
    Adjustment.halftone => MPaintFilter.halftone(_dots, angle: _dotAngle * 3.141592653589793 / 180),
    Adjustment.glitch => MPaintFilter.glitch(_glitch, seed: _glitchSeed),
    Adjustment.bloom => MPaintFilter.bloom(_glow, strength: _glowStrength),
    Adjustment.posterize => MPaintFilter.posterize(_levels),
    Adjustment.pattern => MPaintFilter.pattern(
      _pattern,
      _patternSize,
      widget.color,
      angle: _patternAngle * 3.141592653589793 / 180,
    ),
    Adjustment.wetEdges => MPaintFilter.wetEdges(_wetWidth, _wetStrength),
    // Light angle on screen: 135° is from the top left.
    Adjustment.thickPaint => MPaintFilter.thickPaint(_thick, angle: -_lightFrom * 3.141592653589793 / 180),
    Adjustment.invert => MPaintFilter.invert,
  };

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _load(e);
      _open = Adjustment.of(e.kind);
      return;
    }
    final a = widget.initial;
    if (a != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _openAdjustment(a) : null);
  }

  void _preview() {
    final a = _open;
    if (a == null) return;
    _changed = true;
    final adj = _layerMode && a.canBeLayer ? _adjustment(a) : null;
    if (adj != null) {
      widget.onPreviewLayer!(adj);
    } else {
      widget.onPreview(_filter(a));
    }
  }

  void _openAdjustment(Adjustment a) {
    setState(() {
      _open = a;
      _changed = false;
    });
    // These show something straight away; the rest wait for a slider.
    if (a == Adjustment.gradientMap ||
        a == Adjustment.blur ||
        a == Adjustment.motionBlur ||
        a == Adjustment.sharpen ||
        a == Adjustment.noise ||
        a == Adjustment.pixelate ||
        a == Adjustment.halftone ||
        a == Adjustment.glitch ||
        a == Adjustment.bloom ||
        a == Adjustment.posterize ||
        a == Adjustment.pattern ||
        a == Adjustment.wetEdges ||
        a == Adjustment.thickPaint ||
        a == Adjustment.invert) {
      _preview();
    }
  }

  void _back() {
    if (_changed) widget.onCancel();
    if (widget.editing != null) {
      widget.onClose?.call();
      return;
    }
    setState(() {
      _open = null;
      _changed = false;
    });
  }

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> set, {
    String Function(double)? text,
  }) => LabeledSlider(
    label: label,
    value: value,
    min: min,
    max: max,
    text: text?.call(value),
    onChanged: (v) => setState(() => set(v)),
    onChangeEnd: (_) => _preview(),
  );

  String _signedPct(double v) => '${v >= 0 ? '+' : ''}${(v * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final a = _open;
    if (a == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHead(tr('Adjust'), onClose: widget.onClose),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              tr('Changes {layer}, or only what is selected.').replaceAll('{layer}', widget.layerName),
              style: TextStyle(fontSize: 13, color: c.text2),
            ),
          ),
          for (final adj in Adjustment.values)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openAdjustment(adj),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(tr(adj.title), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      Text(tr(adj.sub), style: TextStyle(fontSize: 12, color: c.text2)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    }
    final controls = <Widget>[
      ...switch (a) {
        Adjustment.hueSaturation => [
          _slider('Hue', _hue, -180, 180, (v) => _hue = v, text: (v) => '${v.round()}°'),
          _slider('Saturation', _sat, -1, 1, (v) => _sat = v, text: _signedPct),
          _slider('Lightness', _light, -1, 1, (v) => _light = v, text: _signedPct),
        ],
        Adjustment.brightnessContrast => [
          _slider('Brightness', _bright, -1, 1, (v) => _bright = v, text: _signedPct),
          _slider('Contrast', _contrast, -1, 1, (v) => _contrast = v, text: _signedPct),
        ],
        Adjustment.levels => [
          _slider('Shadows', _black, 0, 0.9, (v) => _black = v),
          _slider('Highlights', _white, 0.1, 1, (v) => _white = v),
          _slider('Midtones', _gamma, 0.2, 3, (v) => _gamma = v, text: (v) => v.toStringAsFixed(2)),
        ],
        Adjustment.curves => [
          CurveEditor(points: _curve, onChanged: (p) => setState(() => _curve = p), onChangeEnd: _preview),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              tr('Drag a point to move it, tap the line to add one, double-tap a point to take it away.'),
              style: TextStyle(fontSize: 12, color: c.text2),
            ),
          ),
        ],
        Adjustment.colorBalance => [
          Segmented<int>(
            items: const [(0, 'Shadows'), (1, 'Midtones'), (2, 'Highlights')],
            value: _tone,
            onChanged: (v) => setState(() => _tone = v),
          ),
          const SizedBox(height: 8),
          for (final (i, label) in [(0, 'Cyan to red'), (1, 'Magenta to green'), (2, 'Yellow to blue')])
            _slider(label, _balance[_tone][i], -1, 1, (v) => _balance[_tone][i] = v, text: _signedPct),
        ],
        Adjustment.gradientMap => [
          Row(
            spacing: 12,
            children: [
              _Swatch(_mapSwap ? widget.color : const Color(0xFF000000)),
              Expanded(
                child: Container(
                  height: 20,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: LinearGradient(
                      colors: _mapSwap
                          ? [widget.color, const Color(0xFFFFFFFF)]
                          : [const Color(0xFF000000), widget.color],
                    ),
                  ),
                ),
              ),
              _Swatch(_mapSwap ? const Color(0xFFFFFFFF) : widget.color),
            ],
          ),
          const SizedBox(height: 12),
          Segmented<bool>(
            items: const [(false, 'Black to your colour'), (true, 'Your colour to white')],
            value: _mapSwap,
            onChanged: (v) {
              setState(() => _mapSwap = v);
              _preview();
            },
          ),
        ],
        Adjustment.blur => [_slider('Radius', _blur, 0.5, 60, (v) => _blur = v, text: (v) => '${v.round()} px')],
        Adjustment.motionBlur => [
          _slider('Distance', _motion, 2, 200, (v) => _motion = v, text: (v) => '${v.round()} px'),
          _slider('Angle', _angle, 0, 180, (v) => _angle = v, text: (v) => '${v.round()}°'),
        ],
        Adjustment.sharpen => [
          _slider('Amount', _sharpAmount, 0.1, 3, (v) => _sharpAmount = v, text: (v) => v.toStringAsFixed(1)),
          _slider('Radius', _sharpRadius, 0.5, 10, (v) => _sharpRadius = v, text: (v) => v.toStringAsFixed(1)),
        ],
        Adjustment.noise => [_slider('Amount', _noise, 0.01, 1, (v) => _noise = v)],
        Adjustment.pixelate => [
          _slider('Square size', _pixel, 2, 128, (v) => _pixel = v, text: (v) => '${v.round()} px'),
        ],
        Adjustment.halftone => [
          _slider('Dot spacing', _dots, 3, 64, (v) => _dots = v, text: (v) => '${v.round()} px'),
          _slider('Angle', _dotAngle, 0, 90, (v) => _dotAngle = v, text: (v) => '${v.round()}°'),
        ],
        Adjustment.glitch => [
          _slider('Amount', _glitch, 1, 64, (v) => _glitch = v, text: (v) => '${v.round()} px'),
          const SizedBox(height: 4),
          StudioButton(
            'Shuffle',
            kind: StudioButtonKind.soft,
            onPressed: () {
              setState(() => _glitchSeed++);
              _preview();
            },
          ),
        ],
        Adjustment.bloom => [
          _slider('Size', _glow, 1, 80, (v) => _glow = v, text: (v) => '${v.round()} px'),
          _slider('Strength', _glowStrength, 0.1, 2, (v) => _glowStrength = v, text: (v) => v.toStringAsFixed(1)),
        ],
        Adjustment.wetEdges => [
          _slider('Edge width', _wetWidth, 2, 48, (v) => _wetWidth = v, text: (v) => '${v.round()} px'),
          _slider('Strength', _wetStrength, 0.1, 1, (v) => _wetStrength = v, text: (v) => '${(v * 100).round()}%'),
        ],
        Adjustment.thickPaint => [
          _slider('Thickness', _thick, 0.2, 4, (v) => _thick = v, text: (v) => v.toStringAsFixed(1)),
          _slider('Light from', _lightFrom, 0, 360, (v) => _lightFrom = v, text: (v) => '${v.round()}°'),
        ],
        Adjustment.posterize => [
          _slider('Steps', _levels, 2, 16, (v) => _levels = v.roundToDouble(), text: (v) => '${v.round()}'),
        ],
        Adjustment.pattern => [
          Segmented<MPaintPattern>(
            items: const [
              (MPaintPattern.stripes, 'Stripes'),
              (MPaintPattern.dots, 'Dots'),
              (MPaintPattern.checks, 'Checks'),
              (MPaintPattern.grid, 'Grid'),
              (MPaintPattern.crosshatch, 'Hatching'),
            ],
            value: _pattern,
            onChanged: (v) {
              setState(() => _pattern = v);
              _preview();
            },
          ),
          const SizedBox(height: 8),
          _slider('Size', _patternSize, 4, 256, (v) => _patternSize = v, text: (v) => '${v.round()} px'),
          _slider('Angle', _patternAngle, 0, 180, (v) => _patternAngle = v, text: (v) => '${v.round()}°'),
          Text(
            tr('Uses your current colour, inside the selection if there is one.'),
            style: TextStyle(fontSize: 13, color: c.text2),
          ),
        ],
        Adjustment.invert => [
          Text(tr('Every colour on the layer is now its opposite.'), style: TextStyle(fontSize: 14, color: c.text2)),
        ],
      },
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(tr(a.title), onBack: _back),
        if (widget.onPreviewLayer != null && widget.editing == null && a.canBeLayer)
          SwitchRow(
            label: tr('Keep as a layer you can change later'),
            value: _asLayer,
            onChanged: (v) {
              if (_changed) widget.onCancel();
              setState(() {
                _asLayer = v;
                _changed = false;
              });
              if (a == Adjustment.gradientMap || a == Adjustment.posterize || a == Adjustment.invert) _preview();
            },
          ),
        ...controls,
        const SizedBox(height: 16),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: StudioButton(
                'Cancel',
                kind: StudioButtonKind.soft,
                onPressed: () {
                  if (_changed) widget.onCancel();
                  setState(() {
                    _open = null;
                    _changed = false;
                  });
                },
              ),
            ),
            Expanded(
              child: StudioButton(
                'Apply',
                onPressed: _changed
                    ? () {
                        widget.onApply();
                        if (widget.editing != null) {
                          widget.onClose?.call();
                          return;
                        }
                        setState(() {
                          _open = null;
                          _changed = false;
                        });
                      }
                    : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: StudioColors.of(context).line),
    ),
  );
}

/// A tone curve: input across, output up, both 0 to 1. Drag a point to
/// move it, tap to add one, double-tap a point to remove it; the ends stay
/// at the left and right edges.
class CurveEditor extends StatefulWidget {
  const CurveEditor({super.key, required this.points, required this.onChanged, this.onChangeEnd});
  final List<Offset> points;
  final ValueChanged<List<Offset>> onChanged;
  final VoidCallback? onChangeEnd;

  @override
  State<CurveEditor> createState() => _CurveEditorState();
}

class _CurveEditorState extends State<CurveEditor> {
  int? _drag;

  /// The points as dragged, ahead of the next rebuild.
  List<Offset>? _live;

  static List<Offset> _sorted(List<Offset> p) => [...p]..sort((a, b) => a.dx.compareTo(b.dx));

  Offset _toUnit(Offset local, Size size) =>
      Offset((local.dx / size.width).clamp(0.0, 1.0), (1 - local.dy / size.height).clamp(0.0, 1.0));

  int? _near(Offset local, Size size) {
    for (final (i, p) in widget.points.indexed) {
      final at = Offset(p.dx * size.width, (1 - p.dy) * size.height);
      if ((at - local).distance < 22) return i;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxWidth.clamp(120.0, 260.0));
        return Semantics(
          label: tr('Tone curve'),
          child: Listener(
            key: const Key('curve editor'),
            onPointerDown: (e) {
              _drag = _near(e.localPosition, size);
              _live = [...widget.points];
            },
            onPointerMove: (e) {
              final i = _drag, live = _live;
              if (i == null || live == null || i >= live.length) return;
              final pts = [...live];
              var u = _toUnit(e.localPosition, size);
              // The first and last points stay at the edges.
              if (i == 0) u = Offset(0, u.dy);
              if (i == pts.length - 1) u = Offset(1, u.dy);
              pts[i] = u;
              _live = pts;
              widget.onChanged(pts);
            },
            onPointerUp: (_) {
              final live = _live;
              if (_drag != null && live != null) {
                widget.onChanged(_sorted(live));
                widget.onChangeEnd?.call();
              }
              _drag = null;
              _live = null;
            },
            onPointerCancel: (_) => _drag = null,
            // Drags here bend the curve; they don't scroll the panel.
            child: GestureDetector(
              onVerticalDragStart: (_) {},
              onVerticalDragUpdate: (_) {},
              onHorizontalDragStart: (_) {},
              onHorizontalDragUpdate: (_) {},
              onTapUp: (d) {
                if (_near(d.localPosition, size) != null || widget.points.length >= 16) return;
                widget.onChanged(_sorted([...widget.points, _toUnit(d.localPosition, size)]));
                widget.onChangeEnd?.call();
              },
              onDoubleTapDown: (d) {
                final i = _near(d.localPosition, size);
                if (i == null || i == 0 || i == widget.points.length - 1) return;
                widget.onChanged([...widget.points]..removeAt(i));
                widget.onChangeEnd?.call();
              },
              child: CustomPaint(size: size, painter: _CurvePainter(_sorted(widget.points), c.text, c.line, c.accent)),
            ),
          ),
        );
      },
    );
  }
}

class _CurvePainter extends CustomPainter {
  _CurvePainter(this.points, this.ink, this.grid, this.accent);
  final List<Offset> points;
  final Color ink, grid, accent;

  @override
  void paint(Canvas canvas, Size size) {
    final g = Paint()
      ..color = grid
      ..style = PaintingStyle.stroke;
    canvas.drawRect(Offset.zero & size, g);
    for (var i = 1; i < 4; i++) {
      canvas.drawLine(Offset(size.width * i / 4, 0), Offset(size.width * i / 4, size.height), g);
      canvas.drawLine(Offset(0, size.height * i / 4), Offset(size.width, size.height * i / 4), g);
    }
    canvas.drawLine(Offset(0, size.height), Offset(size.width, 0), g..color = grid.withValues(alpha: 0.6));
    Offset at(Offset p) => Offset(p.dx * size.width, (1 - p.dy) * size.height);
    final path = Path();
    // A smooth line through the points, as the engine draws its curve.
    for (var s = 0; s <= 64; s++) {
      final x = s / 64;
      final y = _value(x).clamp(0.0, 1.0);
      final o = at(Offset(x, y));
      if (s == 0) {
        path.moveTo(o.dx, o.dy);
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (final p in points) {
      canvas.drawCircle(at(p), 7, Paint()..color = accent);
      canvas.drawCircle(at(p), 3, Paint()..color = const Color(0xFFFFFFFF));
    }
  }

  // Monotone cubic through the points, like a curves dialog.
  double _value(double x) {
    final p = points;
    if (p.length < 2) return x;
    if (x <= p.first.dx) return p.first.dy;
    if (x >= p.last.dx) return p.last.dy;
    var i = 0;
    while (i < p.length - 2 && x > p[i + 1].dx) {
      i++;
    }
    final a = p[i], b = p[i + 1];
    final h = (b.dx - a.dx).abs() < 1e-6 ? 1e-6 : b.dx - a.dx;
    double slope(int k) {
      if (k <= 0) return (p[1].dy - p[0].dy) / ((p[1].dx - p[0].dx).abs() < 1e-6 ? 1e-6 : p[1].dx - p[0].dx);
      if (k >= p.length - 1) {
        final n = p.length - 1;
        return (p[n].dy - p[n - 1].dy) / ((p[n].dx - p[n - 1].dx).abs() < 1e-6 ? 1e-6 : p[n].dx - p[n - 1].dx);
      }
      return (p[k + 1].dy - p[k - 1].dy) /
          ((p[k + 1].dx - p[k - 1].dx).abs() < 1e-6 ? 1e-6 : p[k + 1].dx - p[k - 1].dx);
    }

    final t = (x - a.dx) / h;
    final m0 = slope(i) * h, m1 = slope(i + 1) * h;
    final t2 = t * t, t3 = t2 * t;
    return (2 * t3 - 3 * t2 + 1) * a.dy + (t3 - 2 * t2 + t) * m0 + (-2 * t3 + 3 * t2) * b.dy + (t3 - t2) * m1;
  }

  @override
  bool shouldRepaint(_CurvePainter old) => old.points != points || old.ink != ink;
}
