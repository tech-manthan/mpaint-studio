import 'package:material_ui/material_ui.dart';

/// A colour picker: a saturation and brightness square, a hue strip, the
/// colour's hex code, recent colours and an eyedropper button.
class ColorPanel extends StatelessWidget {
  const ColorPanel({
    super.key,
    required this.color,
    required this.recent,
    required this.onChanged,
    required this.onEyedropper,
    this.picking = false,
  });

  final Color color;
  final List<Color> recent;
  final ValueChanged<Color> onChanged;

  /// Starts or stops picking a colour from the canvas.
  final VoidCallback onEyedropper;
  final bool picking;

  @override
  Widget build(BuildContext context) {
    final hsv = HSVColor.fromColor(color);
    return Material(
      color: Colors.black.withValues(alpha: 0.8),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: SizedBox(
          width: 260,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 180,
                child: _SvSquare(hsv: hsv, onChanged: (v) => onChanged(v.toColor())),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 28,
                child: _HueStrip(hsv: hsv, onChanged: (v) => onChanged(v.toColor())),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white54),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(hex(color), style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Pick a colour from the drawing',
                    isSelected: picking,
                    onPressed: onEyedropper,
                    icon: const Icon(Icons.colorize),
                  ),
                ],
              ),
              if (recent.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in recent)
                      GestureDetector(
                        onTap: () => onChanged(c),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: c,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.white24),
                          ),
                        ),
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

  /// `#RRGGBB` for an opaque colour.
  static String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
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
