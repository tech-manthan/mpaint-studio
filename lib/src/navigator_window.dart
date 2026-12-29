import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// A small picture of the whole drawing with a box around the part in view.
/// Tapping or dragging in it moves the view there; the lock stops fingers
/// and the mouse from moving the view.
class NavigatorWindow extends StatefulWidget {
  const NavigatorWindow({
    super.key,
    required this.image,
    required this.canvasSize,
    required this.view,
    required this.viewport,
    required this.area,
    required this.locked,
    required this.onMoveTo,
    required this.onLock,
    required this.onFit,
    required this.onClose,
  });

  final ui.Image? image;

  /// The drawing's size in pixels.
  final Size canvasSize;

  /// Canvas to screen, in logical pixels.
  final ViewTransform view;

  /// The size of the drawing area on screen, in logical pixels.
  final Size viewport;

  /// Where the window may go.
  final Rect area;
  final bool locked;

  /// Asks for the point of the drawing (in canvas pixels) to be centred.
  final ValueChanged<Offset> onMoveTo;
  final ValueChanged<bool> onLock;
  final VoidCallback onFit, onClose;

  @override
  State<NavigatorWindow> createState() => _NavigatorWindowState();
}

class _NavigatorWindowState extends State<NavigatorWindow> {
  Offset? _at;
  static const _head = 40.0, _width = 220.0;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final area = widget.area;
    final cs = widget.canvasSize;
    final aspect = cs.height <= 0 ? 1.0 : cs.width / cs.height;
    final width = _width.clamp(140.0, area.width - 16);
    final height = (width / aspect).clamp(60.0, area.height * 0.5);
    final at = _at ?? Offset(area.left + 16, area.bottom - height - _head - 16);
    final left = at.dx.clamp(area.left, area.right - width);
    final top = at.dy.clamp(area.top, area.bottom - height - _head);
    void moveTo(Offset local) {
      final k = cs.width / width;
      widget.onMoveTo(Offset(local.dx * k, local.dy * (cs.height / height)));
    }

    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height + _head,
      child: Semantics(
        container: true,
        label: tr('Navigator'),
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
                            tr('Navigator'),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                        ToolButton(
                          icon: widget.locked ? 'lock' : 'unlock',
                          label: tr(widget.locked ? 'Unlock the view' : 'Lock the view'),
                          size: 36,
                          iconSize: 18,
                          selected: widget.locked,
                          onPressed: () => widget.onLock(!widget.locked),
                        ),
                        ToolButton(
                          icon: 'search',
                          label: tr('Fit to screen'),
                          size: 36,
                          iconSize: 18,
                          onPressed: widget.onFit,
                        ),
                        ToolButton(
                          icon: 'close',
                          label: tr('Close the navigator'),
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
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) => moveTo(d.localPosition),
                    onPanUpdate: (d) => moveTo(d.localPosition),
                    child: CustomPaint(
                      foregroundPainter: _ViewBoxPainter(
                        view: widget.view,
                        viewport: widget.viewport,
                        scale: width / cs.width,
                        color: c.accent,
                      ),
                      child: ColoredBox(
                        color: c.raise,
                        child: widget.image == null
                            ? const SizedBox.expand()
                            : RawImage(image: widget.image, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
                      ),
                    ),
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

/// The outline of what is on screen, drawn over the small picture.
class _ViewBoxPainter extends CustomPainter {
  _ViewBoxPainter({required this.view, required this.viewport, required this.scale, required this.color});
  final ViewTransform view;
  final Size viewport;
  final double scale;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final inv = view.inverse();
    if (inv == null) return;
    final corners = [
      Offset.zero,
      Offset(viewport.width, 0),
      Offset(viewport.width, viewport.height),
      Offset(0, viewport.height),
    ].map((p) => inv.apply(p) * scale).toList();
    final path = Path()..addPolygon(corners, true);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.12));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ViewBoxPainter old) =>
      old.view != view || old.viewport != viewport || old.scale != scale || old.color != color;
}
