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
  });

  final String layerName;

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

  MPaintFilter _filter(Adjustment a) => switch (a) {
    Adjustment.hueSaturation => MPaintFilter.hueSaturation(hue: _hue, saturation: _sat, lightness: _light),
    Adjustment.brightnessContrast => MPaintFilter.brightnessContrast(brightness: _bright, contrast: _contrast),
    Adjustment.levels => MPaintFilter.levels(black: _black, white: _white, gamma: _gamma),
    Adjustment.colorBalance => MPaintFilter.colorBalance(
      shadows: _balance[0],
      midtones: _balance[1],
      highlights: _balance[2],
    ),
    Adjustment.gradientMap =>
      _mapSwap
          ? MPaintFilter.gradientMap(widget.color, const Color(0xFFFFFFFF))
          : MPaintFilter.gradientMap(const Color(0xFF000000), widget.color),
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
    final a = widget.initial;
    if (a != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _openAdjustment(a) : null);
  }

  void _preview() {
    final a = _open;
    if (a == null) return;
    _changed = true;
    widget.onPreview(_filter(a));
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
