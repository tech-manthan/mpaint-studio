import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// Turns RGBA8 pixels into an image no wider or taller than [maxSide].
Future<ui.Image> imageFromRgba(Uint8List rgba, int width, int height, {int maxSide = 640}) {
  final scale = [1.0, maxSide / width, maxSide / height].reduce((a, b) => a < b ? a : b);
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    rgba,
    width,
    height,
    ui.PixelFormat.rgba8888,
    done.complete,
    targetWidth: (width * scale).round().clamp(1, maxSide),
    targetHeight: (height * scale).round().clamp(1, maxSide),
  );
  return done.future;
}

/// A small window over the drawing that shows a reference: a picture the
/// person picked, or the whole drawing while they work zoomed in. It can be
/// moved by its top bar and resized from its corner.
class ReferenceWindow extends StatefulWidget {
  const ReferenceWindow({
    super.key,
    required this.image,
    required this.showingDrawing,
    required this.area,
    required this.onPicture,
    required this.onDrawing,
    required this.onClose,
  });

  final ui.Image? image;

  /// Whether it shows the drawing rather than a picture.
  final bool showingDrawing;

  /// Where the window may go.
  final Rect area;
  final VoidCallback onPicture, onDrawing, onClose;

  @override
  State<ReferenceWindow> createState() => _ReferenceWindowState();
}

class _ReferenceWindowState extends State<ReferenceWindow> {
  Offset? _at;
  double? _width;

  static const _head = 40.0;

  double get _defaultWidth => (widget.area.width * 0.32).clamp(160.0, 340.0);

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final area = widget.area;
    final img = widget.image;
    final aspect = img == null ? 1.0 : img.width / img.height;
    final width = (_width ?? _defaultWidth).clamp(140.0, area.width - 16);
    final height = (width / aspect).clamp(80.0, area.height * 0.7);
    final at = _at ?? Offset(area.right - width - 16, area.top + 16);
    final left = at.dx.clamp(area.left, area.right - width);
    final top = at.dy.clamp(area.top, area.bottom - height - _head);
    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height + _head,
      child: Semantics(
        container: true,
        label: tr('Reference'),
        child: DecoratedBox(
          decoration: BoxDecoration(color: c.bar, borderRadius: BorderRadius.circular(14), boxShadow: c.shadows),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) => setState(() => _at = Offset(left, top) + d.delta),
                  child: SizedBox(
                    height: _head,
                    child: Row(
                      children: [
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr(widget.showingDrawing ? 'This drawing' : 'Reference'),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                        ToolButton(
                          icon: 'image',
                          label: tr('Show a picture'),
                          size: 36,
                          iconSize: 18,
                          selected: !widget.showingDrawing && img != null,
                          onPressed: widget.onPicture,
                        ),
                        ToolButton(
                          icon: 'reference',
                          label: tr('Show the whole drawing'),
                          size: 36,
                          iconSize: 18,
                          selected: widget.showingDrawing,
                          onPressed: widget.onDrawing,
                        ),
                        ToolButton(
                          icon: 'close',
                          label: tr('Close the reference'),
                          size: 36,
                          iconSize: 18,
                          onPressed: widget.onClose,
                        ),
                        const SizedBox(width: 2),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: c.raise,
                        child: img == null
                            ? Center(
                                child: Text(tr('Nothing to show yet'), style: TextStyle(color: c.text2)),
                              )
                            : RawImage(image: img, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        width: 32,
                        height: 32,
                        child: Semantics(
                          label: tr('Resize the reference'),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanUpdate: (d) => setState(() => _width = width + d.delta.dx),
                            child: Align(
                              alignment: Alignment.bottomRight,
                              child: Padding(
                                padding: const EdgeInsets.all(5),
                                child: CustomPaint(size: const Size(12, 12), painter: _CornerPainter(c.text2)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  _CornerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (final k in [0.0, 0.45]) {
      canvas.drawLine(Offset(size.width * k, size.height), Offset(size.width, size.height * k), p);
    }
  }

  @override
  bool shouldRepaint(_CornerPainter old) => old.color != color;
}
