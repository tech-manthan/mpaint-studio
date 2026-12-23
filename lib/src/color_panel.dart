import 'package:material_ui/material_ui.dart';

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
  });

  final Color color;
  final List<Color> recent, palette;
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
        if (recent.isNotEmpty) ...[const SectionLabel('Recent'), swatches(recent)],
        const SectionLabel('Palette'),
        swatches(palette),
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
