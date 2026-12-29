import 'package:material_ui/material_ui.dart';

import 'color_models.dart';
import 'theme.dart';
import 'ui.dart';
import 'l10n.dart';

/// The colour panel: a saturation and brightness square, a hue strip, the
/// hex code, recent colours, the palette and an eyedropper.
class ColorSheet extends StatelessWidget {
  const ColorSheet({
    super.key,
    required this.color,
    required this.recent,
    required this.palette,
    required this.onChanged,
    required this.onEyedropper,
    this.onClose,
    this.picking = false,
    this.myPalette = const [],
    this.myPaletteName = '',
    this.onImportPalette,
    this.onExportPalette,
    this.onPaletteFromDrawing,
    this.advanced = false,
  });

  final Color color;
  final List<Color> recent, palette;

  /// A palette the person imported or made, shown above the built-in one.
  final List<Color> myPalette;
  final String myPaletteName;
  final VoidCallback? onImportPalette, onExportPalette;

  /// Makes My palette from the main colours of the drawing.
  final VoidCallback? onPaletteFromDrawing;

  /// Open the sliders and harmonies straight away.
  final bool advanced;
  final ValueChanged<Color> onChanged;

  /// Starts or stops picking a colour from the canvas.
  final VoidCallback onEyedropper;
  final VoidCallback? onClose;
  final bool picking;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final hsv = HSVColor.fromColor(color);
    Widget swatches(List<Color> list) => Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final s in list)
          Semantics(
            button: true,
            selected: s == color,
            label: hex(s),
            child: GestureDetector(
              onTap: () => onChanged(s),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: s,
                  shape: BoxShape.circle,
                  boxShadow: [
                    if (s == color) ...[
                      BoxShadow(color: c.sheet, spreadRadius: 2),
                      BoxShadow(color: c.accent, spreadRadius: 4),
                    ] else
                      BoxShadow(color: c.line, spreadRadius: 1),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(
          tr('Colour'),
          onClose: onClose,
          trailing: [
            ToolButton(
              icon: 'dropper',
              label: tr('Pick a colour from the drawing'),
              size: 40,
              selected: picking,
              onPressed: onEyedropper,
            ),
          ],
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 168,
            child: _SvSquare(hsv: hsv, onChanged: (v) => onChanged(v.toColor())),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 24,
          child: _HueStrip(hsv: hsv, onChanged: (v) => onChanged(v.toColor())),
        ),
        const SizedBox(height: 14),
        Row(
          spacing: 10,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.line),
              ),
            ),
            Expanded(
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: c.raise, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  spacing: 8,
                  children: [
                    Text(tr('Hex'), style: TextStyle(fontSize: 13, color: c.text2)),
                    Expanded(
                      child: _HexField(color: color, onChanged: onChanged),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        _ColorExtras(color: color, onChanged: onChanged, advanced: advanced),
        if (recent.isNotEmpty) ...[const SectionLabel('Recent'), swatches(recent)],
        if (myPalette.isNotEmpty) ...[
          SectionLabel(myPaletteName.isEmpty ? tr('My palette') : myPaletteName),
          swatches(myPalette),
        ],
        Row(
          children: [
            const Expanded(child: SectionLabel('Palette')),
            if (onImportPalette != null)
              TextButton(
                onPressed: onImportPalette,
                child: Text(
                  tr('Import'),
                  style: TextStyle(color: c.text, fontWeight: FontWeight.w600),
                ),
              ),
            if (onExportPalette != null)
              TextButton(
                onPressed: onExportPalette,
                child: Text(
                  tr('Export'),
                  style: TextStyle(color: c.text, fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
        swatches(palette),
        if (onPaletteFromDrawing != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onPaletteFromDrawing,
              child: Text(
                tr('Make a palette from this drawing'),
                style: TextStyle(color: c.text, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text(
            tr('Tip: touch and hold the drawing to pick a colour from it.'),
            style: TextStyle(fontSize: 12, color: c.text2),
          ),
        ),
      ],
    );
  }

  /// `#RRGGBB` for an opaque colour.
  static String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

/// Shows the colour as hex and takes a typed one.
class _HexField extends StatefulWidget {
  const _HexField({required this.color, required this.onChanged});
  final Color color;
  final ValueChanged<Color> onChanged;

  @override
  State<_HexField> createState() => _HexFieldState();
}

class _HexFieldState extends State<_HexField> {
  late final TextEditingController _text = TextEditingController(text: ColorSheet.hex(widget.color));
  final _focus = FocusNode();

  @override
  void didUpdateWidget(_HexField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && old.color != widget.color) _text.text = ColorSheet.hex(widget.color);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit(String s) {
    final v = int.tryParse(s.replaceAll('#', '').trim(), radix: 16);
    if (v != null && s.replaceAll('#', '').trim().length == 6) widget.onChanged(Color(0xFF000000 | v));
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    focusNode: _focus,
    onSubmitted: _submit,
    decoration: InputDecoration(border: InputBorder.none, isDense: true, hintText: tr('#RRGGBB')),
    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]),
  );
}

class _SvSquare extends StatelessWidget {
  const _SvSquare({required this.hsv, required this.onChanged});
  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  void _at(Offset p, Size size) {
    final s = (p.dx / size.width).clamp(0.0, 1.0);
    final v = 1 - (p.dy / size.height).clamp(0.0, 1.0);
    onChanged(hsv.withSaturation(s).withValue(v).withAlpha(1));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      return GestureDetector(
        onPanDown: (d) => _at(d.localPosition, size),
        onPanUpdate: (d) => _at(d.localPosition, size),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CustomPaint(size: size, painter: _SvPainter(hsv)),
        ),
      );
    },
  );
}

class _SvPainter extends CustomPainter {
  _SvPainter(this.hsv);
  final HSVColor hsv;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final hue = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
    canvas.drawRect(rect, Paint()..shader = LinearGradient(colors: [Colors.white, hue]).createShader(rect));
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black],
        ).createShader(rect),
    );
    final at = Offset(hsv.saturation * size.width, (1 - hsv.value) * size.height);
    canvas.drawCircle(
      at,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = hsv.value > 0.5 ? Colors.black : Colors.white,
    );
  }

  @override
  bool shouldRepaint(_SvPainter old) => old.hsv != hsv;
}

class _HueStrip extends StatelessWidget {
  const _HueStrip({required this.hsv, required this.onChanged});
  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  void _at(Offset p, double width) {
    final hue = (p.dx / width).clamp(0.0, 1.0) * 360;
    // A grey has no hue to change, so give it some colour to show the pick.
    final base = hsv.saturation < 0.05 ? hsv.withSaturation(1).withValue(hsv.value.clamp(0.5, 1)) : hsv;
    onChanged(base.withHue(hue.clamp(0, 359.9)).withAlpha(1));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth;
      return GestureDetector(
        onPanDown: (d) => _at(d.localPosition, w),
        onPanUpdate: (d) => _at(d.localPosition, w),
        child: CustomPaint(size: Size(w, box.maxHeight), painter: _HuePainter(hsv.hue)),
      );
    },
  );
}

class _HuePainter extends CustomPainter {
  _HuePainter(this.hue);
  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final colors = [
      for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h % 360 == 0 && h > 0 ? 0 : h.toDouble(), 1, 1).toColor(),
    ];
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      Paint()..shader = LinearGradient(colors: colors).createShader(rect),
    );
    final x = hue / 360 * size.width;
    canvas.drawRect(
      Rect.fromLTWH(x - 2, 0, 4, size.height),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_HuePainter old) => old.hue != hue;
}

/// The colour's name and lightness, and, under More, sliders for RGB, HSB,
/// Lab and CMYK and colour harmonies.
class _ColorExtras extends StatefulWidget {
  const _ColorExtras({required this.color, required this.onChanged, required this.advanced});
  final Color color;
  final ValueChanged<Color> onChanged;
  final bool advanced;

  @override
  State<_ColorExtras> createState() => _ColorExtrasState();
}

enum _Model { rgb, hsb, lab, cmyk }

class _ColorExtrasState extends State<_ColorExtras> {
  late bool _more = widget.advanced;
  var _tab = 0;
  var _model = _Model.hsb;
  var _harmony = Harmony.complementary;

  List<Widget> _sliders(Color col) {
    Widget s(
      String label,
      double v,
      double min,
      double max,
      Color Function(double) make, {
      String Function(double)? text,
    }) => LabeledSlider(
      label: label,
      value: v.clamp(min, max),
      min: min,
      max: max,
      text: (text ?? (x) => x.round().toString())(v),
      onChanged: (x) => widget.onChanged(make(x)),
    );
    switch (_model) {
      case _Model.rgb:
        int b(double v) => (v * 255).round();
        return [
          s('Red', col.r * 255, 0, 255, (x) => col.withValues(red: x / 255)),
          s('Green', col.g * 255, 0, 255, (x) => col.withValues(green: x / 255)),
          s('Blue', col.b * 255, 0, 255, (x) => col.withValues(blue: x / 255)),
          Text('${b(col.r)}, ${b(col.g)}, ${b(col.b)}', textAlign: TextAlign.end),
        ];
      case _Model.hsb:
        final h = HSVColor.fromColor(col);
        return [
          s('Hue', h.hue, 0, 360, (x) => h.withHue(x).toColor(), text: (x) => '${x.round()}°'),
          s(
            'Saturation',
            h.saturation * 100,
            0,
            100,
            (x) => h.withSaturation(x / 100).toColor(),
            text: (x) => '${x.round()}%',
          ),
          s('Brightness', h.value * 100, 0, 100, (x) => h.withValue(x / 100).toColor(), text: (x) => '${x.round()}%'),
        ];
      case _Model.lab:
        final l = toLab(col);
        return [
          s('Lightness', l.l, 0, 100, (x) => fromLab((l: x, a: l.a, b: l.b))),
          s('Green to red', l.a, -128, 127, (x) => fromLab((l: l.l, a: x, b: l.b))),
          s('Blue to yellow', l.b, -128, 127, (x) => fromLab((l: l.l, a: l.a, b: x))),
        ];
      case _Model.cmyk:
        final k = toCmyk(col);
        String pc(double x) => '${x.round()}%';
        return [
          s('Cyan', k.c * 100, 0, 100, (x) => fromCmyk((c: x / 100, m: k.m, y: k.y, k: k.k)), text: pc),
          s('Magenta', k.m * 100, 0, 100, (x) => fromCmyk((c: k.c, m: x / 100, y: k.y, k: k.k)), text: pc),
          s('Yellow', k.y * 100, 0, 100, (x) => fromCmyk((c: k.c, m: k.m, y: x / 100, k: k.k)), text: pc),
          s('Black', k.k * 100, 0, 100, (x) => fromCmyk((c: k.c, m: k.m, y: k.y, k: x / 100)), text: pc),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final col = widget.color;
    final name = colorName(col);
    final value = valueOf(col);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          label: '${tr('Colour')}: $name',
          excludeSemantics: true,
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                child: Text(
                  name[0].toUpperCase() + name.substring(1),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              Text('${tr('Value')} ${(value * 100).round()}%', style: TextStyle(fontSize: 13, color: c.text2)),
              Container(
                width: 46,
                height: 14,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: c.line),
                  color: Color.from(alpha: 1, red: value, green: value, blue: value),
                ),
              ),
            ],
          ),
        ),
        if (!_more)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: StudioButton(
              'Sliders and harmonies',
              kind: StudioButtonKind.soft,
              onPressed: () => setState(() => _more = true),
            ),
          )
        else ...[
          const SizedBox(height: 8),
          Segmented<int>(
            items: const [(0, 'Sliders'), (1, 'Harmony')],
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          const SizedBox(height: 8),
          if (_tab == 0) ...[
            Segmented<_Model>(
              items: const [(_Model.rgb, 'RGB'), (_Model.hsb, 'HSB'), (_Model.lab, 'Lab'), (_Model.cmyk, 'CMYK')],
              value: _model,
              onChanged: (v) => setState(() => _model = v),
            ),
            ..._sliders(col),
          ] else ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final h in Harmony.values)
                  ChoiceChip(
                    label: Text(tr(h.label)),
                    selected: h == _harmony,
                    onSelected: (_) => setState(() => _harmony = h),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              spacing: 8,
              children: [
                for (final h in _harmony.of(col))
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: colorName(h),
                      child: GestureDetector(
                        onTap: () => widget.onChanged(h),
                        child: Container(
                          height: 40,
                          decoration: BoxDecoration(
                            color: h,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.line),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}
