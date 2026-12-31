import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'theme.dart';
import 'ui.dart';
import 'l10n.dart';

/// What the pen or finger does on the canvas.
enum Tool { brush, smudge, eraser, fill, select, move, clone, lines }

String presetIcon(BrushPreset p) => switch (p) {
  BrushPreset.ink || BrushPreset.technicalPen || BrushPreset.fineliner || BrushPreset.calligraphy => 'ink',
  BrushPreset.brushPen || BrushPreset.marker => 'pen',
  BrushPreset.charcoal || BrushPreset.chalk || BrushPreset.pastel || BrushPreset.crayon => 'charcoal',
  _ => switch (p.category) {
    BrushCategory.sketching => 'pencil',
    BrushCategory.inking => 'ink',
    BrushCategory.painting => 'smudge',
    BrushCategory.airbrush => 'airbrush',
    BrushCategory.texture => 'airbrush',
  },
};

String presetName(BrushPreset p) => p.label;

/// A see-through stroke of the brush, made by the engine's renderer.
String presetPreview(BrushPreset p) => 'assets/brushes/${p.name.toLowerCase()}.png';

/// The six tools. Tapping the brush while it is in use opens the brushes.
class ToolDock extends StatelessWidget {
  const ToolDock({
    super.key,
    required this.tool,
    required this.preset,
    required this.onTool,
    this.vertical = false,
    this.size = 48,
    this.leading = const [],
    this.shortcuts = false,
  });
  final Tool tool;
  final BrushPreset preset;
  final ValueChanged<Tool> onTool;
  final bool vertical;
  final double size;

  /// Adds each tool's key to its name, for computers.
  final bool shortcuts;

  /// The key that picks each tool on a keyboard.
  static const keys = {
    Tool.brush: 'B',
    Tool.smudge: 'S',
    Tool.eraser: 'E',
    Tool.fill: 'G',
    Tool.select: 'L',
    Tool.move: 'V',
    Tool.clone: 'C',
    Tool.lines: 'A',
  };

  String _label(Tool t, String name) => shortcuts ? '$name (${keys[t]})' : name;

  /// Shown before the tools, as the back button on the landscape rail.
  final List<Widget> leading;

  static const _tools = [
    (Tool.smudge, 'smudge', 'Smudge'),
    (Tool.eraser, 'eraser', 'Eraser'),
    (Tool.fill, 'fill', 'Fill'),
    (Tool.select, 'lasso', 'Select with a lasso'),
    (Tool.move, 'move', 'Move, turn or resize'),
  ];

  @override
  Widget build(BuildContext context) => Pill(
    vertical: vertical,
    padding: EdgeInsets.all(vertical ? 4 : 6),
    radius: 22,
    gap: vertical ? 2 : 4,
    children: [
      ...leading,
      ToolButton(
        icon: presetIcon(preset),
        label: shortcuts
            ? _label(Tool.brush, presetName(preset))
            : tool == Tool.brush
            ? '${presetName(preset)}. Tap again for brushes'
            : presetName(preset),
        selected: tool == Tool.brush,
        dot: true,
        size: size,
        radius: 16,
        onPressed: () => onTool(Tool.brush),
      ),
      for (final (t, icon, label) in _tools)
        ToolButton(
          icon: icon,
          label: _label(t, label),
          selected: tool == t,
          size: size,
          radius: 16,
          onPressed: () => onTool(t),
        ),
    ],
  );
}

/// Layers, the current colour and the menu.
class TopRightPill extends StatelessWidget {
  const TopRightPill({
    super.key,
    required this.color,
    required this.onLayers,
    required this.onColor,
    required this.onMore,
    this.layersOpen = false,
    this.colorOpen = false,
    this.leading = const [],
  });
  final Color color;
  final VoidCallback onLayers, onColor, onMore;
  final bool layersOpen, colorOpen;
  final List<Widget> leading;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Pill(
      children: [
        ...leading,
        ToolButton(icon: 'layers', label: tr('Layers'), selected: layersOpen, onPressed: onLayers),
        ToolButton(
          icon: 'plus',
          label: tr('Colour'),
          selected: colorOpen,
          onPressed: onColor,
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: c.sheet, spreadRadius: 2),
                BoxShadow(color: c.line, spreadRadius: 3),
              ],
            ),
          ),
        ),
        ToolButton(icon: 'more', label: tr('More'), onPressed: onMore),
      ],
    );
  }
}

/// Back to My drawings, the drawing's name and whether it is saved.
class TitlePill extends StatelessWidget {
  const TitlePill({super.key, required this.title, required this.saved, required this.onBack, this.sub});
  final String title;
  final bool saved;
  final VoidCallback onBack;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Pill(
      children: [
        ToolButton(icon: 'back', label: tr('My drawings'), onPressed: onBack),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 140),
          child: Padding(
            padding: const EdgeInsets.only(left: 2, right: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr(title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: saved ? const Color(0xFF2A9D5C) : c.text2,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        tr(sub ?? (saved ? 'Saved' : 'Saving…')),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: c.text2),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A slider standing up, with its name above.
class UpSlider extends StatelessWidget {
  const UpSlider({
    super.key,
    required this.label,
    required this.semantic,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.length = 130,
  });
  final String label, semantic;
  final double value, min, max, length;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 4,
    children: [
      Text(
        tr(label),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: StudioColors.of(context).text2),
      ),
      SizedBox(
        width: 36,
        height: length,
        child: RotatedBox(
          quarterTurns: 3,
          child: Semantics(
            label: tr(semantic),
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 6,
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: Slider(value: value.clamp(min, max), min: min, max: max, onChanged: onChanged),
            ),
          ),
        ),
      ),
    ],
  );
}

/// Brush size and opacity, then undo and redo, for the thumb.
class ThumbRail extends StatelessWidget {
  const ThumbRail({
    super.key,
    required this.size,
    required this.maxSize,
    required this.opacity,
    required this.onSize,
    required this.onOpacity,
    this.onUndo,
    this.onRedo,
    this.showUndo = true,
    this.lengths = (130, 96),
    this.row = false,
    this.minSize = 1,
  });
  final double size, maxSize, opacity, minSize;
  final ValueChanged<double> onSize, onOpacity;
  final VoidCallback? onUndo, onRedo;
  final bool showUndo;
  final (double, double) lengths;

  /// The two sliders side by side (phone landscape).
  final bool row;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final sliders = [
      UpSlider(
        label: tr('Size'),
        semantic: 'Brush size',
        value: size,
        min: minSize,
        max: maxSize,
        onChanged: onSize,
        length: lengths.$1,
      ),
      UpSlider(
        label: tr('Opacity'),
        semantic: 'Brush opacity',
        value: opacity,
        min: 0.05,
        max: 1,
        onChanged: onOpacity,
        length: lengths.$2,
      ),
    ];
    return Pill(
      vertical: !row,
      radius: 26,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      gap: row ? 2 : 14,
      children: [
        ...sliders,
        if (showUndo) ...[
          Container(width: 28, height: 1, color: c.line),
          ToolButton(icon: 'undo', label: tr('Undo'), onPressed: onUndo),
          ToolButton(icon: 'redo', label: tr('Redo'), onPressed: onRedo),
        ],
      ],
    );
  }
}

/// A small label in a pill: the brush and its size, or a hint.
class HintChip extends StatelessWidget {
  const HintChip(this.text, {super.key, this.onTap});
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final chip = Material(
      color: c.bar,
      borderRadius: BorderRadius.circular(16),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: c.shadows),
          child: Text(tr(text), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      ),
    );
    final tap = onTap;
    if (tap == null) return chip;
    // A tappable chip answers touches a little around it, to 48 px tall.
    return Semantics(
      container: true,
      button: true,
      label: tr(text),
      onTap: tap,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: chip),
        ),
      ),
    );
  }
}

/// What can be done with a selection, and how a new lasso combines.
class SelectionBar extends StatelessWidget {
  const SelectionBar({
    super.key,
    required this.mode,
    required this.hasSelection,
    required this.onMode,
    required this.onInvert,
    required this.onClear,
    required this.onDeselect,
    required this.onDone,
    this.compact = false,
    this.wand = false,
    this.onWand,
    this.everywhere = false,
    this.onEverywhere,
    this.onFeather,
  });

  /// The wand picks the colour everywhere, not just the joined area.
  final bool everywhere;
  final VoidCallback? onEverywhere;
  final SelectMode mode;
  final bool hasSelection, compact;

  /// Whether a tap picks an area by colour instead of drawing a lasso.
  final bool wand;
  final ValueChanged<bool>? onWand;
  final ValueChanged<SelectMode> onMode;
  final VoidCallback onInvert, onClear, onDeselect, onDone;
  final VoidCallback? onFeather;

  @override
  Widget build(BuildContext context) {
    // On narrow screens the bar splits into two rows rather than shrink.
    const s = 44.0;
    final pick = <Widget>[
      if (onWand != null) ...[
        ToolButton(
          icon: 'lasso',
          label: tr('Lasso: draw around it'),
          size: s,
          selected: !wand,
          onPressed: () => onWand!(false),
        ),
        ToolButton(
          icon: 'wand',
          label: tr('Magic wand: tap a colour'),
          size: s,
          selected: wand && !everywhere,
          onPressed: () => onWand!(true),
        ),
        if (onEverywhere != null)
          ToolButton(
            icon: 'colorrange',
            label: tr('Same colour everywhere: tap a colour'),
            size: s,
            selected: wand && everywhere,
            onPressed: onEverywhere,
          ),
        const _Divider(),
      ],
      for (final (m, icon, tip) in [
        (SelectMode.replace, 'selnew', 'New selection'),
        (SelectMode.add, 'seladd', 'Add to the selection'),
        (SelectMode.subtract, 'selsub', 'Take away from the selection'),
      ])
        ToolButton(icon: icon, label: tr(tip), size: s, selected: mode == m, onPressed: () => onMode(m)),
    ];
    final act = <Widget>[
      ToolButton(icon: 'invert', label: tr('Invert the selection'), size: s, onPressed: onInvert),
      if (onFeather != null)
        ToolButton(icon: 'feather', label: tr('Soften the edge'), size: s, onPressed: hasSelection ? onFeather : null),
      ToolButton(icon: 'trash', label: tr('Clear what is selected'), size: s, onPressed: hasSelection ? onClear : null),
      ToolButton(icon: 'deselect', label: tr('Deselect'), size: s, onPressed: hasSelection ? onDeselect : null),
      Padding(
        padding: const EdgeInsets.only(left: 4),
        child: StudioButton('Done', onPressed: onDone),
      ),
    ];
    if (compact) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Pill(children: pick),
          Pill(children: act),
        ],
      );
    }
    return Pill(children: [...pick, const _Divider(), ...act]);
  }
}

/// The frames of an animation, one per layer: pick, add, copy, play and
/// onion skins.
class AnimationBar extends StatelessWidget {
  const AnimationBar({
    super.key,
    required this.count,
    required this.current,
    required this.playing,
    required this.onion,
    required this.fps,
    required this.onFrame,
    required this.onAdd,
    required this.onCopy,
    required this.onPlay,
    required this.onOnion,
    required this.onFps,
    required this.onClose,
    this.onTween,
    this.onSound,
    this.hasSound = false,
    this.maxWidth = 640,
  });
  final int count, current, fps;

  /// Adds a sound to play under the frames.
  final VoidCallback? onSound;
  final bool hasSound;
  final bool playing, onion;
  final ValueChanged<int> onFrame;
  final VoidCallback onAdd, onCopy, onPlay, onOnion, onFps, onClose;

  /// Starts making in-between frames from this one.
  final VoidCallback? onTween;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    // Narrow phones get slightly smaller buttons so everything fits.
    final b = maxWidth < 400 ? 40.0 : 44.0;
    final sound = onSound == null
        ? null
        : ToolButton(
            icon: 'sound',
            label: tr(hasSound ? 'Change the sound' : 'Add a sound'),
            selected: hasSound,
            onPressed: onSound,
            size: b,
          );
    // On narrow phones the sound button scrolls with the frames.
    final soundInRow = maxWidth < 400;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Pill(
        children: [
          ToolButton(
            icon: playing ? 'pause' : 'play',
            label: tr(playing ? 'Pause' : 'Play the animation'),
            onPressed: count > 1 ? onPlay : null,
            size: b,
          ),
          Flexible(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < count; i++)
                    Semantics(
                      button: true,
                      selected: i == current,
                      label: '${tr('Frame')} ${i + 1}',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => onFrame(i),
                        child: Container(
                          width: 40,
                          height: 48,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: i == current ? c.accent : c.raise,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: ExcludeSemantics(
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: i == current ? c.onAccent : c.text,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (sound != null && soundInRow) sound,
                ],
              ),
            ),
          ),
          ToolButton(icon: 'plus', label: tr('Add a frame'), onPressed: onAdd, size: b),
          ToolButton(icon: 'copy', label: tr('Copy this frame'), onPressed: onCopy, size: b),
          if (onTween != null)
            ToolButton(icon: 'tween', label: tr('Make in-between frames'), onPressed: onTween, size: b),
          if (sound != null && !soundInRow) sound,
          ToolButton(icon: 'layers', label: tr('Onion skin'), selected: onion, onPressed: onOnion, size: b),
          Semantics(
            button: true,
            label: '${tr('Speed')} $fps ${tr('frames a second')}',
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onFps,
              child: SizedBox(
                width: b + 6,
                height: 48,
                child: Center(
                  child: ExcludeSemantics(
                    child: Text('$fps fps', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            ),
          ),
          ToolButton(icon: 'close', label: tr('Stop animating'), onPressed: onClose, size: b),
        ],
      ),
    );
  }
}

/// While placing the end frame of a tween: how many frames go between,
/// cancel, and make them.
class TweenBar extends StatelessWidget {
  const TweenBar({
    super.key,
    required this.count,
    required this.onCount,
    required this.onReset,
    required this.onCancel,
    required this.onMake,
  });
  final int count;
  final ValueChanged<int> onCount;
  final VoidCallback onReset, onCancel, onMake;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Pill(
      children: [
        ToolButton(icon: 'close', label: tr('Cancel the in-betweens'), onPressed: onCancel),
        ToolButton(icon: 'reset', label: tr('Put the end frame back'), onPressed: onReset),
        ToolButton(
          icon: 'minus',
          label: tr('Fewer in-between frames'),
          onPressed: count > 1 ? () => onCount(count - 1) : null,
        ),
        Semantics(
          label: '$count ${tr('in-between frames')}',
          child: ExcludeSemantics(
            child: Text(
              '$count',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.text),
            ),
          ),
        ),
        ToolButton(
          icon: 'plus',
          label: tr('More in-between frames'),
          onPressed: count < 48 ? () => onCount(count + 1) : null,
        ),
        ToolButton(icon: 'check', label: tr('Make the in-betweens'), onPressed: onMake),
      ],
    );
  }
}

/// Liquify: what the brush does, its size and strength, cancel and done.
class LiquifyBar extends StatelessWidget {
  const LiquifyBar({
    super.key,
    required this.mode,
    required this.size,
    required this.strength,
    required this.maxSize,
    required this.onMode,
    required this.onSize,
    required this.onStrength,
    required this.onCancel,
    required this.onDone,
    this.compact = false,
  });
  final MPaintLiquifyMode mode;
  final double size, strength, maxSize;
  final ValueChanged<MPaintLiquifyMode> onMode;
  final ValueChanged<double> onSize, onStrength;
  final VoidCallback onCancel, onDone;
  final bool compact;

  static const modes = [
    (MPaintLiquifyMode.push, 'liquify', 'Push'),
    (MPaintLiquifyMode.twirlRight, 'twirl', 'Twirl right'),
    (MPaintLiquifyMode.twirlLeft, 'twirlLeft', 'Twirl left'),
    (MPaintLiquifyMode.pinch, 'pinch', 'Pinch'),
    (MPaintLiquifyMode.expand, 'expand', 'Swell'),
    (MPaintLiquifyMode.restore, 'restore', 'Restore'),
  ];

  @override
  Widget build(BuildContext context) {
    const s = 44.0;
    final pick = [
      for (final (m, icon, tip) in modes)
        ToolButton(icon: icon, label: tr(tip), size: s, selected: mode == m, onPressed: () => onMode(m)),
    ];
    final act = [
      _PillSlider(
        label: 'Size',
        value: size.clamp(8, maxSize),
        min: 8,
        max: maxSize,
        text: '${size.round()} px',
        onChanged: onSize,
        width: compact ? 92 : 116,
      ),
      _PillSlider(
        label: 'Strength',
        value: strength,
        min: 0.05,
        max: 1,
        onChanged: onStrength,
        width: compact ? 92 : 116,
      ),
      ToolButton(icon: 'close', label: tr('Cancel the liquify'), size: s, onPressed: onCancel),
      Padding(
        padding: const EdgeInsets.only(left: 4),
        child: StudioButton('Done', onPressed: onDone),
      ),
    ];
    if (compact) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Pill(children: pick),
          Pill(children: act),
        ],
      );
    }
    return Pill(children: [...pick, const _Divider(), ...act]);
  }
}

/// A small labelled slider for a bar.
class _PillSlider extends StatelessWidget {
  const _PillSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.text,
    this.width = 116,
  });
  final String label;
  final double value, min, max, width;
  final ValueChanged<double> onChanged;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final shown = text ?? '${((value - min) / (max - min) * 100).round()}%';
    return SizedBox(
      width: width,
      height: 48,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 18,
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: ExcludeSemantics(
                  child: Text('${tr(label)} · $shown', style: TextStyle(fontSize: 11, color: c.text2)),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 28,
            child: Semantics(
              label: tr(label),
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                ),
                child: Slider(value: value.clamp(min, max), min: min, max: max, onChanged: onChanged),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// How the fill tool fills.
enum FillMode { bucket, linear, radial }

/// Bucket fill or a gradient dragged across the drawing.
class FillBar extends StatelessWidget {
  const FillBar({super.key, required this.mode, required this.onMode, this.closeGaps = false, this.onCloseGaps});
  final FillMode mode;
  final ValueChanged<FillMode> onMode;

  /// A fill treats small gaps in lines as closed.
  final bool closeGaps;
  final ValueChanged<bool>? onCloseGaps;

  @override
  Widget build(BuildContext context) => Pill(
    children: [
      for (final (m, icon, tip) in [
        (FillMode.bucket, 'fill', 'Fill an area: tap it'),
        (FillMode.linear, 'gradient', 'Straight gradient: drag across'),
        (FillMode.radial, 'radial', 'Round gradient: drag from the middle'),
      ])
        ToolButton(icon: icon, label: tr(tip), selected: mode == m, onPressed: () => onMode(m)),
      if (onCloseGaps != null && mode == FillMode.bucket) ...[
        const _Divider(),
        ToolButton(
          icon: 'gap',
          label: tr(closeGaps ? 'Closing small gaps in lines: on' : 'Close small gaps in lines'),
          selected: closeGaps,
          onPressed: () => onCloseGaps!(!closeGaps),
        ),
      ],
    ],
  );
}

/// Buttons to move around the drawing without pinching: a hand that makes
/// one finger move the drawing, zoom, turn and fit.
class ViewPad extends StatelessWidget {
  const ViewPad({
    super.key,
    required this.hand,
    required this.onHand,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onTurnLeft,
    required this.onTurnRight,
    required this.onFit,
    this.vertical = true,
    this.flipped = false,
    this.onFlip,
  });
  final bool hand, vertical, flipped;
  final VoidCallback onHand, onZoomIn, onZoomOut, onTurnLeft, onTurnRight, onFit;
  final VoidCallback? onFlip;

  @override
  Widget build(BuildContext context) => Pill(
    vertical: vertical,
    padding: const EdgeInsets.all(4),
    gap: 2,
    children: [
      ToolButton(
        icon: 'hand',
        label: tr(hand ? 'Draw again' : 'Move the drawing with one finger'),
        selected: hand,
        onPressed: onHand,
      ),
      ToolButton(icon: 'zoomin', label: tr('Zoom in'), onPressed: onZoomIn),
      ToolButton(icon: 'zoomout', label: tr('Zoom out'), onPressed: onZoomOut),
      ToolButton(icon: 'turnleft', label: tr('Turn left'), onPressed: onTurnLeft),
      ToolButton(icon: 'turnright', label: tr('Turn right'), onPressed: onTurnRight),
      ToolButton(icon: 'fit', label: tr('Fit to screen'), onPressed: onFit),
      if (onFlip != null)
        ToolButton(
          icon: 'mirrorview',
          label: tr(flipped ? 'Show the view the normal way' : 'Mirror the view to check the drawing'),
          selected: flipped,
          onPressed: onFlip,
        ),
    ],
  );
}

/// Steps back and forward through the drawing's history with a slider.
class HistoryBar extends StatelessWidget {
  const HistoryBar({super.key, required this.at, required this.total, required this.onChanged, required this.onDone});

  /// Steps done now, out of [total].
  final int at, total;
  final ValueChanged<int> onChanged;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Pill(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Text(
            '${tr('Step')} $at / $total',
            style: TextStyle(fontSize: 13, color: c.text2, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
        SizedBox(
          width: 200,
          child: Slider(
            value: at.toDouble(),
            max: total.toDouble().clamp(1, double.infinity),
            divisions: total > 0 ? total : null,
            semanticFormatterCallback: (v) => '${tr('Step')} ${v.round()} / $total',
            onChanged: total == 0 ? null : (v) => onChanged(v.round()),
          ),
        ),
        ToolButton(icon: 'check', label: tr('Done with history'), onPressed: onDone),
      ],
    );
  }
}

/// The clone tool's bar: pick a new source, or finish.
class CloneBar extends StatelessWidget {
  const CloneBar({super.key, required this.picking, required this.onSource, required this.onDone});

  /// Waiting for a tap on the place to copy from.
  final bool picking;
  final VoidCallback onSource, onDone;

  @override
  Widget build(BuildContext context) => Pill(
    children: [
      ToolButton(icon: 'target', label: tr('Pick where to copy from'), selected: picking, onPressed: onSource),
      ToolButton(icon: 'check', label: tr('Done'), onPressed: onDone),
    ],
  );
}

/// Editing a stroke layer's lines: pick or bend, then change the picked
/// lines. Scrolls sideways when it doesn't fit.
class LinesBar extends StatelessWidget {
  const LinesBar({
    super.key,
    required this.bend,
    required this.picked,
    required this.onBend,
    required this.onColour,
    required this.onThicker,
    required this.onThinner,
    required this.onSmooth,
    required this.onFront,
    required this.onBack,
    required this.onCopy,
    required this.onDelete,
    required this.onAll,
    required this.onDone,
    this.maxWidth = double.infinity,
  });

  /// Dragging bends a line instead of picking or moving.
  final bool bend;

  /// How many lines are picked.
  final int picked;
  final ValueChanged<bool> onBend;
  final VoidCallback onColour, onThicker, onThinner, onSmooth, onFront, onBack, onCopy, onDelete, onAll, onDone;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final some = picked > 0;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Pill(
          children: [
            ToolButton(icon: 'move', label: tr('Pick and move lines'), selected: !bend, onPressed: () => onBend(false)),
            ToolButton(icon: 'bend', label: tr('Bend a line'), selected: bend, onPressed: () => onBend(true)),
            ToolButton(icon: 'selectall', label: tr('Pick every line'), onPressed: onAll),
            ToolButton(icon: 'plus', label: tr('Give the picked lines your colour'), onPressed: some ? onColour : null),
            ToolButton(icon: 'thicker', label: tr('Thicker'), onPressed: some ? onThicker : null),
            ToolButton(icon: 'thinner', label: tr('Thinner'), onPressed: some ? onThinner : null),
            ToolButton(icon: 'smooth', label: tr('Smooth out wobbles'), onPressed: some ? onSmooth : null),
            ToolButton(icon: 'front', label: tr('Bring to the front'), onPressed: some ? onFront : null),
            ToolButton(icon: 'toback', label: tr('Send to the back'), onPressed: some ? onBack : null),
            ToolButton(icon: 'duplicate', label: tr('Copy the picked lines'), onPressed: some ? onCopy : null),
            ToolButton(icon: 'trash', label: tr('Delete the picked lines'), onPressed: some ? onDelete : null),
            ToolButton(icon: 'check', label: tr('Done'), onPressed: onDone),
          ],
        ),
      ),
    );
  }
}

/// Turn and size readout, flip, reset, cancel and apply.
class MoveBar extends StatelessWidget {
  const MoveBar({
    super.key,
    required this.transform,
    required this.onFlip,
    required this.onReset,
    required this.onCancel,
    required this.onApply,
    this.compact = false,
  });
  final ViewTransform transform;
  final VoidCallback onFlip, onReset, onCancel, onApply;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final s = compact ? 40.0 : 44.0;
    final deg = '${(transform.rotation * 180 / math.pi).round()}°';
    final pct = '${(transform.scale * 100).round()}%';
    return Pill(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 8),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.w600,
              color: c.text2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            child: compact
                ? Column(mainAxisSize: MainAxisSize.min, children: [Text(tr(deg)), Text(tr(pct))])
                : Text(tr('$deg · $pct')),
          ),
        ),
        ToolButton(icon: 'flip', label: tr('Flip across'), size: s, onPressed: onFlip),
        ToolButton(icon: 'reset', label: tr('Reset'), size: s, onPressed: onReset),
        ToolButton(icon: 'close', label: tr('Cancel the move'), size: s, onPressed: onCancel),
        Padding(
          padding: EdgeInsets.only(left: compact ? 2 : 4),
          child: StudioButton('Apply', onPressed: onApply, padding: compact ? 12 : 16),
        ),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 28,
    margin: const EdgeInsets.symmetric(horizontal: 4),
    color: StudioColors.of(context).line,
  );
}

/// The engine's timing, small, for testing.
class TimingChip extends StatelessWidget {
  const TimingChip({super.key, required this.stats});
  final MPaintStats stats;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: const Color(0xC717171A), borderRadius: BorderRadius.circular(10)),
      child: Text(
        tr(
          'Pen to screen ${stats.inputToFrameMs.toStringAsFixed(1)} ms   '
          'Frame ${stats.frameMs.toStringAsFixed(1)} ms',
        ),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w500,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    ),
  );
}
